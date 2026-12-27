import SwiftUI
import ServiceManagement

extension Phase {
    var tint: Color {
        switch self {
        case .working: return Color(red: 1, green: 0.87, blue: 0.33)
        case .waiting: return .orange
        case .failed: return .red
        case .stopped, .quiet: return .gray
        case .done: return Color(red: 0.31, green: 0.92, blue: 0.52)
        }
    }
}

@MainActor
final class Island: ObservableObject {
    static let displayName = "Glint Island"
    @Published var snapshot = Snapshot()
    @Published var expanded = false
    @Published var peeking = false
    @Published var compactWidth: CGFloat = 268
    @Published var panelWidth: CGFloat = 580
    @Published var panelHeight: CGFloat = 412
    @Published var pinned = false
    @Published var settings = false
    @Published var selected: String? {
        didSet { if selected == nil { fromPreview = false } }
    }
    private var fromPreview = false
    @Published var filter: Agent?
    @Published var message = ""
    @Published var alert: Session?
    @Published var top: CGFloat = 32
    @Published var loaded = false
    @Published var hotKey = true
    @Published var hookRegistered = false
    @Published var hookBusy = false
    @Published var hookError = false
    var configureHook: (Bool) -> Void = { _ in }
    @Published var muted = UserDefaults.standard.bool(forKey: "muted") {
        didSet { UserDefaults.standard.set(muted, forKey: "muted") }
    }
    @Published var privacy = UserDefaults.standard.bool(forKey: "privacy") {
        didSet { UserDefaults.standard.set(privacy, forKey: "privacy") }
    }
    var resize: () -> Void = {}
    var openHeight: CGFloat {
        guard !settings && (fromPreview || detail == nil) else { return panelHeight }
        let rows = CGFloat(min(visible.count, 3))
        let stride = SessionRow.height(hidden: privacy) + 4
        return min(panelHeight, max(194, 108 + rows * stride))
    }
    var completion: Session? {
        guard !expanded, alert?.phase == .done else { return nil }
        return alert
    }
    var size: CGSize {
        if expanded || completion != nil { return CGSize(width: panelWidth, height: openHeight) }
        return CGSize(width: compactWidth + (peeking ? 8 : 0) + (alert == nil ? 0 : 142),
                      height: top + (peeking ? 2 : 0))
    }
    var compactStatus: String {
        if let alert { return alert.phase.rawValue }
        let live = snapshot.sessions.filter { $0.phase.live }.count
        return live == 0 ? "·" : String(live)
    }
    var indicator: Phase {
        if let alert { return alert.phase }
        if snapshot.sessions.contains(where: { $0.phase == .waiting }) { return .waiting }
        return snapshot.sessions.contains(where: { $0.phase == .working }) ? .working : .quiet
    }

    var counts: String {
        let waiting = snapshot.sessions.filter { $0.phase == .waiting }.count
        let working = snapshot.sessions.filter { $0.phase == .working }.count
        if waiting > 0 { return "\(waiting) 待答" }
        return working == 0 ? "空闲" : "\(working) 进行中"
    }

    var visible: [Session] { snapshot.sessions.filter { filter == nil || $0.agent == filter } }
    var detail: Session? { snapshot.sessions.first { $0.id == selected } }

    func show(_ value: Bool, pin: Bool = false) {
        peeking = false
        pinned = pin && value
        if value, let completion {
            fromPreview = true
            selected = completion.id
            // Consume this preview even if the user returns to the list before closing.
            alert = nil
        }
        expanded = value
        if !value {
            // A completion that arrived while browsing another page still has
            // the rest of its five seconds to appear after collapse.
            if !settings && selected == alert?.id { alert = nil }
            settings = false
            selected = nil
        }
        resize()
    }

    func flash(_ text: String) {
        message = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            if self?.message == text { self?.message = "" }
        }
    }

    func copy(_ text: String, confirmation: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        flash(confirmation)
    }

    func open(_ item: Session) {
        if let url = item.threadURL, NSWorkspace.shared.open(url) { show(false) }
        else if let command = item.resume { copy(command, confirmation: "已复制恢复命令，请在项目终端粘贴") }
        else { flash("此会话缺少可用的恢复 ID") }
    }
}

