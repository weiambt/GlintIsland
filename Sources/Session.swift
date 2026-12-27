import Foundation

typealias Object = [String: Any]

enum Agent: String, CaseIterable {
    case codex = "Codex", claude = "Claude"
}

enum Phase: String {
    case working = "进行中", waiting = "等你回答", done = "已完成"
    case failed = "出错", stopped = "已中断", quiet = "暂无更新"

    var live: Bool { self == .working || self == .waiting }
}

struct Quota: Equatable {
    let minutes: Int
    let used: Int
    let reset: Date
    var window: String {
        if minutes % 1440 == 0 { return "\(minutes / 1440)d" }
        if minutes % 60 == 0 { return "\(minutes / 60)h" }
        return "\(minutes)m"
    }

    func remaining(at time: Date) -> String {
        let m = max(1, Int(ceil(reset.timeIntervalSince(time) / 60)))
        if m >= 1440 { return "\(m / 1440)d \(m / 60 % 24)h" }
        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
    }
}

struct Session: Identifiable, Equatable {
    let agent: Agent
    var key: String
    var updated: Date
    var phase: Phase = .quiet
    var cwd = ""
    var title = ""
    var question = ""
    var answer = ""
    var activity = ""
    var quotas: [Quota] = []
    var quotaStamp = ""
    var completionID: String?
    var activeTurnID: String?
    var id: String { agent.rawValue + key }
    var project: String { (cwd as NSString).lastPathComponent }
    var label: String {
        let subject = title.isEmpty ? String(question.prefix(90)) : title
        return [project, subject].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var threadURL: URL? {
        guard agent == .codex, UUID(uuidString: key) != nil else { return nil }
        return URL(string: "codex://threads/" + key)
    }

    // Only a UUID can enter a command. Never interpolate the working directory.
    var resume: String? {
        guard UUID(uuidString: key) != nil else { return nil }
        return agent == .claude ? "claude --resume " + key : "codex resume " + key
    }

    mutating func ingest(_ row: Object) {
        guard let type = row["type"] as? String else { return }
        if agent == .claude {
            claude(type, row)
        } else if let payload = row["payload"] as? Object {
            codex(type, payload, stamp: row["timestamp"] as? String ?? "")
        }
    }

    private mutating func start(_ prompt: String = "") {
        question = String(prompt.prefix(8000))
        phase = .working
        answer = ""
        activity = ""
    }

    private mutating func ask(_ raw: String) {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("# Files mentioned by the user:"), let split = text.range(of: "## My request:") {
            text = String(text[split.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let wrappers = ["<environment_context", "<permissions instructions", "# AGENTS.md instructions",
                        "<codex_internal_context", "<system-reminder", "<turn_aborted", "<local-command-"]
        guard !text.isEmpty, !wrappers.contains(where: text.hasPrefix) else { return }
        start(text)
    }

    private func text(_ content: Any?) -> String {
        if let string = content as? String { return string }
        let blocks = content as? [Object] ?? []
        return blocks.compactMap { block -> String? in
            guard let kind = block["type"] as? String,
                  ["text", "Text", "input_text", "output_text"].contains(kind) else { return nil }
            return block["text"] as? String
        }.joined(separator: "\n")
    }

    private mutating func reply(_ raw: String) {
        guard !raw.isEmpty else { return }
        answer = String(raw.prefix(24000))
        if raw.count > 24000 { answer += "\n…（请在原会话查看全文）" }
        activity = ""
    }

    private mutating func tool(_ name: String) {
        activity = String(name.prefix(64))
        phase = ["AskUserQuestion", "ExitPlanMode", "request_user_input"].contains(name) ? .waiting : .working
    }

    private mutating func codex(_ type: String, _ p: Object, stamp: String) {
        let kind = p["type"] as? String ?? ""
        switch type {
        case "session_meta":
            key = p["id"] as? String ?? key
            cwd = p["cwd"] as? String ?? cwd
        case "turn_context":
            activeTurnID = p["turn_id"] as? String ?? activeTurnID
            cwd = p["cwd"] as? String ?? cwd
        case "event_msg":
            switch kind {
            case "task_started", "turn_started":
                activeTurnID = p["turn_id"] as? String
                start()
            case "user_message": ask(text(p["message"]))
            case "agent_message": reply(text(p["message"]))
            case "item_completed":
                guard let item = p["item"] as? Object else { return }
                switch item["type"] as? String {
                case "UserMessage": ask(text(item["content"]))
                case "AgentMessage": reply(text(item["content"]))
                default: break
                }
            case "task_complete", "turn_completed":
                reply(text(p["last_agent_message"]))
                phase = p["error"] == nil || p["error"] is NSNull ? .done : .failed
                if phase == .done {
                    completionID = p["turn_id"] as? String ?? (stamp.isEmpty ? nil : stamp)
                }
                activity = ""
            case "turn_aborted": phase = .stopped; activity = ""
            case "error": phase = .failed; activity = ""
            case "exec_approval_request", "apply_patch_approval_request", "request_user_input":
                phase = .waiting
            case "token_count":
                guard let rates = p["rate_limits"] as? Object,
                      (rates["limit_id"] as? String ?? "codex") == "codex" else { return }
                let limits = ["primary", "secondary"].compactMap { name -> Quota? in
                    guard let q = rates[name] as? Object, let used = q["used_percent"] as? Double,
                          (0...100).contains(used), let minutes = q["window_minutes"] as? Int,
                          minutes > 0, let reset = q["resets_at"] as? Double else { return nil }
                    return Quota(minutes: minutes, used: Int(used.rounded()), reset: Date(timeIntervalSince1970: reset))
                }
                if !limits.isEmpty { quotas = limits; quotaStamp = stamp }
            default: break
            }
        case "response_item":
            switch kind {
            case "message":
                let value = text(p["content"])
                if p["role"] as? String == "assistant" { reply(value) }
                if p["role"] as? String == "user", question.isEmpty { ask(value) }
            case "function_call", "custom_tool_call": tool(p["name"] as? String ?? "调用工具")
            case "function_call_output", "custom_tool_call_output": phase = .working; activity = ""
            default: break
            }
        default: break
        }
    }

    private mutating func claude(_ type: String, _ row: Object) {
        guard row["isSidechain"] as? Bool != true else { return }
        key = row["sessionId"] as? String ?? key
        cwd = row["cwd"] as? String ?? cwd
        let message = row["message"] as? Object ?? [:]
        let blocks = message["content"] as? [Object] ?? []
        switch type {
        case "custom-title": title = row["customTitle"] as? String ?? title
        case "user":
            if blocks.contains(where: { $0["type"] as? String == "tool_result" }) {
                phase = .working; activity = ""
            } else if row["isMeta"] as? Bool != true {
                ask(text(message["content"]))
            }
        case "assistant":
            reply(text(message["content"]))
            if row["isApiErrorMessage"] as? Bool == true { phase = .failed }
            else if let call = blocks.last(where: { $0["type"] as? String == "tool_use" }) {
                tool(call["name"] as? String ?? "调用工具")
            } else {
                switch message["stop_reason"] as? String {
                case "end_turn", "stop_sequence": phase = .done
                case "max_tokens", "refusal": phase = .stopped
                default: phase = .working
                }
            }
        case "system":
            if row["subtype"] as? String == "api_error" { phase = .failed }
            if row["subtype"] as? String == "turn_duration", phase == .working { phase = .done }
        default: break
        }
    }
}
