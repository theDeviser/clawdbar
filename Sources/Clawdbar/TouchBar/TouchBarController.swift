import AppKit
import PostHog

/// The Touch Bar never shrinks an item that doesn't fit — it silently drops
/// whole items from the end. So the entire bar is ONE item with a fixed
/// width; inside it every widget is fixed-size except the status text, which
/// truncates with "…". Long text can't evict anything.
enum Layout {
    /// Usable width between macOS's ✕ button and the collapsed Control
    /// Strip (13" Touch Bar), minus headroom.
    static let width: CGFloat = 624
    static let spacing: CGFloat = 8
}

final class TouchBarController: NSObject, NSTouchBarDelegate {
    enum Mode: Equatable {
        case status
        case permission(message: String)
    }

    private var config: Config
    private let usage: PlanUsage
    /// The session on show (the app picks the most urgent one).
    var activity: ActivityTracker { didSet { if activity !== oldValue { update() } } }
    private let voice: VoiceController
    /// False for the Settings preview: no shared callbacks, no key presses.
    private let live: Bool
    var onOpenSettings: (() -> Void)?
    var onMascotSwipe: ((Int) -> Void)?
    var onStatusTap: (() -> Void)?

    private var presentedBar: NSTouchBar?
    private var mode: Mode = .status

    // Live views (owned by the presented bar).
    private weak var mascot: MascotView?
    private weak var titleLabel: NSTextField?
    private weak var detailLabel: NSTextField?
    private weak var fiveHourView: LimitBarView?
    private weak var sevenDayView: LimitBarView?
    private weak var micView: MicButtonView?
    private weak var modelBadge: ModelBadgeView?
    private weak var sendButton: NSButton?
    private weak var clearButton: NSButton?
    /// The active session's permission mode and effort (from hooks).
    /// Last Claude event or touch; the idle parade starts after a while.
    var lastEvent = Date()
    /// Idle scenes over the status area, taking turns: in winter sleigh ride,
    /// parade, duel; otherwise parade, duel.
    enum Scene { case parade, sleigh, duel }
    /// A scene asked for from the menu: runs until then, or until a touch.
    private var askedScene: (scene: Scene, until: Date)?
    private var sceneEndTimer: Timer?
    private var idleScenes: [Scene] = [.parade, .duel]
    private var idleIndex = 0
    private var idleScene: Scene { idleScenes[idleIndex % idleScenes.count] }
    private var sceneShowing: Scene?
    private var sceneWasAsked = false