private struct Sprite: View {
    var color: Color
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        TimelineView(.periodic(from: .now, by: active && !reduce ? 0.45 : 3600)) { context in
            let step = active && !reduce && Int(context.date.timeIntervalSince1970 / 0.45) % 2 == 0
            Canvas { gc, size in
                let tiles = ["000010000", "010111010", "111111111", "110111011",
                             "110111011", "011111110", step ? "010001000" : "000100010"]
                let unit = size.width / 9
                for (y, line) in tiles.enumerated() {
                    for (x, tile) in line.enumerated() where tile == "1" {
                        gc.fill(Path(CGRect(x: CGFloat(x)*unit, y: CGFloat(y+1)*unit, width: unit, height: unit)),
                                with: .color(color))
                    }
                }
            }
        }.aspectRatio(1, contentMode: .fit).shadow(color: color.opacity(active ? 0.42 : 0), radius: 5)
    }
}

private struct ToolButton: View {
    let icon: String
    let label: String
    var on = false
    var action: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 13, weight: .medium))
                .frame(width: 29, height: 28)
                .background(.white.opacity(over ? 0.17 : 0.055), in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(on ? .mint : .white.opacity(0.78))
        }
        .buttonStyle(.plain).help(label).accessibilityLabel(label).onHover { over = $0 }
    }
}

