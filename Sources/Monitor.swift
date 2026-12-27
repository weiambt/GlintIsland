import Foundation

struct Snapshot: Equatable {
    var sessions: [Session] = []
    var quotas: [Quota] = []
    var unavailable: [Agent] = []
    var scannedAt: Date?

    func alerts(since old: Snapshot) -> [Session] {
        let previous = Dictionary(uniqueKeysWithValues: old.sessions.map { ($0.id, $0) })
        return sessions.filter { item in
            let before = previous[item.id]
            // FSEvents can merge a whole turn into one update. A new completion
            // still matters when both snapshots say "done" or work went quiet.
            if item.agent == .codex, item.phase == .done, let turn = item.completionID {
                if let before { return turn != before.completionID }
                return old.scannedAt.map { item.updated >= $0 } ?? false
            }
            guard let phase = before?.phase, phase != item.phase else { return false }
            return item.phase == .waiting || (phase.live && [.done, .failed, .stopped].contains(item.phase))
        }
    }
}

private func decode(_ data: Data) -> Object? {
    try? JSONSerialization.jsonObject(with: data) as? Object
}

// Each cache entry owns the last parsed byte offset, never a persistent file descriptor.
private struct Transcript {
    var session: Session
    var inode: UInt64
    var offset: UInt64 = 0
    var pending = Data()
    var dropping = false
    private static let limit = 2 * 1024 * 1024

    mutating func read(_ url: URL, size: UInt64) throws {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        let skipped = offset == 0 && size > Self.limit
        if skipped {
            // Preserve the original session ID and directory even in a long rollout.
            if session.agent == .codex,
               let head = try file.read(upToCount: 256 * 1024),
               let end = head.firstIndex(of: 10), let meta = decode(head[..<end]) {
                session.ingest(meta)
            }
            offset = size - UInt64(Self.limit)
            pending.removeAll()
            dropping = true
        }
        try file.seek(toOffset: offset)
        while offset < size {
            let count = min(Int(size - offset), 256 * 1024)
            guard let chunk = try file.read(upToCount: count), !chunk.isEmpty else { break }
            offset += UInt64(chunk.count)
            var begin = chunk.startIndex
            while let end = chunk[begin...].firstIndex(of: 10) {
                if !dropping {
                    pending.append(chunk[begin..<end])
                    autoreleasepool {
                        if pending.count <= Self.limit, let row = decode(pending) { session.ingest(row) }
                    }
                    pending.removeAll(keepingCapacity: true)
                }
                dropping = false
                begin = end + 1
            }
            if !dropping {
                pending.append(chunk[begin...])
                if pending.count > Self.limit { pending.removeAll(); dropping = true }
            }
        }
        if pending.isEmpty { pending = Data() }
        if skipped && session.question.isEmpty { recoverPrompt(file, size: size) }
    }

    // A large tool result can push the question outside the tail. Search only prompt
    // markers, without decoding older tool outputs or replacing the current turn state.
    private mutating func recoverPrompt(_ file: FileHandle, size: UInt64) {
        let count = Int(min(size, 32 * 1024 * 1024))
        guard (try? file.seek(toOffset: size - UInt64(count))) != nil,
              let bytes = try? file.read(upToCount: count) else { return }
        let markers = session.agent == .codex ? ["UserMessage", "user_message", "task_started"] : ["user"]
        let newline = Data([10])
        var latest = -1
        for marker in markers {
            var end = bytes.count
            let needle = Data(("\"" + marker + "\"").utf8)
            while end > latest + 1, let hit = bytes.range(of: needle, options: .backwards, in: (latest + 1)..<end) {
                let begin = bytes.range(of: newline, options: .backwards, in: 0..<hit.lowerBound)?.upperBound ?? 0
                end = begin
                guard let split = bytes.range(of: newline, in: hit.upperBound..<bytes.count),
                      split.lowerBound - begin <= Self.limit, let row = decode(bytes[begin..<split.lowerBound]) else { continue }
                if marker == "task_started", (row["payload"] as? Object)?["type"] as? String == marker {
                    session.question = ""
                    return
                }
                var old = Session(agent: session.agent, key: session.key, updated: session.updated)
                old.ingest(row)
                if !old.question.isEmpty {
                    session.question = old.question
                    latest = hit.lowerBound
                    break
                }
            }
        }
    }
}

/// Confined to the monitor queue. No transcript, prompt or response is written to disk.
final class Monitor {
    let codex: URL
    let claude: URL
    private var cache = [URL: Transcript]()
    private var titles = [String: String]()
    private var indexDate: Date?
    private let fm = FileManager.default

