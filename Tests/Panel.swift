import SwiftUI

@main
struct PanelChecks {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        precondition(Island.displayName == "Glint Island")
        let working = NSColor(Phase.working.tint).usingColorSpace(.sRGB)!
        let doneColor = NSColor(Phase.done.tint).usingColorSpace(.sRGB)!
        precondition(working.redComponent > 0.9 && working.greenComponent > 0.8 && working.blueComponent < 0.5)
        precondition(doneColor.greenComponent > 0.8 && doneColor.redComponent < 0.5 && doneColor.blueComponent < 0.65)
        precondition(Phase.waiting.tint == .orange && Phase.failed.tint == .red)
        print("PASS yellow working, green completed, orange waiting, red error")
        let controller = Application()
        let model = controller.model
        let view = NSHostingView(rootView: IslandView(model: model))
        view.sizingOptions = []
        let window = controller.panel
        window.contentView = view
        window.backgroundColor = .clear
        window.isOpaque = false
        model.resize = {}
        let now = Date()
        let first = Session(agent: .codex, key: UUID().uuidString, updated: now,
            phase: .working, cwd: "/demo/Atlas", title: "让地图支持离线搜索",
            question: "给离线城市索引加一个拼音匹配测试。", answer: "索引已经更新，正在运行搜索测试。")
        let second = Session(agent: .claude, key: UUID().uuidString, updated: now,
            phase: .waiting, cwd: "/demo/Studio", title: "调整照片导出选项",
            question: "加一个适合分享的导出预设。", answer: "要保留原始尺寸，还是把长边设为 2048 像素？")
        let third = Session(agent: .codex, key: UUID().uuidString, updated: now,
            phase: .done, cwd: "/demo/Atlas", title: "修复定位权限提示",
            question: "首次打开时别重复弹窗。", answer: "合并了两处权限请求，冷启动回归通过。")
        let fourth = Session(agent: .claude, key: UUID().uuidString, updated: now,
            phase: .done, cwd: "/demo/Orbit", title: "补充安装说明",
            question: "把首次启动流程写进 README。", answer: "补充了安装步骤和常见问题。")
        model.snapshot = Snapshot(sessions: [first, second, third, fourth],
                                  quotas: [Quota(minutes: 10080, used: 8, reset: now.addingTimeInterval(544200))])
        precondition(model.indicator == .waiting && model.counts == "1 待答")
        model.loaded = true
        model.privacy = false
        model.muted = false
        controller.layout()
        window.orderFrontRegardless()
        func settle(_ seconds: Double = 0.4) {
            RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        }
        func capture(_ name: String) throws {
            // Let the spring reach its final bounds before comparing screenshots.
            settle(1.0)
            let screen = NSScreen.screens.first!
            precondition(window.frame.maxY == screen.frame.maxY)
            precondition(abs(window.frame.midX - screen.frame.midX) <= 1)
            precondition(view.frame.size == window.frame.size)
            view.layoutSubtreeIfNeeded()
            let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let png = bitmap.representation(using: .png, properties: [:])!
            try png.write(to: URL(fileURLWithPath: ".build/" + name + ".png"))
            print(name, "size", model.size, "host", view.frame.size, "bytes", png.count)
        }
        try capture("compact")
        let compact = model.size
        precondition(compact.height < 60)
        controller.hover(true)
        settle(0.08)
        precondition(!model.expanded && model.size.width > compact.width)
        controller.hover(false)
        settle(0.28)
        precondition(!model.expanded && model.size == compact)
        print("PASS quick pass cancelled before expansion")
        controller.hover(true)
        settle(0.16)
        precondition(model.peeking && !model.expanded)
        print("peek", model.size)
        settle(0.4)
        precondition(model.expanded && model.size.width == 580 && model.size.height <= 335 && !model.peeking)
        controller.hover(false)
        settle(0.12)
        controller.hover(true)
        settle(0.4)
        precondition(model.expanded)
        print("PASS reentry cancels close")
        let allCounts = Island.ListStatus.counts([.working: 1, .waiting: 1, .done: 2])
        precondition(model.listStatus(at: now) == allCounts)
        try capture("sessions")
        let threeRowSize = model.size
        let threeRows = model.openHeight
        precondition(threeRows == 333)
        precondition(model.visible.count == 4 && model.visible.last?.id == fourth.id)
        func scrollView(in parent: NSView) -> NSScrollView? {
            if let scroll = parent as? NSScrollView { return scroll }
            return parent.subviews.compactMap { scrollView(in: $0) }.first
        }
        let scroll = scrollView(in: view)!
        let lastRow = scroll.documentView!.bounds.height - scroll.contentView.bounds.height
        precondition(lastRow > 60)
        scroll.contentView.scroll(to: CGPoint(x: 0, y: lastRow))
        try capture("scrolled")
        precondition(scroll.contentView.bounds.minY > 60)
        scroll.contentView.scroll(to: .zero)
        model.snapshot.sessions.removeLast()
        precondition(model.openHeight == threeRows)
        model.snapshot.sessions.append(fourth)
        model.snapshot.sessions[0].question = ""
        try capture("short")
        model.snapshot.sessions[0].title = String(repeating: "离线搜索与地址匹配", count: 8)
        model.snapshot.sessions[0].question = String(repeating: "检查地图搜索在不同地区的结果。", count: 20)
        try capture("long")
        precondition(model.size == CGSize(width: 580, height: threeRows))
        model.snapshot.sessions[0] = first
        print("PASS three visible rows with fourth accessible")
        model.filter = .codex
        let quota = model.snapshot.quotas[0]
        precondition(model.listStatus(at: now) == .quota(quota))
        let codexCounts = Island.ListStatus.counts([.working: 1, .done: 1])
        precondition(model.listStatus(at: quota.reset) == codexCounts)
        model.snapshot.quotas = []
        precondition(model.listStatus(at: now) == codexCounts)
        model.snapshot.quotas = [quota]
        try capture("codex")
        model.filter = .claude
        precondition(model.listStatus(at: now) == .counts([.waiting: 1, .done: 1]))
        model.snapshot.sessions[1].phase = .done
        precondition(model.listStatus(at: now) == .counts([.done: 2]))
        model.snapshot.sessions[1] = second
        model.snapshot.sessions = [first, third]
        precondition(model.listStatus(at: now) == .counts([:]))
        model.snapshot.sessions = [first, second, third, fourth]
        precondition(model.visible.count == 2 && model.openHeight < model.panelHeight)
        let twoRowSize = model.size
        precondition(model.size == CGSize(width: 580, height: 258))
        try capture("two")
        model.filter = nil
        precondition(model.listStatus(at: now) == allCounts)
        print("PASS list status follows All, Codex, Claude and live updates, including missing and expired quota")
        model.selected = second.id
        precondition(model.detail?.answer == second.answer)
        precondition(model.size == threeRowSize)
        try capture("detail")
        model.privacy = true
        try capture("private")
        model.selected = nil
        precondition(model.openHeight < 250)
        let hiddenSize = model.size
        precondition(model.size == CGSize(width: 580, height: 243))
        try capture("hidden")
        model.privacy = false
        model.settings = true
        precondition(model.size == CGSize(width: 580, height: 412))
        try capture("settings")
        controller.hover(false)
        settle(0.9)
        precondition(!model.expanded && !model.settings)
        controller.toggle()
        controller.hover(false)
        settle(0.6)
        precondition(model.expanded && model.pinned)
        controller.toggle()
        precondition(!model.expanded && !model.pinned)
        print("PASS hover, centering, filter, detail, pin, collapse")
        var soundRequests = 0
        controller.playSound = { soundRequests += 1 }
        let pop = NSSound(named: "Pop")!
        precondition(pop.duration > 0)
        print("Pop sound resource", pop.duration)
        var finished = first
        finished.phase = .done
        finished.completionID = "run-1"
        finished.answer = "离线搜索已支持拼音。\n\n输入「hangzhou」或「hz」，都能找到杭州。\n\n补充了全拼、首字母和无匹配三组用例，已全部通过。"
        let done = Snapshot(sessions: [finished, third, fourth])
        let outside = NSPoint(x: window.frame.minX - 30, y: window.frame.maxY - 60)
        let resting = NSPoint(x: window.frame.midX, y: window.frame.maxY - 100)
        controller.trackPointer(at: resting)
        controller.receive(done)
        precondition(model.expanded && model.autoClosing && model.detail == finished)
        precondition(model.alert == nil && model.size == threeRowSize && soundRequests == 1)
        for _ in 0..<5 {
            controller.trackPointer(at: resting)
            settle(0.1)
        }
        precondition(model.autoClosing && model.detail == finished && !window.ignoresMouseEvents)
        try capture("completed")
        model.filter = .codex
        precondition(model.size == twoRowSize && model.detail == finished)
        model.filter = nil
        controller.receive(done)
        precondition(soundRequests == 1)
        model.privacy = true
        precondition(model.detail == finished && model.size == hiddenSize)
        try capture("redacted")
        model.privacy = false
        settle(3)
        precondition(!model.expanded && !model.autoClosing && model.selected == nil && model.size == compact)
        print("PASS direct detail, stationary cursor, one sound, privacy, five-second expiry")
        model.show(true)
        settle(0.5)
        model.selected = finished.id
        settle(0.5)
        try capture("manual")
        precondition(!model.autoClosing && model.detail == finished && model.size == threeRowSize)
        model.show(false)

