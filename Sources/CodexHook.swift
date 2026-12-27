import Foundation

struct CodexStop {
    static let notification = Notification.Name("io.github.weiambt.GlintIsland.codexStop")
    let session: String
    let turn: String

    init?(_ fields: [AnyHashable: Any]?) {
        guard let session = fields?["session_id"] as? String, !session.isEmpty, session.utf8.count <= 128,
              let turn = fields?["turn_id"] as? String, !turn.isEmpty, turn.utf8.count <= 128 else { return nil }
        self.session = session
        self.turn = turn
    }

    static func send() {
        // Always let Codex finish. Never relay message text, paths or the raw payload.
        defer { print("{}") }
        let input = FileHandle.standardInput.readDataToEndOfFile()
        guard let row = try? JSONSerialization.jsonObject(with: input) as? Object,
              row["hook_event_name"] as? String == "Stop", let stop = CodexStop(row) else { return }
        DistributedNotificationCenter.default().postNotificationName(notification, object: nil,
            userInfo: ["session_id": stop.session, "turn_id": stop.turn], deliverImmediately: true)
    }
}

enum CodexHook {
    static var file: URL { Monitor().codex.appendingPathComponent("hooks.json") }
    private static let suffix = " --codex-stop 2>/dev/null || /usr/bin/printf '{}' # io.github.weiambt.GlintIsland"

    static func command(for path: String) -> String {
        "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'" + suffix
    }

    private static func ours(_ handler: Object) -> Bool {
        handler["type"] as? String == "command" && (handler["command"] as? String)?.hasSuffix(suffix) == true
    }

    static var registered: Bool {
        guard let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? Object,
              let hooks = root["hooks"] as? Object, let groups = hooks["Stop"] as? [Object] else { return false }
        return groups.contains { ($0["hooks"] as? [Object])?.contains(where: ours) == true }
    }

    // Keep existing group indices stable: Codex uses them in its trust records.
    static func configure(install: Bool, executable: String) throws {
        let url = file
        let fm = FileManager.default
        if (try? fm.destinationOfSymbolicLink(atPath: url.path)) != nil { throw CocoaError(.fileWriteNoPermission) }
        let original = fm.fileExists(atPath: url.path) ? try Data(contentsOf: url) : nil
        let data = original ?? Data("{}".utf8)
        guard var root = try JSONSerialization.jsonObject(with: data) as? Object,
              var hooks = (root["hooks"] ?? Object()) as? Object,
              let groups = (hooks["Stop"] ?? [Object]()) as? [Object] else { throw CocoaError(.fileReadCorruptFile) }
        let options: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let before = try JSONSerialization.data(withJSONObject: root, options: options)
        let entry: Object = ["type": "command", "command": command(for: executable), "timeout": 3]
        var found = false
        var next: [Object] = []
        for var group in groups {
            guard let handlers = group["hooks"] as? [Object] else { throw CocoaError(.fileReadCorruptFile) }
            guard handlers.contains(where: ours) else { next.append(group); continue }
            let kept = handlers.compactMap { h -> Object? in
                guard ours(h) else { return h }
                defer { found = true }
                if found || !install { return nil }
                return entry
            }
            if !kept.isEmpty {
                group["hooks"] = kept
                next.append(group)
            }
        }
        if install && !found { next.append(["hooks": [entry]]) }
        if !install && !found { return }
        if next.isEmpty { hooks.removeValue(forKey: "Stop") }
        else { hooks["Stop"] = next }
        root["hooks"] = hooks
        var updated = try JSONSerialization.data(withJSONObject: root, options: options)
        if updated == before { return }
        updated.append(10)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let original {
            let mode = try fm.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int ?? 0o600
            let backup = url.appendingPathExtension("glint-\(UUID().uuidString).bak")
            try original.write(to: backup, options: .withoutOverwriting)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: backup.path)
            guard try Data(contentsOf: url) == original else { throw CocoaError(.fileWriteFileExists) }
            try updated.write(to: url, options: .atomic)
            try fm.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
        } else {
            try updated.write(to: url, options: .withoutOverwriting)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        }
    }
}
