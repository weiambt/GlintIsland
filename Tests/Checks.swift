import Foundation

func check(_ condition: @autoclosure () -> Bool, _ message: String, line: Int = #line) {
    if !condition() {
        print("FAIL line \(line) · \(message)")
        exit(1)
    }
    print("PASS · \(message)")
}

let uuid = "22222222-1111-4000-8000-333333333333"

func events() {
    var c = Session(agent: .codex, key: uuid, updated: Date())
    func event(_ payload: Object) { c.ingest(["type": "event_msg", "payload": payload]) }
    event(["type": "task_started"])
    event(["type": "item_completed", "item": ["type": "UserMessage", "content": [["type":"text", "text":"你好"]]]])
    event(["type": "item_completed", "item": ["type": "AgentMessage", "content": [["type":"Text", "text":"进度"]]]])
    check(c.question == "你好" && c.answer == "进度" && c.phase == .working, "Codex new item text")
    event(["type":"request_user_input"])
    check(c.phase == .waiting, "Codex waits")
    event(["type":"task_complete", "last_agent_message":"完成"])
    check(c.phase == .done && c.answer == "完成", "Codex completion")
    event(["type":"task_started"])
    event(["type":"user_message","message":"修改"])
    event(["type":"agent_message","message":"正在写"])
    check(c.question == "修改" && c.answer == "正在写", "legacy event messages")
    event(["type":"turn_aborted"])
    check(c.phase == .stopped, "abort")
    event(["type":"task_complete","error":"failed"])
    check(c.phase == .failed, "failure")
    check(c.threadURL?.absoluteString == "codex://threads/" + uuid && c.resume == "codex resume " + uuid, "Codex deep link")
    var a = Session(agent:.claude, key:uuid, updated:Date())
    a.ingest(["type":"user","message":["content":"检查"]])
    a.ingest(["type":"assistant","message":["content":[["type":"tool_use","name":"AskUserQuestion"]]]])
    check(a.phase == .waiting, "Claude question")
    a.ingest(["type":"user","message":["content":[["type":"tool_result","content":"秘密"]]]])
    check(a.question == "检查" && a.phase == .working, "tool result stays out of prompt")
    a.ingest(["type":"assistant","message":["stop_reason":"end_turn","content":[["type":"thinking","thinking":"hidden"],["type":"text","text":"通过"]]]])
    check(a.answer == "通过" && a.phase == .done, "Claude completion without thinking")
    a.ingest(["type":"system","subtype":"api_error"])
    check(a.phase == .failed && a.resume == "claude --resume " + uuid, "Claude error and resume")
    a.key = "bad; echo"
    check(a.resume == nil && a.threadURL == nil, "reject unsafe id")
}

