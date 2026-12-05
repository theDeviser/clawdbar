import Foundation

/// What Claude is doing right now, driven by hook events.
///   thinking → a rotating spinner verb ("Pondering…"), from the same
///              `spinnerVerbs` setting Claude Code uses
///   tool     → the real action, from PreToolUse ("Reading Foo.swift")
final class ActivityTracker {
    enum State: Equatable {
        case ready, thinking, tool(String), permission, waiting, done
    }

    private(set) var state: State = .ready
    /// The current tool changes files or runs commands (Clawd hammers).
    private(set) var building = false
    private var turnStart: Date?
    private var turnDuration: TimeInterval?
    private var verbIndex = 0
    private var verbChangedAt = Date()
    private var timer: Timer?
    private var settleTimer: Timer?
    private(set) var edited: Set<String> = []
    private(set) var commands = 0
    /// Subagents started in this session (Agent/Task calls) that haven't
    /// stopped yet. Parallel agents all report under the parent's session.
    private(set) var agents = 0
    /// Claude ended its turn while agents were still running.
    private var turnEndedEarly = false
    private let verbs: [String] = SpinnerVerbs.load().shuffled()
    /// Tool calls in every session since launch: each is a block in Clawd's
    /// side project (a count only).
    private(set) static var toolCalls = 0

    var onUpdate: (() -> Void)?

    deinit { timer?.invalidate(); settleTimer?.invalidate() }

    var isWorking: Bool {
        switch state {
        case .thinking, .tool: return true
        default: return agents > 0
        }
    }

    // MARK: Events

    func ready() {
        guard !isWorking else { return }
        state = .ready
        notify()
    }

    func startTurn() {
        settleTimer?.invalidate()
        edited = []; commands = 0
        turnEndedEarly = false
        turnStart = Date()
        turnDuration = nil
        nextVerb()
        state = .thinking
        startTimer()
        notify()
    }

    func tool(name: String, input: [String: Any]) {
        if turnStart == nil { turnStart = Date() }
        Self.toolCalls += 1
        building = ["Edit", "MultiEdit", "Write", "NotebookEdit", "Bash"].contains(name)
        switch name {
        case "Edit", "MultiEdit", "Write", "NotebookEdit":
            if let f = (input["file_path"] ?? input["notebook_path"]) as? String { edited.insert(f) }
        case "Bash": commands += 1
        default: break
        }
        state = .tool(Self.describe(name, input))
        startTimer()
        notify()
    }

    func toolFinished() {
        switch state {
        case .tool, .permission, .waiting:
            nextVerb()
            state = .thinking
            startTimer()
            notify()
        default: break
        }
    }

    func needsPermission() { state = .permission; notify() }
    func waiting() { state = .waiting; notify() }

    func agentStarted() { agents += 1; notify() }

    /// Returns true when this was the last agent of a turn Claude already
    /// ended, so the whole turn is now done.
    @discardableResult
    func agentFinished() -> Bool {
        guard agents > 0 else { return false }
        agents -= 1
        if agents == 0 && turnEndedEarly {
            turnEndedEarly = false
            finishTurn()
            return true
        }
        notify()
        return false
    }

    func finishTurn() {
        // Background agents outlive the turn: keep showing them as working.
        if agents > 0 {
            turnEndedEarly = true
            state = .thinking
            startTimer()
            notify()
            return
        }
        if let s = turnStart { turnDuration = Date().timeIntervalSince(s) }
        turnStart = nil
        state = .done
        stopTimer()
        notify()
        // "Done" is news for a minute, then the bar settles back to Ready.
        settleTimer?.invalidate()
        settleTimer = Timer.scheduledTimer(withTimeInterval: Self.doneFor, repeats: false) { [weak self] _ in
            guard let self = self, self.state == .done else { return }
            self.state = .ready
            self.notify()
        }
    }

    static let doneFor: TimeInterval = 60

    func reset() {
        agents = 0; turnEndedEarly = false
        state = .ready
        turnStart = nil
        stopTimer()
        notify()
    }

    /// Claude is busy on a turn (thinking or using a tool), and for how long.
    var busyFor: TimeInterval? {
        switch state {
        case .thinking, .tool: return turnStart.map { Date().timeIntervalSince($0) }
        default: return nil
        }
    }

    // MARK: Display

    var title: String {
        let base = baseTitle
        guard agents > 0 else { return base }
        let n = agents == 1 ? "1 agent" : "\(agents) agents"
        switch state {
        case .permission, .waiting: return base
        case .tool(let d) where !d.hasPrefix("Agent: "):
            return "\(n) · \(d)"
        default: return "\(n) working"
        }
    }