    // FSEvents may wait for close(), while Codex keeps a writer open across
    // turns. Compare lengths without opening files or enumerating directories.
    func hasPendingWrites() -> Bool {
        cache.contains { file, log in
            var info = stat()
            return lstat(file.path, &info) == 0 && info.st_size != log.offset
        }
    }

    init(home: URL = FileManager.default.homeDirectoryForCurrentUser,
         environment: [String: String] = ProcessInfo.processInfo.environment) {
        func root(_ key: String, _ fallback: String) -> URL {
            if let path = environment[key], path.hasPrefix("/") { return URL(fileURLWithPath: path) }
            return home.appendingPathComponent(fallback)
        }
        codex = root("CODEX_HOME", ".codex")
        claude = root("CLAUDE_CONFIG_DIR", ".claude")
    }

    private func loadTitles() {
        let file = codex.appendingPathComponent("session_index.jsonl")
        let date = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        guard indexDate != date else { return }
        indexDate = date
        titles.removeAll()
        guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return }
        for line in data.split(separator: 10) {
            if let record = decode(line), let id = record["id"] as? String,
               let title = record["thread_name"] as? String { titles[id] = String(title.prefix(160)) }
        }
    }

    func scan(at now: Date = Date(), stop: CodexStop? = nil) -> Snapshot {
        loadTitles()
        var result = Snapshot(scannedAt: now)
        var byID = [String: Session]()
        var seen = Set<URL>()
        var stamp = ""
        let roots: [(Agent, URL)] = [(.codex, codex.appendingPathComponent("sessions")),
                                     (.claude, claude.appendingPathComponent("projects"))]
        for (agent, root) in roots {
            let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey,
                                              .contentModificationDateKey, .fileSizeKey]
            guard fm.isReadableFile(atPath: root.path),
                  let files = fm.enumerator(at: root, includingPropertiesForKeys: Array(keys),
                                            options: [.skipsHiddenFiles]) else {
                result.unavailable.append(agent)
                continue
            }
            while let file = files.nextObject() as? URL {
                guard let info = try? file.resourceValues(forKeys: keys), info.isSymbolicLink != true else { continue }
                if info.isDirectory == true {
                    if agent == .claude && files.level >= 2 { files.skipDescendants() }
                    continue
                }
                guard file.pathExtension == "jsonl", info.isRegularFile == true,
                      let date = info.contentModificationDate, now.timeIntervalSince(date) < 7 * 86400,
                      let length = info.fileSize, length > 0,
                      let attr = try? fm.attributesOfItem(atPath: file.path),
                      let inode = attr[.systemFileNumber] as? UInt64 else { continue }
                let size = UInt64(length)
                let key = String(file.deletingPathExtension().lastPathComponent.suffix(36))
                var log = cache[file] ?? Transcript(session: Session(agent: agent, key: key, updated: date), inode: inode)
                if log.inode != inode || size < log.offset || (size == log.offset && log.session.updated != date) {
                    log = Transcript(session: Session(agent: agent, key: key, updated: date), inode: inode)
                }
                if size != log.offset {
                    do {
                        try autoreleasepool { try log.read(file, size: size) }
                    } catch { continue }
                    log.session.updated = date
                    cache[file] = log
                }
                // A Stop may precede task_complete. Commit the same turn ID to
                // the cache so a later log refresh cannot alert a second time.
                if let stop, agent == .codex, log.session.key == stop.session,
                   log.session.activeTurnID == stop.turn, log.session.phase.live {
                    log.session.completionID = stop.turn
                    log.session.phase = .done
                    log.session.activity = ""
                    cache[file] = log
                }
                seen.insert(file)
                var s = log.session
                if !s.quotas.isEmpty && s.quotaStamp >= stamp {
                    stamp = s.quotaStamp
                    result.quotas = s.quotas.filter { $0.reset > now }
                }
                guard !(s.question.isEmpty && s.answer.isEmpty && s.phase == .quiet) else { continue }
                if s.phase.live && now.timeIntervalSince(date) > 900 { s.phase = .quiet; s.activity = "" }
                if agent == .codex { s.title = titles[s.key] ?? "" }
                if s.label.isEmpty { s.title = agent.rawValue + " · " + String(s.key.prefix(8)) }
                if let other = byID[s.id], other.updated > date { continue }
                byID[s.id] = s
            }
        }
        cache = cache.filter { seen.contains($0.key) }
        result.sessions = byID.values.sorted {
            if $0.phase.live != $1.phase.live { return $0.phase.live }
            return $0.updated == $1.updated ? $0.id < $1.id : $0.updated > $1.updated
        }
        return result
    }
}