func files() throws {
    let fm = FileManager.default
    let home = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? fm.removeItem(at: home) }
    let m = Monitor(home: home, environment: [:])
    check(m.scan().unavailable.count == 2, "missing directories")
    let dir = m.codex.appendingPathComponent("sessions/2026/01/01")
    let projects = m.claude.appendingPathComponent("projects/demo")
    for d in [dir, projects] { try fm.createDirectory(at: d, withIntermediateDirectories: true) }
    let log = dir.appendingPathComponent(uuid + ".jsonl")
    func append(_ s: String) throws {
        let f = try FileHandle(forWritingTo: log)
        defer { try? f.close() }
        try f.seekToEnd()
        try f.write(contentsOf: Data(s.utf8))
    }
    try Data("bad\n".utf8).write(to: log)
    let now = Date()
    let reset = Int(now.timeIntervalSince1970) + 120
    try append("""
    {"type":"session_meta","payload":{"id":"\(uuid)","cwd":"/tmp/demo"}}
    {"type":"event_msg","payload":{"type":"task_started"}}
    {"type":"event_msg","payload":{"type":"token_count","rate_limits":{"primary":{"used_percent":8,"window_minutes":10080,"resets_at":\(reset)}}}}
    {"type":"event_msg","payload":{"type":"user_message","message":"Split
    """)
    let first = m.scan()
    check(first.sessions.count == 1 && first.sessions.first?.question == "", "ignore broken row and pending tail")
    check(first.quotas.first?.used == 8 && first.quotas.first?.window == "7d", "7d used 8%")
    try append("\"}}\n")
    check(m.hasPendingWrites(), "detect a log growing before a close notification")
    check(m.scan().sessions.first?.question == "Split", "complete split JSON")
    check(!m.hasPendingWrites(), "unchanged transcripts need no rescan")
    try append("{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\"}}\n")
    let last = m.scan()
    check(last.alerts(since:first).count == 1 && m.scan().alerts(since:last).isEmpty, "exactly one completion alert")
    try append("""
    {"type":"event_msg","payload":{"type":"task_started"}}
    {"type":"event_msg","payload":{"type":"task_complete","turn_id":"second"}}

    """)
    let fast = m.scan()
    check(fast.alerts(since:last).count == 1, "complete between scans")
    check(m.scan().alerts(since:fast).isEmpty, "no replay after refresh")
    try append("{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_started\"}}\n")
    let quiet = m.scan(at:now.addingTimeInterval(1000))
    check(quiet.sessions.first?.phase == .quiet, "silent long task")
    try append("{\"type\":\"event_msg\",\"payload\":{\"type\":\"turn_completed\",\"turn_id\":\"third\"}}\n")
    check(m.scan().alerts(since:quiet).count == 1, "completion after 15 minutes of silence")
    let baseline = m.scan()
    let freshFile = dir.appendingPathComponent("quick.jsonl")
    try Data("{\"type\":\"event_msg\",\"payload\":{\"type\":\"task_complete\",\"turn_id\":\"new\"}}\n".utf8).write(to: freshFile)
    let fresh = m.scan()
    check(fresh.alerts(since:baseline).count == 1, "first short turn in a new file")
    check(fresh.alerts(since:Snapshot()).isEmpty, "no alerts for startup history")
    try fm.removeItem(at:freshFile)
    check(m.scan(at:now.addingTimeInterval(130)).quotas.isEmpty, "expired quota hidden")
    try Data("{\"type\":\"event_msg\",\"payload\":{\"type\":\"turn_aborted\"}}\n".utf8).write(to: log)
    let cut = m.scan().sessions.first
    check(cut?.phase == .stopped && cut?.question == "", "truncated file starts clean")
    for i in 0..<16 {
        let row = "{\"type\":\"user\",\"sessionId\":\"\(i)\",\"message\":{\"content\":\"Task\"}}\n"
        try Data(row.utf8).write(to: projects.appendingPathComponent("\(i).jsonl"))
    }
    try fm.copyItem(at: projects.appendingPathComponent("0.jsonl"), to: projects.appendingPathComponent("duplicate.jsonl"))
    check(m.scan().sessions.filter { $0.phase.live }.count == 16, "16 parallel sessions, duplicate ignored")
    check(m.scan(at:now.addingTimeInterval(1000)).sessions.first?.phase == .quiet, "inactive work times out")
    try Data("""
    {"type":"event_msg","payload":{"type":"user_message","message":"Older prompt"}}
    \(String(repeating:"x",count:2_200_000))
    {"type":"event_msg","payload":{"type":"task_complete","last_agent_message":"Result"}}

    """.utf8).write(to:log,options:.atomic)
    let recovered = Monitor(home: home, environment: [:]).scan().sessions.first { $0.agent == .codex }
    check(recovered?.question == "Older prompt" && recovered?.answer == "Result", "prompt before large tool payload")
    _ = m.scan()
    try append("""
    {"type":"event_msg","payload":{"type":"task_started"}}
    {"type":"event_msg","payload":{"type":"user_message","message":"A new question"}}
    \(String(repeating:"x", count:2_200_000))
    {"type":"event_msg","payload":{"type":"task_complete","last_agent_message":"New result"}}

    """)
    let burst = m.scan().sessions.first { $0.agent == .codex }
    check(burst?.question == "A new question" && burst?.answer == "New result", "rapid append never pairs a stale prompt with a new reply")
    try fm.removeItem(at: log)
    check(m.scan().sessions.count == 16 && m.scan(at:now.addingTimeInterval(8 * 86400)).sessions.isEmpty, "evict deleted and old files")
}

func local() {
    let m = Monitor()
    let first = m.scan()
    for source in Agent.allCases {
        let matches = first.sessions.filter { $0.agent == source }
        let pairs = matches.filter { !$0.question.isEmpty && !$0.answer.isEmpty }.count
        print("\(source.rawValue): \(matches.count) recent, \(pairs) prompt/answer pairs")
        check(pairs > 0, "live directory has both message roles")
    }
    check(first.quotas.contains { $0.reset > Date() }, "live quota")
    let second = m.scan()
    check(Set(second.sessions.map(\.id)).count == second.sessions.count, "no duplicate IDs after rescan")
}

@main struct Checks {
    static func main() throws {
        switch CommandLine.arguments.last {
        case "events": events()
        case "files": try files()
        case "local": local()
        default: events(); try files()
        }
    }
}