        model.muted = true
        controller.trackPointer(at: outside)
        controller.receive(Snapshot(sessions: [first]))
        model.show(true)
        let oneRowSize = model.size
        precondition(oneRowSize == CGSize(width: 580, height: 194))
        try capture("one")
        model.show(false)
        finished.completionID = "run-2"
        finished.answer = ""
        controller.receive(Snapshot(sessions: [finished]))
        precondition(soundRequests == 1 && model.detail == finished && model.size == oneRowSize)
        finished.answer = "补齐最终结果"
        controller.receive(Snapshot(sessions: [finished]))
        precondition(model.detail?.answer == finished.answer && model.autoClosing)
        controller.trackPointer(at: resting)
        try capture("completed-one")
        let shortReply = scrollView(in: view)!
        precondition(shortReply.documentView!.bounds.height <= shortReply.contentView.bounds.height + 1)
        // Keep sampling the simulated cursor through the alert deadline, as the app does.
        for _ in 0..<53 {
            controller.trackPointer(at: resting)
            settle(0.1)
        }
        precondition(!model.autoClosing && model.detail == finished && model.size == oneRowSize)
        finished.answer = String(repeating: "长回复可以滚动阅读。\n", count: 25)
        controller.receive(Snapshot(sessions: [finished]))
        settle()
        let longReply = scrollView(in: view)!
        let end = longReply.documentView!.bounds.height - longReply.contentView.bounds.height
        precondition(end > 100)
        longReply.contentView.scroll(to: CGPoint(x: 0, y: end))
        settle()
        precondition(longReply.contentView.bounds.minY > 100 && model.size == oneRowSize)
        print("PASS short reply visible and long reply scrollable at the one-row size")
        print("PASS delayed transcript updates in place, deliberate hover keeps detail open")
        model.settings = true
        finished.completionID = "run-3"
        controller.receive(Snapshot(sessions: [finished]))
        precondition(model.settings && model.expanded && model.alert == finished && soundRequests == 1)
        model.show(false)
        precondition(!model.expanded && model.alert == nil && model.selected == nil)

