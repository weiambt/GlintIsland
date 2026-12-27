import CoreServices
import Foundation

/// Coalesce filesystem bursts. A periodic scan also ages quiet sessions and recovers
/// from unavailable roots, dropped events or a laptop waking from sleep.
final class Watcher {
    private let monitor = Monitor()
    private let queue = DispatchQueue(label: "GlintIsland.sessions", qos: .utility)
    private var stream: FSEventStreamRef?
    private var timer: DispatchSourceTimer?
    private let update: (Snapshot) -> Void
    private var pending = false

    init(update: @escaping (Snapshot) -> Void) { self.update = update }

    func start() {
        let paths = [monitor.codex.appendingPathComponent("sessions").path,
                     monitor.codex.appendingPathComponent("session_index.jsonl").path,
                     monitor.claude.appendingPathComponent("projects").path]
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
                                           retain: nil, release: nil, copyDescription: nil)
        stream = FSEventStreamCreate(nil, { _, info, _, _, _, _ in
            guard let info else { return }
            Unmanaged<Watcher>.fromOpaque(info).takeUnretainedValue().schedule()
        }, &context, paths as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.3,
            FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents))
        var watching = false
        if let stream {
            FSEventStreamSetDispatchQueue(stream, queue)
            watching = FSEventStreamStart(stream)
        }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: .seconds(watching ? 25 : 2), leeway: .milliseconds(200))
        timer.setEventHandler { [weak self] in self?.schedule() }
        timer.resume()
        self.timer = timer
    }

    private func schedule() {
        guard !pending else { return }
        pending = true
        queue.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self else { return }
            self.pending = false
            let snapshot = autoreleasepool { self.monitor.scan() }
            DispatchQueue.main.async { self.update(snapshot) }
        }
    }

    func stop() {
        timer?.cancel()
        if let stream {
            FSEventStreamStop(stream)
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            self.stream = nil
        }
    }
}