struct IslandView: View {
    @ObservedObject var model: Island
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let size = model.size
        let wide = model.expanded || model.completion != nil
        let spring = Animation.interpolatingSpring(mass: 1, stiffness: 206, damping: 22)
        ZStack(alignment: .top) {
            if model.expanded {
                VStack(spacing: 0) {
                    header
                    Group {
                        if model.settings { preferences }
                        else if let item = model.detail { detail(item) }
                        else { list }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    footer
                }
                .frame(width: model.panelWidth, height: model.openHeight)
                .transition(.opacity.combined(with: .scale(scale: 0.93, anchor: .top)))
            } else {
                VStack(spacing: 0) {
                    header
                    if let item = model.completion { preview(item) }
                }
                .frame(width: size.width, height: size.height, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture { model.show(true, pin: true) }
                .transition(.opacity)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(.white)
        .frame(width: size.width, height: size.height, alignment: .top)
        .background(.black)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: wide ? 25 : 13,
                                          bottomTrailingRadius: wide ? 25 : 13))
        .shadow(color: .black.opacity(wide ? 0.32 : 0), radius: 10, y: 5)
        .animation(reduce ? nil : (model.peeking ? .easeOut(duration: 0.14) : spring), value: size)
        .animation(reduce ? nil : spring, value: model.expanded)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private func preview(_ item: Session) -> some View {
        if model.privacy {
            Label("隐私模式已隐藏会话内容", systemImage: "lock.fill")
                .foregroundStyle(.secondary).frame(maxHeight: .infinity)
        } else {
            let answer = item.answer.isEmpty ? "本轮任务已完成" : String(item.answer.prefix(1800))
            let formatted = try? AttributedString(markdown: answer,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
            VStack(alignment: .leading, spacing: 10) {
                Text(item.label).font(.headline).lineLimit(1)
                Text(formatted ?? AttributedString(answer))
                    .foregroundStyle(.white.opacity(0.84)).lineSpacing(4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(14).background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 14))
                    .allowsHitTesting(false)
                Label("悬停查看详情", systemImage: "cursorarrow").font(.caption).foregroundStyle(.secondary)
            }.padding(.horizontal, 18).padding(.top, 5).padding(.bottom, 14)
        }
    }

    private var header: some View {
        let phase = model.indicator
        return HStack(spacing: 7) {
            Sprite(color: phase == .quiet ? .mint : phase.tint, active: phase.live).frame(width: 18, height: 18)
            if let item = model.alert {
                Text(model.expanded ? item.agent.rawValue + " " + item.phase.rawValue : item.agent.rawValue)
                    .bold().foregroundStyle(phase.tint).lineLimit(1)
            } else if model.expanded { Text(Island.displayName).bold() }
            Spacer(minLength: 0)
            if model.expanded {
                ToolButton(icon: model.muted ? "speaker.slash.fill" : "speaker.wave.2", label: "切换声音") { model.muted.toggle() }
                ToolButton(icon: model.pinned ? "pin.fill" : "pin", label: "固定展开", on: model.pinned) { model.pinned.toggle() }
                ToolButton(icon: model.settings ? "xmark" : "gearshape", label: model.settings ? "返回" : "设置") {
                    model.settings.toggle()
                }
                ToolButton(icon: "chevron.up", label: "收起") { model.show(false) }
            } else {
                Text(model.compactStatus).font(.system(size: model.alert == nil ? 14 : 11, weight: .bold)).monospacedDigit()
                    .foregroundStyle(phase == .quiet ? .white.opacity(0.7) : phase.tint)
                    .lineLimit(1)
                    .padding(.trailing, 3)
            }
        }.padding(.horizontal, model.expanded || model.completion != nil ? 18 : 13)
            .frame(height: model.expanded ? max(model.top, 38) : min(model.top + 5, model.size.height))
            .accessibilityLabel(model.alert.map { $0.agent.rawValue + " " + $0.phase.rawValue } ?? Island.displayName + "，" + model.counts)
    }

    private var list: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ForEach([nil, Agent.codex, Agent.claude], id: \.self) { agent in
                    let current = model.filter == agent
                    Button(agent?.rawValue ?? "全部") { model.filter = agent }
                        .buttonStyle(.plain).font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .foregroundStyle(current ? .black : .white.opacity(0.68))
                        .background(current ? Color.white : .clear, in: Capsule())
                }
                Spacer()
                if let quota = model.snapshot.quotas.last {
                    TimelineView(.everyMinute) { time in
                        HStack(spacing: 5) {
                            Text("Codex  " + quota.window)
                            Text("已用 \(quota.used)%").foregroundStyle(quota.used >= 85 ? .orange : .mint)
                            Text(quota.remaining(at: time.date) + " 重置")
                        }.font(.system(size: 11, weight: .medium)).monospacedDigit()
                            .foregroundStyle(.white.opacity(0.64)).lineLimit(1)
                    }
                }
            }.padding(.horizontal, 16).padding(.vertical, 5)
            if model.visible.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "waveform").font(.title).foregroundStyle(.mint)
                    Text(model.loaded ? "最近七天暂无会话" : "正在读取本地会话…").bold()
                    Text("在 Codex 或 Claude Code 中发起对话后，这里会自动更新。")
                        .foregroundStyle(.secondary).font(.caption)
                }.frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(model.visible) { item in
                            Button { model.selected = item.id } label: {
                                SessionRow(item: item, hidden: model.privacy)
                            }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 10)
                }.id(model.filter)
            }
        }
    }

    private func detail(_ item: Session) -> some View {
        VStack(spacing: 12) {
            HStack {
                ToolButton(icon: "chevron.left", label: "返回会话列表") { model.selected = nil }
                Text(model.privacy ? item.agent.rawValue : item.label).bold().lineLimit(1)
                Spacer()
                Text(item.phase.rawValue).foregroundStyle(item.phase.tint)
                if let resume = item.resume {
                    ToolButton(icon: "terminal", label: "复制恢复命令") {
                        model.copy(resume, confirmation: "已复制恢复命令")
                    }
                }
                if item.threadURL != nil {
                    ToolButton(icon: "arrow.up.right", label: "在 Codex 中打开") { model.open(item) }
                }
            }
            if model.privacy {
                Text("隐私模式已开启").foregroundStyle(.secondary).frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        UserBadge()
                        Text(item.question.isEmpty ? "未记录提问" : item.question)
                        Divider()
                        HStack {
                            Text(item.agent.rawValue).font(.caption.bold()).foregroundStyle(.mint)
                            Spacer()
                            if !item.answer.isEmpty {
                                ToolButton(icon: "doc.on.doc", label: "复制回复") {
                                    model.copy(item.answer, confirmation: "已复制回复")
                                }
                            }
                        }
                        Text(item.answer.isEmpty ? "暂无文字回复" : item.answer)
                        if !item.activity.isEmpty { Text(item.activity).foregroundStyle(item.phase.tint) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled).lineSpacing(4).padding(16)
                }.background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 14))
            }
        }.padding(.horizontal, 18).padding(.top, 8)
    }

    private var preferences: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("设置").font(.title3.bold())
                Toggle("隐藏项目、提问和回复", isOn: $model.privacy)
                Toggle("提醒声音", isOn: Binding(get: { !model.muted }, set: { model.muted = !$0 }))
                LoginToggle()
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Codex Stop · " + (model.hookRegistered ? "已注册" : "未注册"))
                        Spacer()
                        Button(model.hookRegistered ? "移除" : "注册") {
                            model.configureHook(!model.hookRegistered)
                        }.disabled(model.hookBusy)
                    }
                    Text(model.hookError ? "无法更新 hooks.json，请检查文件格式和权限。" :
                         "注册后请在 Codex 的 /hooks 中审核并信任 \(Island.displayName)。未启用时仍通过日志提醒。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                ForEach(Agent.allCases, id: \.self) { agent in
                    HStack {
                        Text(agent == .claude ? "Claude Code" : "Codex")
                        Spacer()
                        Text(model.snapshot.unavailable.contains(agent) ? "目录不可读或不存在" : "本地 · \(model.snapshot.sessions.filter { $0.agent == agent }.count) 个会话")
                            .foregroundStyle(.secondary)
                    }
                }
                ForEach(model.snapshot.quotas, id: \.minutes) { quota in
                    Text("Codex \(quota.window) 已用 \(quota.used)%    \(quota.reset.formatted()) 重置")
                }
                Text("只读最近七天的本机日志。超过 15 分钟没有新记录的进行中会话会标为暂无更新。")
                    .font(.caption).foregroundStyle(.secondary)
                Button("退出 \(Island.displayName)") { NSApp.terminate(nil) }
            }.toggleStyle(.switch).controlSize(.small).padding(22)
        }
    }

    private var footer: some View {
        HStack(spacing: 7) {
            Circle().fill(.mint).frame(width: 6, height: 6)
            Text(model.message.isEmpty ? "本地监听  ·  近 7 天  ·  \(model.visible.count) 个会话" : model.message)
            Spacer()
            Text(model.hotKey ? "⌃ ⌥ G  展开 / 收起" : "快捷键不可用")
        }.font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.6))
            .padding(.horizontal, 20).frame(height: 34)
    }
}

