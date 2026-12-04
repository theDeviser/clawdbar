import AppKit

/// Touch Bar mic → Claude voice dictation. One control, two gestures:
///   • quick tap (< 0.4s): latch on — tap again to stop
///   • press & hold:       talk while held, stops on release
/// Listening starts on touch-down either way, so no words are lost.
///
/// Routing:
///   • Cursor / VS Code → presses F18, which the installer binds to the
///     extension's `claude-vscode.toggleDictation` command. Dictated text
///     lands in the Claude chat box of the focused window; nothing is sent
///     until you press Enter.
///   • Terminal CLI → holds Claude's push-to-talk key (Space) with
///     key-repeat events, the way a physically held key does.
final class VoiceController {
    enum Target { case editor, terminal }

    static let holdThreshold: TimeInterval = 0.4
    static let editorBundleIDs: Set<String> = [
        "com.todesktop.230313mzl4w4u92", "com.microsoft.VSCode", "com.microsoft.VSCodeInsiders",
        "com.exafunction.windsurf", "com.vscodium",
    ]
    /// Terminals where Claude's push-to-talk (held Space) applies. Anywhere
    /// else, holding Space would just type spaces, so Talk declines.
    static let terminalBundleIDs: Set<String> = [
        "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty",
        "net.kovidgoyal.kitty", "com.github.wez.wezterm", "org.alacritty",
    ]
    static var diagnostics = false

    private(set) var isListening = false
    /// What the bar shows around dictation:
    ///   listening → Talk is on
    ///   transcribing → just stopped; the text is still landing
    ///   review → the text is in the box: Send or Clear for a few seconds
    enum Phase { case idle, listening, transcribing, review }
    private(set) var phase = Phase.idle
    private var phaseTimer: Timer?
    private var targetApp: String?
    /// Time for Claude's dictation to finish inserting text after it stops.
    static let settle: TimeInterval = 1.0
    static let reviewFor: TimeInterval = 10
    private(set) var startedAt: Date?
    private var target: Target = .editor
    private var touchDownAt: Date?
    private var repeatTimer: Timer?
    private var safetyTimer: Timer?

    var onChange: (() -> Void)?
    /// Called instead of starting when macOS would drop our key presses.
    var onNeedsAccess: (() -> Void)?
    /// Called instead of starting when the app in front has no Claude dictation.
    var onUnsupportedApp: (() -> Void)?

    /// Mirrors Claude Code's own voice setting.
    static var isEnabledInClaude: Bool {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json")
        guard let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        if let on = (root["voice"] as? [String: Any])?["enabled"] as? Bool { return on }
        return root["voiceEnabled"] as? Bool ?? false
    }

    // MARK: Gestures

    func touchDown() {
        log("touchDown listening=\(isListening) trusted=\(KeySender.hasAccess) front=\(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?")")
        // Without Accessibility the key press is silently discarded, so
        // never show "listening" when nothing is listening.
        guard KeySender.hasAccess else {
            touchDownAt = nil
            if isListening { markStopped() }
            onNeedsAccess?()
            return
        }
        if isListening {
            stop() // tap while latched
            touchDownAt = nil
            return
        }
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        guard Self.editorBundleIDs.contains(front) || Self.terminalBundleIDs.contains(front) else {
            touchDownAt = nil
            onUnsupportedApp?()
            return
        }
        touchDownAt = Date()
        start()
    }

    func touchUp() {
        guard let t = touchDownAt else { return }
        touchDownAt = nil
        if Date().timeIntervalSince(t) >= Self.holdThreshold { stop() }
    }

    /// Sending the prompt stops dictation in Claude itself — just drop the
    /// indicator (a keypress here would switch it back on).
    func promptSubmitted() {
        if isListening, target == .terminal { releaseSpace() }
        if isListening { markStopped() }
        setPhase(.idle)
    }

    // MARK: Send and Clear (adaptive buttons while dictating)