    private var baseTitle: String {
        switch state {
        case .ready: return "Ready"
        case .thinking: return verbs.isEmpty ? "Thinking…" : verbs[verbIndex % verbs.count] + "…"
        case .tool(let d): return d
        case .permission: return "Needs your permission"
        case .waiting: return "Waiting for you"
        case .done:
            let n = edited.count
            if n > 0 { return n == 1 ? "Done · edited \((edited.first! as NSString).lastPathComponent)" : "Done · \(n) files edited" }
            if commands > 0 { return commands == 1 ? "Done · ran 1 command" : "Done · ran \(commands) commands" }
            return "Done"
        }
    }

    /// Elapsed time while working, turn length once done.
    var detail: String? {
        if let s = turnStart, isWorking || state == .permission || state == .waiting {
            return Self.format(Date().timeIntervalSince(s))
        }
        if state == .done, let d = turnDuration { return Self.format(d) }
        return nil
    }

    // MARK: Internals

    private func nextVerb() {
        verbIndex += 1
        verbChangedAt = Date()
    }

    private func startTimer() {
        guard timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.state == .thinking, Date().timeIntervalSince(self.verbChangedAt) >= 4 {
                self.nextVerb()
            }
            self.notify()
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func notify() {
        DispatchQueue.main.async { self.onUpdate?() }
    }

    static func format(_ t: TimeInterval) -> String {
        let s = Int(t)
        if s < 60 { return "\(s)s" }
        if s < 3600 { return String(format: "%dm %02ds", s / 60, s % 60) }
        return String(format: "%dh %02dm", s / 3600, (s % 3600) / 60)
    }

    /// Turns a tool call into a short, human sentence.
    static func describe(_ name: String, _ input: [String: Any]) -> String {
        func base(_ key: String) -> String? {
            (input[key] as? String).map { ($0 as NSString).lastPathComponent }
        }
        func short(_ s: String, _ n: Int = 36) -> String {
            let one = s.replacingOccurrences(of: "\n", with: " ")
            return one.count > n ? String(one.prefix(n - 1)) + "…" : one
        }
        switch name {
        case "Read": return "Reading " + (base("file_path") ?? "a file")
        case "Edit", "MultiEdit": return "Editing " + (base("file_path") ?? "a file")
        case "Write": return "Writing " + (base("file_path") ?? "a file")
        case "NotebookEdit": return "Editing " + (base("notebook_path") ?? "a notebook")
        case "Bash":
            if let d = input["description"] as? String, !d.isEmpty { return short(d) }
            if let c = input["command"] as? String {
                return "Running " + (c.split(separator: " ").first.map(String.init) ?? "a command")
            }
            return "Running a command"
        case "Grep", "Glob":
            return "Searching " + short((input["pattern"] as? String) ?? "files", 24)
        case "WebSearch": return "Searching the web"
        case "WebFetch":
            if let u = (input["url"] as? String).flatMap(URL.init(string:)), let h = u.host { return "Reading " + h }
            return "Reading a web page"
        case "Agent", "Task":
            return "Agent: " + short((input["description"] as? String) ?? "working", 28)
        case "Skill": return "Using skill " + ((input["skill"] as? String) ?? "")
        case "TodoWrite": return "Updating the plan"
        case "AskUserQuestion": return "Asking you a question"
        default:
            if name.hasPrefix("mcp__") {
                let parts = name.components(separatedBy: "__")
                if parts.count >= 2 {
                    let server = parts[1].replacingOccurrences(of: "claude_ai_", with: "")
                        .replacingOccurrences(of: "_", with: " ")
                    return "Using " + server
                }
            }
            return "Using " + name
        }
    }
}

/// Spinner verbs: honours Claude Code's `spinnerVerbs` setting
/// ({"mode": "replace"|"append", "verbs": [...]}) in ~/.claude/settings.json.
enum SpinnerVerbs {
    static let defaults = [
        "Pondering", "Combobulating", "Ruminating", "Cogitating", "Noodling",
        "Percolating", "Mulling", "Brewing", "Conjuring", "Contemplating",
        "Deliberating", "Musing", "Synthesizing", "Tinkering", "Simmering",
        "Marinating", "Wrangling", "Clauding", "Spelunking", "Finagling",
        "Puttering", "Discombobulating", "Reticulating", "Transmuting",
        "Hatching", "Incubating", "Forging", "Crafting", "Computing", "Thinking",
    ]

    static func load() -> [String] {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claude/settings.json")
        guard let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sv = root["spinnerVerbs"] else { return defaults }
        if let list = sv as? [String], !list.isEmpty { return list }
        if let obj = sv as? [String: Any], let list = obj["verbs"] as? [String], !list.isEmpty {
            return (obj["mode"] as? String) == "replace" ? list : defaults + list
        }
        return defaults
    }
}