        controller.trackPointer(at: outside)
        controller.trackPointer(at: NSPoint(x: window.frame.midX, y: window.frame.maxY - 10))
        precondition(model.peeking)
        finished.completionID = "run-4"
        controller.receive(Snapshot(sessions: [finished]))
        settle(0.5)
        precondition(model.autoClosing && model.detail == finished && !model.peeking)
        model.pinned = true
        precondition(model.size == oneRowSize)
        controller.hover(false)
        controller.receive(Snapshot(sessions: [finished, second]))
        var claudeDone = second
        claudeDone.phase = .done
        controller.receive(Snapshot(sessions: [finished, claudeDone]))
        precondition(model.alert == claudeDone && model.detail == finished)
        settle(5.3)
        precondition(model.pinned && model.expanded && model.detail == finished && model.alert == nil)
        model.show(false)
        print("PASS pending hover cannot interrupt detail, pin and settings retain their page")

        controller.receive(Snapshot(sessions: [second, finished]))
        controller.receive(Snapshot(sessions: [claudeDone, finished]))
        precondition(model.detail == claudeDone && model.autoClosing && model.size == twoRowSize)
        try capture("completed-two")
        finished.completionID = "run-5"
        controller.receive(Snapshot(sessions: [claudeDone, finished]))
        precondition(model.detail == finished && model.autoClosing && model.size == twoRowSize)
        model.selected = nil
        precondition(!model.autoClosing && model.expanded && model.detail == nil && model.size == twoRowSize)
        model.show(false)
        controller.receive(Snapshot(sessions: [claudeDone, finished]))
        precondition(!model.expanded && model.size == compact && soundRequests == 1)
        print("PASS Claude direct detail, rapid next completion, back and close do not replay")
        model.muted = false
        // Simulate a cursor relocation with no mouseMoved notification.
        var pointer = outside
        // An earlier alert expiry sampled the real cursor. Start the synthetic move outside.
        controller.trackPointer(at: outside)
        controller.startPointerFallback { pointer }
        for dx in [0, -112, 112] as [CGFloat] where abs(dx) < compact.width / 2 {
            pointer = NSPoint(x: window.frame.midX + dx, y: window.frame.maxY - (dx == 0 ? 0 : 12))
            settle(0.6)
            precondition(model.expanded && !window.ignoresMouseEvents)
            pointer = outside
            settle(0.7)
            precondition(!model.expanded && window.ignoresMouseEvents)
        }
        print("PASS pointer changes without movement events at top center and sides")