    /// Start a scene now, for 30 seconds (a touch ends it sooner).
    func startScene(_ scene: Scene, for seconds: TimeInterval = 30) {
        askedScene = (scene, Date().addingTimeInterval(seconds))
        sceneEndTimer?.invalidate()
        sceneEndTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            self?.askedScene = nil; self?.update()
        }
        update()
    }
    func startParade() { startScene(.parade) }
    private weak var parade: ParadeView?
    private weak var sleigh: SleighView?
    private weak var duel: DuelView?
    private weak var snow: SnowView?
    private var idleTimer: Timer?
    var sessionMode: String? { didSet { update() } }
    var sessionEffort: String? { didSet { update() } }
    private weak var spacer: NSView?

    // A short message that temporarily replaces the status text: a limit's
    // reset time, or a missing-permission hint. Longest variant that fits wins.
    private var flashLines: [String]?
    private var flashColor = Palette.primary
    private var flashTimer: Timer?
    private weak var peekBar: LimitBarView?
    private var restSince: Date?
    private var restTimer: Timer?

    init(config: Config, usage: PlanUsage, activity: ActivityTracker, voice: VoiceController, live: Bool = true) {
        self.config = config
        self.usage = usage
        self.activity = activity
        self.voice = voice
        self.live = live
        super.init()
        guard live else { return }
        usage.onUpdate = { [weak self] in self?.update() }
        voice.onChange = { [weak self] in self?.micView?.refresh(); self?.update() }
        voice.onNeedsAccess = { [weak self] in self?.needAccess() }
        voice.onUnsupportedApp = { [weak self] in
            self?.flash(["Talk works in Cursor, VS Code and terminals", "Talk works in editors & terminals", "Talk isn't available here"],
                        color: Palette.amber)
        }
    }

    // MARK: - Presenting

    func show(_ mode: Mode) {
        if presentedBar != nil && mode == self.mode { update(); return }
        self.mode = mode
        dismiss()
        let bar = NSTouchBar()
        bar.delegate = self
        bar.defaultItemIdentifiers = [.claudeBar]
        TouchBarPresenter.present(bar)
        presentedBar = bar
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.update() }
        update()
    }

    func dismiss() {
        guard let bar = presentedBar else { return }
        TouchBarPresenter.dismiss(bar)
        presentedBar = nil
        idleTimer?.invalidate(); idleTimer = nil
    }

    /// New settings → rebuild in place.
    func apply(_ config: Config) {
        self.config = config
        guard presentedBar != nil else { return }
        let current = mode
        dismiss()
        show(current)
    }

    /// Refreshes the live views (all weak: a no-op once the bar is gone).
    func update() {
        let permission: Bool = { if case .permission = mode { return true }; return false }()

        let rest = permission ? nil : usage.exhausted
        if rest != nil, restSince == nil { restSince = Date(); Sounds.play(.rest) }
        if rest == nil { restSince = nil }
        // While resting, keep the rotating line and countdown moving.
        if rest != nil, restTimer == nil {
            restTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in self?.update() }
        } else if rest == nil {
            restTimer?.invalidate(); restTimer = nil
        }

        // Dictation takes over the right side: Send / Clear instead of limits.
        let vp = voice.phase
        let voiceUI = vp != .idle && !permission
        for v in [sendButton, clearButton] as [NSView?] { v?.isHidden = !voiceUI }
        for v in [fiveHourView, sevenDayView] as [NSView?] { v?.isHidden = voiceUI }

        modelBadge?.model = ClaudeSettings.defaultModel
        modelBadge?.note = {
            switch sessionMode {
            case "plan": return "plan"
            case "acceptEdits": return "auto-edit"
            case "bypassPermissions": return "no asks"
            default: return sessionEffort
            }
        }()

        mascot?.mood = {
            if voice.isListening { return .listening }
            if vp == .transcribing { return .thinking }
            if permission { return .alert }
            if rest != nil { return .resting }
            switch activity.state {
            case .ready: return .idle
            case .thinking: return .thinking
            case .tool: return activity.building ? .building : .working
            case .permission, .waiting: return .alert
            case .done: return .happy
            }
        }()

        if case let .permission(message) = mode {
            titleLabel?.stringValue = Self.shortPermission(message)
            titleLabel?.textColor = Palette.amber
        } else {
            titleLabel?.stringValue = activity.title
            titleLabel?.textColor = {
                switch activity.state {
                case .permission, .waiting: return Palette.amber
                case .done: return Palette.green
                case .ready: return Palette.secondary
                case .thinking, .tool: return Palette.primary
                }
            }()
        }
        detailLabel?.stringValue = activity.detail ?? ""
        switch voice.phase {
        case .listening where !permission:
            titleLabel?.stringValue = "Listening…"
            titleLabel?.textColor = Palette.primary
            detailLabel?.stringValue = voice.startedAt.map { ActivityTracker.format(Date().timeIntervalSince($0)) } ?? ""
        case .transcribing where !permission:
            titleLabel?.stringValue = "Transcribing…"
            titleLabel?.textColor = Palette.secondary
            detailLabel?.stringValue = ""
        case .review where !permission:
            titleLabel?.stringValue = "Ready to send"
            titleLabel?.textColor = Palette.green
            detailLabel?.stringValue = ""
        default: break
        }
        if let rest = rest, let since = restSince, !voiceUI {
            titleLabel?.stringValue = BreakTime.current(until: rest.resetsAt, weekly: rest.weekly, since: since)
            titleLabel?.textColor = Palette.secondary
            detailLabel?.stringValue = LimitBarView.countdown(to: rest.resetsAt).replacingOccurrences(of: " ", with: "")
        }
        if let lines = flashLines, let title = titleLabel {
            title.stringValue = fit(lines, in: title)
            title.textColor = flashColor
            detailLabel?.stringValue = ""
        }
        fiveHourView?.update(usage.fiveHour)
        sevenDayView?.update(usage.sevenDay)
        fiveHourView?.stale = usage.isStale
        sevenDayView?.stale = usage.isStale
        let asked = (askedScene.map { $0.until > Date() } ?? false) && !permission && !voiceUI
        updateParade(idle: asked || (!permission && !voiceUI && rest == nil && flashLines == nil
                     && (activity.state == .ready || activity.state == .done)), asked: asked)
    }

    /// A scene plays over the status area after `paradeAfter` idle minutes.
    private func updateParade(idle: Bool, asked: Bool = false) {
        guard let parade = parade, let title = titleLabel else { return }
        let on = live && idle && (asked || (config.paradeAfter > 0
            && Date().timeIntervalSince(lastEvent) >= TimeInterval(config.paradeAfter * 60)))
        let scene: Scene? = on ? (asked ? askedScene?.scene ?? .parade : idleScene) : nil
        if scene != sceneShowing {
            if scene == .sleigh { sleigh?.restart() }
            if scene == .duel { duel?.restart() }
            // An idle scene just ended: next time, the next one.
            if sceneShowing != nil, scene == nil, !sceneWasAsked { idleIndex += 1 }
            sceneShowing = scene
            sceneWasAsked = asked
        }
        if on {
            let right = [modelBadge, fiveHourView, sevenDayView, sendButton].compactMap { $0 }
                .filter { !$0.isHidden }.map(\.frame.minX).min() ?? (title.superview?.bounds.maxX ?? 0)
            let stage = NSRect(x: title.frame.minX, y: 0, width: max(0, right - title.frame.minX - 6), height: 30)
            parade.frame = stage
            sleigh?.frame = stage
            duel?.frame = stage
        }
        parade.isHidden = scene != .parade
        sleigh?.isHidden = scene != .sleigh
        duel?.isHidden = scene != .duel
        snow?.isHidden = scene == .parade   // confetti replaces snow; the sleigh rides through it
        title.alphaValue = on ? 0 : 1
        detailLabel?.alphaValue = on ? 0 : 1
    }

    private func paradeLineup() -> [(Sprite, Hat)] {
        func sprite(_ c: MascotCharacter) -> Sprite {
            switch c {
            case .clawd: return ClawdSprite()
            case .sparky: return SparkySprite()
            case .custom(let id): return CustomSprite.load(id) ?? ClawdSprite()
            }
        }
        // Tempo the drummer leads when he's installed (he ships with the app).
        var lineup: [(Sprite, Hat)] = config.mascot == .custom("tempo") ? [] : CustomSprite.load("tempo").map { [($0, Hat.none)] } ?? []
        lineup.append((sprite(config.mascot), config.hat))
        if config.mascot != .clawd { lineup.append((ClawdSprite(), .none)) }
        lineup += [(ClawdSprite(), .propeller), (SparkySprite(), .none), (ClawdSprite(), .chef)]
        lineup += CustomSprite.ids().filter { $0 != "tempo" && config.mascot != .custom($0) }.compactMap { CustomSprite.load($0) }.map { ($0, Hat.none) }
        return Array(lineup.prefix(5))
    }

    // MARK: - Flash messages

    private func flash(_ lines: [String], color: NSColor, bar: LimitBarView? = nil) {
        flashLines = lines
        flashColor = color
        peekBar?.highlighted = false
        peekBar = bar
        bar?.highlighted = true
        flashTimer?.invalidate()
        flashTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { [weak self] _ in self?.endFlash() }
        update()
    }

    private func endFlash() {
        flashTimer?.invalidate()
        flashTimer = nil
        flashLines = nil
        peekBar?.highlighted = false
        peekBar = nil
        update()
    }

    /// The first line that fits the room the status text has (its own width
    /// plus the spare space after it).
    private func fit(_ lines: [String], in title: NSTextField) -> String {
        let room = title.frame.width + (spacer?.frame.width ?? 0)
        let font = title.font ?? .systemFont(ofSize: 14)
        return lines.first { ($0 as NSString).size(withAttributes: [.font: font]).width <= room } ?? lines.last ?? ""
    }

    /// Tap on a limit bar: say when it resets. Tap again to dismiss.
    private func peek(_ bar: LimitBarView) {
        if live { Sounds.play(.tap) } else { Sounds.preview(.tap) }
        if peekBar === bar { endFlash(); return }
        let five = bar === fiveHourView
        let name = five ? "5-hour limit" : "Weekly limit", short = five ? "5h" : "Week"
        guard let w = bar.usage else { flash(["\(name): no data yet", "No data yet"], color: Palette.secondary, bar: bar); return }
        guard let r = w.resetsAt else { flash(["\(name) \(w.percent)% · window not started", "\(short) not started"], color: Palette.primary, bar: bar); return }
        let inT = LimitBarView.countdown(to: r), at = LimitBarView.resetTime(r)
        if config.showUsageAge || usage.isStale, let age = usage.ageText {
            flash(["\(name) \(w.percent)% · resets \(at) · \(age)",
                   "\(short) resets in \(inT) · \(age)",
                   "\(short) resets in \(inT)",
                   "Resets in \(inT)"], color: Palette.primary, bar: bar)
            return
        }
        flash(["\(name) \(w.percent)% · resets in \(inT), \(at)",
               "\(short) resets in \(inT) · \(at)",
               five ? "\(short) resets in \(inT)" : "\(short) resets \(at)",
               "Resets in \(inT)"], color: Palette.primary, bar: bar)
    }

    /// Swipe: swap only the mascot, in place (no bar rebuild, no flicker).
    func switchMascot(to character: MascotCharacter, direction: Int) {
        config.mascot = character
        mascot?.switchTo(character, direction: direction)
        mascot?.hat = config.hat
        announce([config.name(for: character)])
    }

    /// A tap on the mascot answers for what's going on, without pretending
    /// Claude is doing something else. Returns false → a random trick.
    private func mascotTapped() -> Bool {
        lastEvent = Date()
        if voice.isListening { announce(["Listening… tap Talk to stop", "Listening…"]); return true }
        if case .permission = mode {
            mascot?.play(.jump)
            announce(["Waiting for you: answer on the right", "Waiting for you"])
            return true
        }
        if let rest = usage.exhausted {
            mascot?.play(.wink)   // half-wakes, then back to sleep
            let lines = BreakTime.lines(until: rest.resetsAt, weekly: rest.weekly)
            announce([lines.randomElement() ?? lines[0]])
            return true
        }
        switch activity.state {
        case .thinking, .tool:
            mascot?.play(.wink)
            let n = activity.edited.count
            announce(n > 0 ? ["On it · \(n) file\(n == 1 ? "" : "s") changed so far", "On it"] : ["On it · \(activity.detail ?? "")", "On it"])
            return true
        default:
            return false
        }
    }

    /// A short message in the status text (mascot name, session info, …).
    func announce(_ lines: [String]) { flash(lines, color: Palette.primary) }

    @objc private func statusTapped() {
        guard live else { return }
        lastEvent = Date()
        Sounds.play(.tap)
        onStatusTap?()
    }

    /// A key press would be dropped: say why and open the right pane.
    private func needAccess() {
        guard live else { return }
        flash(["Accessibility: remove Clawdbar (−), then add it again", "Re-add Clawdbar in Accessibility", "Needs Accessibility"], color: Palette.amber)
        KeySender.openAccessibilitySettings()
    }

    /// "…permission to use Bash" → "Allow Bash?"; MCP tools → their server name.
    static func shortPermission(_ m: String) -> String {
        guard let r = m.range(of: "permission to use ") else { return "Needs your permission" }
        var tool = String(m[r.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        if tool.hasPrefix("mcp__"), let server = tool.components(separatedBy: "__").dropFirst().first {
            tool = server.replacingOccurrences(of: "claude_ai_", with: "").replacingOccurrences(of: "_", with: " ")
        }
        return "Allow \(tool)?"
    }

    /// The Settings preview: builds the bar in a given mode without presenting it.
    func previewBar(permission: Bool) -> NSView {
        mode = permission ? .permission(message: "Claude needs your permission to use Bash") : .status
        let bar = makeBar()
        update()
        return bar
    }

    // MARK: - NSTouchBarDelegate

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == .claudeBar else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = makeBar()
        return item
    }

    /// Builds the whole bar from the user's widget list.
    func makeBar() -> NSView {
        let permission: Bool = { if case .permission = mode { return true }; return false }()
        var widgets = config.widgets
        // In permission mode the question must be visible even if status is off.
        if permission && !widgets.contains(.status) { widgets.append(.status) }

        mascot = nil; titleLabel = nil; detailLabel = nil
        fiveHourView = nil; sevenDayView = nil; micView = nil; modelBadge = nil; sendButton = nil; clearButton = nil
        flashTimer?.invalidate(); flashTimer = nil; flashLines = nil; peekBar = nil
        var views: [NSView] = []
        for widget in widgets {
            switch widget {
            case .esc:
                let b = button("esc", bezel: Palette.neutralBezel, action: #selector(pressEscape))
                b.widthAnchor.constraint(equalToConstant: 48).isActive = true
                views.append(b)
            case .mascot:
                let m = MascotView(character: config.mascot)
                m.hat = config.hat
                m.onLongPress = { [weak self] in self?.onOpenSettings?() }
                if live { m.onSwipe = { [weak self] d in self?.onMascotSwipe?(d) } }
                m.onTap = { [weak self] in self?.mascotTapped() ?? false }
                mascot = m
                views.append(m)
            case .voice where !permission && VoiceController.isEnabledInClaude:
                let v = MicButtonView(voice: voice)
                micView = v
                views.append(v)
            case .status:
                views += makeStatus()
            case .model:
                let b = ModelBadgeView()
                b.onTap = { [weak self] in self?.statusTapped() }
                modelBadge = b
                views.append(b)
            case .fiveHour where !permission, .sevenDay where !permission:
                let v = LimitBarView(weekly: widget == .sevenDay, style: config.limitLabel)
                if widget == .fiveHour { fiveHourView = v } else { sevenDayView = v }
                views.append(v)
            default:
                break
            }
        }
        if !permission && widgets.contains(.voice) {
            let send = button("Send", bezel: Palette.allowBezel, action: #selector(voiceSend))
            let clear = button("Clear", bezel: Palette.neutralBezel, action: #selector(voiceClear))
            send.isHidden = true; clear.isHidden = true
            sendButton = send; clearButton = clear
            views += [send, clear]
        }
        if permission {
            views += [button("Allow Once", bezel: Palette.allowBezel, action: #selector(allowOnce)),
                      button("Always Allow", bezel: Palette.neutralBezel, action: #selector(alwaysAllow)),
                      button("Reject", bezel: Palette.rejectBezel, action: #selector(reject))]
        }

        // With status text on the bar, a tapped limit explains itself there.
        if titleLabel != nil {
            for bar in [fiveHourView, sevenDayView] { bar?.onTap = { [weak self] in self?.peek($0) } }
        }

        // Everything except the title keeps its size.
        for v in views where v !== titleLabel {
            v.setContentCompressionResistancePriority(.required, for: .horizontal)
            v.setContentHuggingPriority(.required, for: .horizontal)
        }
        // Spare width goes after the status, keeping the rest right-aligned.
        let spacer = NSView()
        self.spacer = spacer
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        spacer.setContentCompressionResistancePriority(.init(1), for: .horizontal)
        let at = views.firstIndex(where: { $0 === detailLabel }).map { $0 + 1 } ?? views.count
        views.insert(spacer, at: at)

        let stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.distribution = .fill
        stack.spacing = Layout.spacing
        // NSButton bezels draw a little outside their layout frame; keep the
        // outermost buttons' rounded corners inside the bar.
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 2, bottom: 0, right: 4)
        if let title = titleLabel { stack.setCustomSpacing(6, after: title) }

        // Root: fixed size, optional snowfall behind the widgets.
        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        var layers: [NSView] = [stack]
        if config.season.isWinterNow { let s = SnowView(); snow = s; layers.insert(s, at: 0) }
        if live && titleLabel != nil {
            let p = ParadeView(lineup: paradeLineup())
            p.isHidden = true
            let end: () -> Void = { [weak self] in self?.lastEvent = Date(); self?.askedScene = nil; self?.update() }
            p.onTouch = end
            p.translatesAutoresizingMaskIntoConstraints = true
            parade = p
            func scene<V: SceneView>(_ v: V) -> V {
                v.isHidden = true
                v.onTouch = end
                v.translatesAutoresizingMaskIntoConstraints = true
                return v
            }
            duel = scene(DuelView(frame: .zero))
            if config.season.isWinterNow {
                sleigh = scene(SleighView(frame: .zero))
                idleScenes = [.sleigh, .parade, .duel]
            } else {
                idleScenes = [.parade, .duel]
            }
        }
        for layer in layers {
            layer.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(layer)
            NSLayoutConstraint.activate([
                layer.leadingAnchor.constraint(equalTo: root.leadingAnchor),
                layer.trailingAnchor.constraint(equalTo: root.trailingAnchor),
                layer.topAnchor.constraint(equalTo: root.topAnchor),
                layer.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            ])
        }
        if let p = parade { root.addSubview(p) }
        if let s = sleigh { root.addSubview(s) }
        if let d = duel { root.addSubview(d) }   // above the widgets; placed by updateParade
        root.widthAnchor.constraint(equalToConstant: Layout.width).isActive = true
        root.heightAnchor.constraint(equalToConstant: 30).isActive = true
        return root
    }

    private func makeStatus() -> [NSView] {
        let title = NSTextField(labelWithString: "")
        title.font = .systemFont(ofSize: 14, weight: .semibold)
        title.lineBreakMode = .byTruncatingTail
        title.cell?.truncatesLastVisibleLine = true
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        title.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        let detail = NSTextField(labelWithString: "")
        detail.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        detail.textColor = Palette.secondary
        detail.widthAnchor.constraint(equalToConstant: 44).isActive = true

        // Tap the status: which project, bring its window forward, next session.
        let tap = NSClickGestureRecognizer(target: self, action: #selector(statusTapped))
        tap.allowedTouchTypes = [.direct]
        title.addGestureRecognizer(tap)
        titleLabel = title
        detailLabel = detail
        return [title, detail]
    }

    private func button(_ title: String, bezel: NSColor, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.bezelColor = bezel
        b.attributedTitle = NSAttributedString(string: title, attributes: [
            .foregroundColor: Palette.primary, .font: NSFont.systemFont(ofSize: 14, weight: .medium),
        ])
        return b
    }

    // MARK: - Actions (keys pressed in the frontmost app)

    @objc private func pressEscape() { guard canPress() else { return }; KeySender.tap(KeySender.escape) }
    @objc private func allowOnce() {
        guard canPress() else { return }
        KeySender.type("1")
        PostHogSDK.shared.capture("permission_response", properties: ["response": "allow_once"])
        show(.status)
    }
    @objc private func alwaysAllow() {
        guard canPress() else { return }
        KeySender.type("2")
        PostHogSDK.shared.capture("permission_response", properties: ["response": "always_allow"])
        show(.status)
    }
    @objc private func reject() {
        guard canPress() else { return }
        KeySender.tap(KeySender.escape)
        PostHogSDK.shared.capture("permission_response", properties: ["response": "reject"])
        show(.status)
    }

    @objc private func voiceSend() {
        guard live else { return }
        PostHogSDK.shared.capture("voice_transcript_sent")
        voice.send()
    }
    @objc private func voiceClear() {
        guard live else { return }
        PostHogSDK.shared.capture("voice_transcript_cleared")
        voice.clear()
    }

    /// The app the active Claude session runs in (its bundle id, from the hook).
    var sessionHost: String?

    /// Keys only ever go to Claude's own window: the front app must be one of
    /// the editors/terminals in Settings and, when the session says where it
    /// runs, that very app. So an event from elsewhere can't make Allow type
    /// into another app.
    private func canPress() -> Bool {
        guard live else { return false }
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        guard config.apps.contains(front), sessionHost == nil || sessionHost == front else {
            flash(["Switch to Claude's window first", "Switch to Claude first", "Switch to Claude"], color: Palette.amber)
            return false
        }
        if KeySender.hasAccess { Sounds.play(.tap); return true }
        needAccess()
        return false
    }
}

private extension NSTouchBarItem.Identifier {
    static let claudeBar = Self("dev.clawdbar.bar")
}