    /// Stop if needed, let the transcript land, then press Return.
    func send() {
        guard KeySender.hasAccess else { onNeedsAccess?(); return }
        let wait = isListening ? Self.settle : (phase == .transcribing ? Self.settle / 2 : 0)
        if isListening { stop(review: false) }
        setPhase(.transcribing)
        after(wait) { [weak self] in
            guard let self = self else { return }
            if self.stillInTarget() { KeySender.tap(KeySender.returnKey); Sounds.play(.tap) }
            self.setPhase(.idle)
        }
    }

    /// Stop if needed, then empty the input box.
    func clear() {
        guard KeySender.hasAccess else { onNeedsAccess?(); return }
        let wait = isListening ? Self.settle : 0
        if isListening { stop(review: false) }
        setPhase(.transcribing)
        after(wait) { [weak self] in
            guard let self = self else { return }
            if self.stillInTarget() {
                switch self.target {
                case .editor: KeySender.tap(KeySender.aKey, flags: .maskCommand); KeySender.tap(KeySender.deleteKey)
                case .terminal: KeySender.tap(KeySender.uKey, flags: .maskControl)
                }
            }
            self.setPhase(.idle)
        }
    }

    /// Keys only ever go to the app dictation started in.
    private func stillInTarget() -> Bool {
        targetApp != nil && NSWorkspace.shared.frontmostApplication?.bundleIdentifier == targetApp
    }

    private func after(_ s: TimeInterval, _ f: @escaping () -> Void) {
        phaseTimer?.invalidate()
        phaseTimer = Timer.scheduledTimer(withTimeInterval: s, repeats: false) { _ in f() }
    }

    private func setPhase(_ p: Phase) {
        if p == .idle { phaseTimer?.invalidate(); phaseTimer = nil }
        phase = p
        onChange?()
    }

    // MARK: Internals

    private func start() {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        targetApp = front
        target = Self.editorBundleIDs.contains(front) ? .editor : .terminal
        phaseTimer?.invalidate()
        switch target {
        case .editor:
            log("start → F18 (toggleDictation)")
            KeySender.tap(KeySender.f18)
        case .terminal:
            log("start → hold Space")
            KeySender.key(KeySender.space, down: true)
            repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.033, repeats: true) { _ in
                KeySender.key(KeySender.space, down: true, autorepeat: true)
            }
        }
        isListening = true
        phase = .listening
        startedAt = Date()
        Sounds.play(.talkStart)
        // Claude ends dictation after 10 minutes; never outlive that.
        safetyTimer = Timer.scheduledTimer(withTimeInterval: 600, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            if self.target == .terminal { self.releaseSpace() }
            self.markStopped()
        }
        onChange?()
    }

    /// `review`: after a normal stop, offer Send/Clear while the text lands.
    private func stop(review: Bool = true) {
        guard isListening else { return }
        switch target {
        case .editor: log("stop → F18"); KeySender.tap(KeySender.f18)
        case .terminal: log("stop → release Space"); releaseSpace()
        }
        Sounds.play(.talkStop)
        markStopped()
        if review {
            setPhase(.transcribing)
            after(Self.settle) { [weak self] in
                self?.setPhase(.review)
                self?.after(Self.reviewFor) { self?.setPhase(.idle) }
            }
        }
    }

    private func releaseSpace() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        KeySender.key(KeySender.space, down: false)
    }

    private func markStopped() {
        safetyTimer?.invalidate()
        safetyTimer = nil
        isListening = false
        if phase == .listening { phase = .idle }
        startedAt = nil
        onChange?()
    }

    private func log(_ msg: String) {
        guard Self.diagnostics else { return }
        let url = Config.directory.appendingPathComponent("voice.log")
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(msg)\n"
        if let h = try? FileHandle(forWritingTo: url) {
            h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close()
        } else {
            try? line.write(to: url, atomically: true, encoding: .utf8)
            chmod(url.path, 0o600)
        }
    }
}