private struct LoginToggle: View {
    @State private var enabled = SMAppService.mainApp.status == .enabled
    @State private var problem = false
    var body: some View {
        Toggle("登录时启动", isOn: Binding(get: { enabled }, set: { value in
            do {
                if value { try SMAppService.mainApp.register() }
                else { try SMAppService.mainApp.unregister() }
                enabled = SMAppService.mainApp.status == .enabled
                problem = enabled != value
            } catch { problem = true }
        }))
        if problem { Button("在系统设置中检查登录项") { SMAppService.openSystemSettingsLoginItems() } }
    }
}

private struct UserBadge: View {
    var body: some View {
        Text("你").font(.system(size: 11, weight: .bold))
            .foregroundStyle(Color(red: 0.86, green: 0.81, blue: 1))
            .padding(.horizontal, 5).frame(height: 16)
            .background(Color(red: 0.22, green: 0.16, blue: 0.35), in: RoundedRectangle(cornerRadius: 5))
            .fixedSize()
    }
}

private struct SessionRow: View {
    static func height(hidden: Bool) -> CGFloat { hidden ? 41 : 71 }

    let item: Session
    let hidden: Bool
    @State private var over = false
    var body: some View {
        HStack(spacing: 12) {
            Sprite(color: item.phase.tint, active: item.phase.live).frame(width: 27, height: 27)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(hidden ? "已隐藏的会话" : item.label).font(.system(size: 14, weight: .semibold))
                    Spacer(minLength: 4)
                    Text(item.agent.rawValue).font(.caption.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                        .fixedSize().foregroundStyle(item.agent == .codex ? .blue : .orange)
                        .background((item.agent == .codex ? Color.blue : .orange).opacity(0.15), in: RoundedRectangle(cornerRadius: 5))
                    Text(item.phase.rawValue).font(.caption.weight(.medium)).foregroundStyle(item.phase.tint).fixedSize()
                }
                if !hidden {
                    if !item.question.isEmpty {
                        HStack(spacing: 6) {
                            UserBadge()
                            Text(String(item.question.prefix(220))).foregroundStyle(.white.opacity(0.8))
                        }
                    }
                    Text(!item.activity.isEmpty ? "正在调用  " + item.activity : item.answer.isEmpty ? item.phase.rawValue : String(item.answer.prefix(220)))
                        .foregroundStyle(.white.opacity(0.52))
                }
            }.lineLimit(1)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12).frame(height: Self.height(hidden: hidden))
        .background(.white.opacity(over ? 0.13 : 0.055), in: RoundedRectangle(cornerRadius: 14))
        .contentShape(Rectangle()).onHover { over = $0 }
    }
}