        let top = NSPoint(x: window.frame.midX, y: window.frame.maxY)
        let side = NSPoint(x: top.x + model.panelWidth / 2 + 3, y: top.y - 80)
        let below = NSPoint(x: top.x, y: top.y - model.openHeight - 3)
        for edge in [side, below] {
            pointer = top
            settle(0.55)
            precondition(model.expanded && !model.pinned)
            pointer = edge
            settle(0.18)
            precondition(model.expanded && window.ignoresMouseEvents)
            pointer = top
            settle(0.45)
            precondition(model.expanded && !window.ignoresMouseEvents)
            pointer = edge
            settle(0.65)
            precondition(!model.expanded && window.ignoresMouseEvents)
        }
        print("PASS leaving by three points closes the list, quick re-entry cancels close")

        controller.toggle()
        settle(0.6)
        precondition(model.pinned && model.expanded)
        model.pinned = false
        settle(0.65)
        precondition(!model.expanded)
        model.show(true)
        settle(0.65)
        precondition(!model.expanded)
        print("PASS unpin outside and missed exit recover without moving the pointer")

        model.resize = { [weak controller] in controller?.trackPointer(at: pointer) }
        finished.completionID = "outside"
        controller.receive(Snapshot(sessions: [finished]))
        settle(0.7)
        precondition(model.expanded && model.autoClosing && model.detail == finished)
        settle(4.7)
        precondition(!model.expanded)
        print("PASS stationary outside pointer preserves the five-second completion timer")
        window.orderOut(nil)
    }
}
