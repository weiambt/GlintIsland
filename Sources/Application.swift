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
    private var status: NSStatusItem!
    private var shortcut: EventHotKeyRef?
    private var hoverWork: DispatchWorkItem?
    private var alertWork: DispatchWorkItem?
    private var watcher: Watcher?
    private var inside = false
    private var suppressHover = false
    private let diagnostics = CommandLine.arguments.contains("--diagnostics")

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel.title = "Glint Island"
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.acceptsMouseMovedEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let host = Host(rootView: IslandView(model: model))
        host.sizingOptions = []
        panel.contentView = host
        model.resize = { [weak self] in
            guard let self else { return }
            if !self.model.expanded { self.suppressHover = self.inside }
            self.layout()
        }
        model.hover = { [weak self] in self?.hover($0) }
        layout()
        panel.orderFrontRegardless()
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = status.button {
            button.image = NSImage(systemSymbolName: "capsule.tophalf.filled", accessibilityDescription: "微光岛")
                ?? NSImage(systemSymbolName: "waveform", accessibilityDescription: "微光岛")
            button.action = #selector(menu)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.toolTip = "微光岛 · 点击展开，右键设置"
        }
        registerShortcut()
        watcher = Watcher { [weak self] snapshot in self?.receive(snapshot) }
        watcher?.start()
    }

    func receive(_ snapshot: Snapshot) {
        if let event = snapshot.alerts(since: model.snapshot).first, model.loaded {
            model.alert = event.phase
            if !model.muted && !diagnostics { NSSound(named: "Pop")?.play() }
            alertWork?.cancel()
            let clear = DispatchWorkItem { [weak self] in self?.model.alert = nil }
            alertWork = clear
            DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: clear)
        }
        if model.snapshot != snapshot { model.snapshot = snapshot }
        if !model.loaded { model.loaded = true }
        status.button?.toolTip = "微光岛 · " + model.counts + " · 右键设置"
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
        let top = max(26, safe)
        if model.top != top { model.top = top }
        let w = model.expanded ? min(580, frame.width-16) : max(130, gap + 164)
        let h = model.expanded ? min(490, frame.height-32) : top
        panel.setFrame(NSRect(x: floor(frame.midX-w/2), y: frame.maxY-h, width: w, height: h), display: true)
        panel.invalidateShadow()
    }

    func hover(_ value: Bool) {
        inside = value
        hoverWork?.cancel()
        if !value { suppressHover = false }
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.model.pinned, !self.suppressHover, self.inside == value else { return }
            if self.model.expanded != value { self.model.show(value) }
        }
        hoverWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (value ? 0.15 : 0.42), execute: work)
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

    func applicationDidChangeScreenParameters(_ notification: Notification) { layout() }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model.show(true, pin: true)
        return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        watcher?.stop()
        if let shortcut { UnregisterEventHotKey(shortcut) }
    }
}

private extension Phase {
    static let diagnosticPhases: [Phase] = [.working, .waiting, .done, .failed, .stopped, .quiet]
}
