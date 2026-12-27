import SwiftUI

@main
struct PanelChecks {
    @MainActor static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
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
            settle()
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
        precondition(model.expanded && model.size.width == 580 && model.size.height <= 412 && !model.peeking)
        controller.hover(false)
        settle(0.12)
        controller.hover(true)
        settle(0.4)
        precondition(model.expanded)
        print("PASS reentry cancels close")
        try capture("sessions")
        model.filter = .claude
        precondition(model.visible.count == 2 && model.openHeight < model.panelHeight)
        try capture("two")
        model.filter = nil
        model.selected = second.id
        precondition(model.detail?.answer == second.answer)
        try capture("detail")
        model.privacy = true
        try capture("private")
        model.selected = nil
        try capture("hidden")
        model.privacy = false
        model.settings = true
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
        finished.answer = "城市索引测试全部通过，离线搜索已支持拼音。"
        let done = Snapshot(sessions: [finished])
        controller.receive(done)
        precondition(model.completion?.id == first.id && model.compactStatus == "已完成")
        precondition(model.size.width == 438 && soundRequests == 1)
        try capture("completed")
        controller.receive(done)
        precondition(soundRequests == 1)
        model.privacy = true
        precondition(model.size.height == model.top + 5)
        try capture("redacted")
        model.privacy = false
        settle(4.5)
        precondition(model.alert == nil && model.size == compact)
        print("PASS Codex card expired after five seconds, one sound request")
        model.muted = true
        controller.receive(Snapshot(sessions: [first]))
        finished.completionID = "run-2"
        controller.receive(Snapshot(sessions: [finished]))
        precondition(soundRequests == 1 && model.completion?.id == first.id)
        model.show(true)
        precondition(model.selected == first.id && model.completion == nil)
        model.settings = true
        finished.completionID = "run-3"
        controller.receive(Snapshot(sessions: [finished]))
        precondition(model.settings && model.expanded && model.completion == nil && soundRequests == 1)
        model.show(false)
        model.muted = false
        print("PASS muted, open finished session, do not interrupt settings")
        window.orderOut(nil)
    }
}
