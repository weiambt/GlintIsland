import SwiftUI
import Carbon.HIToolbox

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override func cancelOperation(_ sender: Any?) { (NSApp.delegate as? Application)?.model.show(false) }
}

private final class Host: NSHostingView<IslandView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class Application: NSObject, NSApplicationDelegate {
    let model = Island()
    let panel = Panel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                      backing: .buffered, defer: false)
    var playSound: () -> Void = { NSSound(named: "Pop")?.play() }
    private var status: NSStatusItem!
    private var shortcut: EventHotKeyRef?
    private var hoverWork: DispatchWorkItem?
    private var alertWork: DispatchWorkItem?
    private var watcher: Watcher?
    private var pointerTimer: DispatchSourceTimer?
    private var mouseMonitors: [Any] = []
    private var inside = false
    private var previousPointer: NSPoint?
    private var suppressHover = false
    private let diagnostics = CommandLine.arguments.contains("--diagnostics")

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.title = Island.displayName
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
        panel.acceptsMouseMovedEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let host = Host(rootView: IslandView(model: model))
        host.sizingOptions = []
        panel.contentView = host
        model.resize = { [weak self] in
            guard let self else { return }
            if !self.model.expanded { self.suppressHover = self.inside }
            self.trackPointer()
        }
        layout()
        panel.orderFrontRegardless()
        // Only observe mouse movement. Transparent space around the animation must
        // pass through to the application underneath, including menu bar clicks.
        let movement: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        if let token = NSEvent.addGlobalMonitorForEvents(matching: movement, handler: { [weak self] _ in
            self?.trackPointer()
        }) { mouseMonitors.append(token) }
        if let token = NSEvent.addLocalMonitorForEvents(matching: movement, handler: { [weak self] event in
            self?.trackPointer()
            return event
        }) { mouseMonitors.append(token) }
        startPointerFallback()
        trackPointer()
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = status.button {
            button.image = NSImage(systemSymbolName: "capsule.tophalf.filled", accessibilityDescription: Island.displayName)
                ?? NSImage(systemSymbolName: "waveform", accessibilityDescription: Island.displayName)
            button.action = #selector(menu)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = Island.displayName + " · 点击展开，右键设置"
        }
        registerShortcut()
        watcher = Watcher { [weak self] snapshot in self?.receive(snapshot) }
        watcher?.start()
        guard !diagnostics else { return }
        model.configureHook = { [weak self] install in self?.configureHook(install) }
        model.hookRegistered = CodexHook.registered
        let folder = Bundle.main.bundleURL.deletingLastPathComponent().standardizedFileURL.path
        let home = FileManager.default.homeDirectoryForCurrentUser
        if ["/Applications", home.appendingPathComponent("Applications").path].contains(folder),
           FileManager.default.fileExists(atPath: CodexHook.file.deletingLastPathComponent().path),
           !UserDefaults.standard.bool(forKey: "didInstallCodexStop") {
            configureHook(true)
        }
    }

    private func configureHook(_ install: Bool) {
        guard !model.hookBusy else { return }
        model.hookBusy = true
        DispatchQueue.global(qos: .utility).async {
            let task = Process()
            task.executableURL = Bundle.main.url(forResource: "codex-hook", withExtension: "sh")
            task.arguments = [install ? "install" : "remove"]
            task.standardInput = FileHandle.nullDevice
            task.standardOutput = FileHandle.nullDevice
            task.standardError = FileHandle.nullDevice
            let started = task.executableURL != nil && (try? task.run()) != nil
            if started { task.waitUntilExit() }
            let registered = CodexHook.registered
            let success = started && task.terminationStatus == 0 && registered == install
            DispatchQueue.main.async {
                if success { UserDefaults.standard.set(true, forKey: "didInstallCodexStop") }
                self.model.hookRegistered = registered
                self.model.hookError = !success
                self.model.hookBusy = false
            }
        }
    }

    func receive(_ snapshot: Snapshot) {
        let events = model.loaded ? snapshot.alerts(since: model.snapshot) : []
        if model.snapshot != snapshot { model.snapshot = snapshot }
        if let event = events.first(where: { $0.phase == .done }) ?? events.first {
            if event.phase == .done && (!model.expanded || model.autoClosing) {
                hoverWork?.cancel()
                hoverWork = nil
                model.showCompletion(event)
            } else {
                model.alert = event
            }
            if diagnostics { print("alert", event.agent.rawValue, event.phase.rawValue) }
            if !model.muted && !diagnostics { playSound() }
            alertWork?.cancel()
            let clear = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.model.alert = nil
                if self.model.autoClosing { self.model.show(false) }
                self.trackPointer()
            }
            alertWork = clear
            DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: clear)
        } else if model.autoClosing && model.detail?.phase != .done {
            model.show(false)
        }
        if !model.loaded { model.loaded = true }
        status?.button?.toolTip = Island.displayName + " · " + model.counts + " · 右键设置"
        if diagnostics {
            let groups = Dictionary(grouping: snapshot.sessions, by: \.phase)
            let counts = Phase.diagnosticPhases.map { "\($0.rawValue)=\(groups[$0]?.count ?? 0)" }
            print("snapshot", counts.joined(separator: " "), "codex=\(snapshot.sessions.filter { $0.agent == .codex }.count)",
                  "claude=\(snapshot.sessions.filter { $0.agent == .claude }.count)", "hotkey=\(model.hotKey)")
            fflush(stdout)
        }
    }

    func layout() {
        guard let screen = NSScreen.screens.first else { return }
        let frame = screen.frame
        let safe = screen.safeAreaInsets.top
        let gap = (screen.auxiliaryTopRightArea?.minX ?? frame.midX) -
            (screen.auxiliaryTopLeftArea?.maxX ?? frame.midX)
        model.top = max(26, safe + 1)
        model.compactWidth = max(112, gap + 80)
        model.panelWidth = min(580, frame.width - 40)
        model.panelHeight = min(412, frame.height - 48)
        // A stationary host keeps the camera cutout fixed while SwiftUI animates
        // the black silhouette. Resizing the NSWindow here would snap its edges.
        let width = model.panelWidth + 36, height = model.panelHeight + 32
        panel.setFrame(NSRect(x: floor(frame.midX-width/2), y: frame.maxY-height,
                              width: width, height: height), display: true)
    }

    // A cursor can change position without AppKit delivering a movement event.
    // Check only the latest position and keep the same dwell and exit rules.
    func startPointerFallback(location: @escaping () -> NSPoint = { NSEvent.mouseLocation }) {
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: .milliseconds(100), leeway: .milliseconds(15))
        timer.setEventHandler { [weak self] in self?.trackPointer(at: location()) }
        pointerTimer = timer
        timer.resume()
    }

    func trackPointer(at point: NSPoint = NSEvent.mouseLocation) {
        defer { previousPointer = point }
        let frame = panel.frame, size = model.size
        let bounds = NSRect(x: frame.midX - size.width/2, y: frame.maxY - size.height,
                            width: size.width, height: size.height)
        // Include the screen's top edge. The exit delay already tolerates a brief overshoot.
        let hit = point.x >= bounds.minX && point.x < bounds.maxX &&
            point.y >= bounds.minY && point.y <= bounds.maxY
        if panel.ignoresMouseEvents == hit { panel.ignoresMouseEvents = !hit }
        // A stationary cursor covered by the new panel shouldn't keep it open.
        if hit && model.autoClosing, let previousPointer, previousPointer != point {
            model.autoClosing = false
        }
        // Unpinning outside the panel produces no new mouse exit. Arm the delay once.
        let needsClose = !hit && model.expanded && !model.pinned && !model.autoClosing && hoverWork == nil
        if hit != inside || needsClose { hover(hit) }
    }

    func hover(_ value: Bool) {
        inside = value
        hoverWork?.cancel()
        hoverWork = nil
        if !value { suppressHover = false }
        model.peeking = value && !model.expanded && !suppressHover
        guard !model.pinned, !suppressHover, model.expanded != value else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.hoverWork = nil
            guard !self.model.pinned, !self.model.autoClosing, !self.suppressHover, self.inside == value else { return }
            if self.model.expanded != value { self.model.show(value) }
        }
        hoverWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (value ? 0.21 : 0.34), execute: work)
    }

    func toggle() { model.show(!model.expanded, pin: true) }

    @objc private func menu() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            model.settings = true
            model.show(true, pin: true)
        } else { toggle() }
    }

    private func registerShortcut() {
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let installed = InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { (NSApp.delegate as? Application)?.toggle() }
            return noErr
        }, 1, &event, nil, nil)
        let key = EventHotKeyID(signature: 0x474C4E54, id: 1)
        model.hotKey = installed == noErr && RegisterEventHotKey(UInt32(kVK_ANSI_G), UInt32(controlKey | optionKey),
            key, GetApplicationEventTarget(), 0, &shortcut) == noErr
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) { layout(); trackPointer() }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model.show(true, pin: true)
        return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        pointerTimer?.cancel()
        for token in mouseMonitors { NSEvent.removeMonitor(token) }
        watcher?.stop()
        if let shortcut { UnregisterEventHotKey(shortcut) }
    }
}

private extension Phase {
    static let diagnosticPhases: [Phase] = [.working, .waiting, .done, .failed, .stopped, .quiet]
}
