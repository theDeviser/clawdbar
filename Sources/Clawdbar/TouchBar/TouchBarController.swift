import AppKit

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
    private weak var ringsView: LimitRingsView?
    private weak var micView: MicButtonView?
    private weak var modelBadge: ModelBadgeView?
    private weak var sendButton: NSButton?
    private weak var clearButton: NSButton?
    /// The active session's permission mode and effort (from hooks).
    /// Last Claude event or touch; the idle parade starts after a while.
    var lastEvent = Date()
    /// Idle scenes over the status area (Settings → Scenes picks one, or
    /// they take turns: sleigh ride in winter, parade, duel, heist). The
    /// limit boss jumps the queue once per 5-hour window at 80% or more.
    /// While Claude works, Clawd's side project (`work`) keeps you company.
    enum Scene: CaseIterable { case parade, sleigh, duel, boss, heist, work }
    /// A scene asked for from the menu: runs until then, or until a touch.
    private var askedScene: (scene: Scene, until: Date, rematch: Bool, ending: Int?)?
    private var sceneEndTimer: Timer?
    private var idleIndex = 0
    private var sceneShowing: Scene?
    private var sceneWasAsked = false
    private var sceneViews: [Scene: SceneView] = [:]
    private var sideProject: SideProjectView? { sceneViews[.work] as? SideProjectView }
    /// A tap on the side project shows the status for a while.
    private var peekUntil: Date?
    /// Claude just finished: the side project's hand-back plays until then.
    private var handBackUntil: Date?

    /// Start a scene now and play it once through (a touch ends it sooner).
    /// `ending` picks one of the scene's endings instead of rolling one.
    func startScene(_ scene: Scene, ending: Int? = nil, rematch: Bool = false) {
        guard scene != .sleigh || config.season.isWinterNow else { return }
        Sounds.stopScene()
        askedScene = (scene, .distantFuture, rematch, ending)
        sceneShowing = nil   // restart even if this scene is already on
        update()
        // Its length is known once it has restarted (an ending can run longer).
        let seconds = sceneViews[scene].map { TimeInterval($0.playLength) / 15 } ?? 30
        askedScene?.until = Date().addingTimeInterval(seconds)
        sceneEndTimer?.invalidate()
        sceneEndTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            self?.askedScene = nil; self?.update()
        }
    }
    func startParade() { startScene(.parade) }

    /// Stop an asked-for scene now, sounds and all (Settings switching where
    /// it plays, or closing).
    func stopScene() {
        guard askedScene != nil else { return }
        sceneEndTimer?.invalidate()
        askedScene = nil
        Sounds.stopScene()
        update()
    }

    /// The scenes that take turns when idle.
    private var idleRotation: [Scene] {
        switch config.idleScene {
        case .turns: return (config.season.isWinterNow ? [.sleigh] : []) + [.parade, .duel, .heist]
        case .parade: return [.parade]
        case .duel: return [.duel]
        case .heist: return [.heist]
        case .boss: return [usage.fiveHour == nil ? .parade : .boss]
        case .sleigh: return [config.season.isWinterNow ? .sleigh : .parade]
        }
    }

    /// The limit boss shows up by itself once per 5-hour window, at 80% or more.
    private var bossWindow: Int { usage.fiveHour?.resetsAt.map { Int($0.timeIntervalSince1970 / 600) } ?? -1 }
    private var bossIsDue: Bool {
        guard let w = usage.fiveHour, w.percent >= 80, w.percent < 100 else { return false }
        return UserDefaults.standard.integer(forKey: "bossWindow") != bossWindow
    }

    /// The duel's running score (numbers only, kept on this Mac).
    private var duelScore: (blue: Int, red: Int) {
        (UserDefaults.standard.integer(forKey: "duelBlue"), UserDefaults.standard.integer(forKey: "duelRed"))
    }

    /// A scene's moment, shared with the rest of the bar: the mascot reacts
    /// and the 5-hour bar lights up.
    private func sceneBeat(_ beat: SceneBeat, in scene: Scene) {
        switch beat {
        case .impact: mascot?.play(.jump)
        case .gasp: mascot?.play(.peekaboo)
        case .cheer:
            mascot?.play(.spin)
            if live, scene == .duel, let w = (sceneViews[.duel] as? DuelView)?.winner {
                let key = w == 0 ? "duelBlue" : "duelRed"
                UserDefaults.standard.set(UserDefaults.standard.integer(forKey: key) + 1, forKey: key)
            }
        case .pulseLimit:
            if let rings = ringsView, !rings.highlighted {
                rings.highlighted = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self, weak rings] in
                    if self?.flashLines == nil { rings?.highlighted = false }
                }
            }
            guard let bar = fiveHourView, peekBar !== bar else { return }
            bar.highlighted = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self, weak bar] in
                if self?.peekBar !== bar { bar?.highlighted = false }
            }
        }
    }
    private weak var parade: ParadeView?
    /// macOS shows a close box (✕, 64 pt) left of a system-modal bar, except
    /// while the app that presented it is in front (Clawdbar's Settings). Fill
    /// that space then, so nothing on the bar moves when Settings opens.
    private var closeBoxInset: CGFloat { NSApp.isActive ? 64 : 0 }
    private var insetConstraints: (lead: NSLayoutConstraint, width: NSLayoutConstraint)?
    private func updateInset() {
        guard live, let c = insetConstraints else { return }
        c.lead.constant = closeBoxInset
        c.width.constant = Layout.width + closeBoxInset
    }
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
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.updateInset() }
        }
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
        for v in [fiveHourView, sevenDayView, ringsView] as [NSView?] { v?.isHidden = voiceUI }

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
        ringsView?.update(five: usage.fiveHour, week: usage.sevenDay)
        ringsView?.stale = usage.isStale
        let asked = (askedScene.map { $0.until > Date() } ?? false) && !permission && !voiceUI
        updateParade(idle: asked || (!permission && !voiceUI && rest == nil && flashLines == nil
                     && (activity.state == .ready || activity.state == .done)), asked: asked,
                     working: workScene(clear: !permission && !voiceUI && rest == nil && flashLines == nil))
    }

    /// The side project's layout: the status text at a fixed width (about
    /// two-fifths of its room, at most 150 pt; longer text is cut short), the
    /// town in the gap, the timer moved to the gap's right.
    private var townLayout = false
    private var townTitleWidth: NSLayoutConstraint?
    private func setTownLayout(_ on: Bool) {
        guard on != townLayout, let title = titleLabel, let detail = detailLabel, let spacer = spacer,
              let stack = spacer.superview as? NSStackView else { return }
        let right = [modelBadge, fiveHourView, sevenDayView, ringsView, sendButton].compactMap { $0 as NSView? }
            .filter { !$0.isHidden }.map(\.frame.minX).min() ?? stack.bounds.maxX
        townLayout = on
        stack.removeArrangedSubview(detail)
        let anchor = on ? spacer : title
        stack.insertArrangedSubview(detail, at: (stack.arrangedSubviews.firstIndex(of: anchor) ?? 0) + 1)
        townTitleWidth?.isActive = false
        if on {
            townTitleWidth = title.widthAnchor.constraint(equalToConstant: min(150, ((right - title.frame.minX) * 0.4).rounded()))
            townTitleWidth?.isActive = true
        }
        stack.layoutSubtreeIfNeeded()
    }

    /// Whether Clawd's side project plays: once a task has run
    /// `workSceneAfter` seconds, and for its hand-back when Claude finishes.
    /// Anything that needs you (a permission, a question) cuts straight back.
    private func workScene(clear: Bool) -> Bool {
        guard live, config.workSceneAfter > 0, let v = sideProject else { return false }
        if let busy = activity.busyFor {
            handBackUntil = nil
            switch activity.state {
            case .tool: v.job = activity.building ? .building : .reading
            default: v.job = .thinking
            }
            return clear && busy >= TimeInterval(config.workSceneAfter) && (peekUntil ?? .distantPast) < Date()
        }
        guard clear, activity.state == .done else { handBackUntil = nil; return false }
        if handBackUntil == nil, sceneShowing == .work, !sceneWasAsked {
            v.finish()
            let s = TimeInterval(SideProjectView.finaleLength) / 15
            handBackUntil = Date().addingTimeInterval(s)
            Timer.scheduledTimer(withTimeInterval: s + 0.05, repeats: false) { [weak self] _ in self?.update() }
        }
        return (handBackUntil ?? .distantPast) > Date()
    }

    /// A scene plays over the status area after `paradeAfter` idle minutes.
    private func updateParade(idle: Bool, asked: Bool = false, working: Bool = false) {
        guard let parade = parade, let title = titleLabel else { return }
        // The Settings preview (not live) plays only the scenes you ask for.
        let on = (idle && (asked || (live && config.paradeAfter > 0
            && Date().timeIntervalSince(lastEvent) >= TimeInterval(config.paradeAfter * 60)))) || working
        var scene: Scene? = nil
        if on {
            if asked { scene = askedScene?.scene ?? .parade }
            else if working { scene = .work }
            else if let showing = sceneShowing, showing != .work, !sceneWasAsked { scene = showing }   // keep the one that's on
            else if bossIsDue { scene = .boss; UserDefaults.standard.set(bossWindow, forKey: "bossWindow") }
            else { let r = idleRotation; scene = r[idleIndex % r.count] }
        }
        if let sc = scene, sc != .parade, sceneViews[sc] == nil { scene = .parade }
        if !on { setTownLayout(false) }
        if on {
            // Place the stage first: a scene lays itself out from its width on restart.
            // The side project plays between the status (cut to a fixed
            // width) and the task's timer, which both stay.
            setTownLayout(scene == .work && !asked)
            let right = ([modelBadge, fiveHourView, sevenDayView, ringsView, sendButton] + (townLayout ? [detailLabel] : []))
                .compactMap { $0 as NSView? }
                .filter { !$0.isHidden }.map(\.frame.minX).min() ?? (title.superview?.bounds.maxX ?? 0)
            let left = townLayout ? title.frame.maxX + 4 : title.frame.minX
            let stage = NSRect(x: left, y: 0, width: max(0, right - left - (townLayout ? 4 : 6)), height: 30)
            parade.frame = stage
            for v in sceneViews.values { v.frame = stage }
        }
        if scene != sceneShowing || asked != sceneWasAsked {
            if let sc = scene, let v = sceneViews[sc] {
                var ctx = SceneContext()
                ctx.fivePercent = usage.fiveHour?.percent
                ctx.fiveResetsAt = usage.fiveHour?.resetsAt
                (ctx.blueWins, ctx.redWins) = duelScore
                ctx.rematch = asked && askedScene?.rematch == true
                v.context = ctx
                v.forcedEnding = asked ? askedScene?.ending : nil
                (v as? SideProjectView)?.live = live && !asked   // asked for: the 30 s demo
                v.restart()
            }
            // An idle scene just ended: next time, the next one.
            if let was = sceneShowing, was != .work, scene == nil, !sceneWasAsked { idleIndex += 1 }
            sceneShowing = scene
            sceneWasAsked = asked
        }
        parade.isHidden = scene != .parade
        for (k, v) in sceneViews { v.isHidden = scene != k }
        snow?.isHidden = scene == .parade   // confetti replaces snow; the sleigh rides through it
        mascot?.watching = scene != nil && scene != .parade
        title.alphaValue = on && !townLayout ? 0 : 1
        detailLabel?.alphaValue = on && !townLayout ? 0 : 1
        // Only the real bar drives the shared music player (the Settings preview
        // would otherwise pause it on every update).
        if live { Sounds.music(scene == .work && config.sideProjectMusic) }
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
        ringsView?.highlighted = false
        update()
    }

    /// The first line that fits the room the status text has (its own width
    /// plus the spare space after it).
    private func fit(_ lines: [String], in title: NSTextField) -> String {
        let room = title.frame.width + (spacer?.frame.width ?? 0)
        let font = title.font ?? .systemFont(ofSize: 14)
        return lines.first { ($0 as NSString).size(withAttributes: [.font: font]).width <= room } ?? lines.last ?? ""
    }

    /// Tap on the rings: both windows, longest line that fits. Tap again to dismiss.
    private func peekRings() {
        if live { Sounds.play(.tap) } else { Sounds.preview(.tap) }
        guard let rings = ringsView, !rings.highlighted || flashLines == nil else { endFlash(); return }
        func part(_ short: String, _ w: PlanUsage.Window?, long: Bool) -> String? {
            guard let w = w else { return nil }
            guard let r = w.resetsAt else { return "\(short) \(w.percent)%" }
            return "\(short) \(w.percent)% · " + (long ? "resets \(LimitBarView.resetTime(r))" : "↻ \(LimitBarView.countdown(to: r))")
        }
        let five = rings.showsFive ? usage.fiveHour : nil, week = rings.showsWeek ? usage.sevenDay : nil
        let long = [part("5h", five, long: true), part("Week", week, long: true)].compactMap { $0 }.joined(separator: "  ·  ")
        let short = [part("5h", five, long: false), part("7d", week, long: false)].compactMap { $0 }.joined(separator: " · ")
        let tiny = [five.map { "5h \($0.percent)%" }, week.map { "7d \($0.percent)%" }].compactMap { $0 }.joined(separator: " · ")
        flash(long.isEmpty ? ["Limits: no data yet", "No data yet"] : [long, short, tiny], color: Palette.primary)
        rings.highlighted = true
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
        if voice.isListening { announce(["Listening… tap the mic to stop", "Listening…"]); return true }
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
        fiveHourView = nil; sevenDayView = nil; ringsView = nil; micView = nil; modelBadge = nil; sendButton = nil; clearButton = nil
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
            case .fiveHour where !permission && config.limitStyle != .bars, .sevenDay where !permission && config.limitStyle != .bars:
                guard ringsView == nil else { break }   // one dial for both, where the first one sits
                let v = LimitRingsView(five: widgets.contains(.fiveHour), week: widgets.contains(.sevenDay),
                                       legend: config.limitStyle == .ringsNumbers ? config.ringLegend : nil)
                ringsView = v
                views.append(v)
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
            ringsView?.onTap = { [weak self] in self?.peekRings() }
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
        // `content` is the fixed-width bar; `root` adds room on the left while
        // Clawdbar itself is in front (see `closeBoxInset`).
        let root = NSView(), content = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(content)
        var layers: [NSView] = [stack]
        if config.season.isWinterNow { let s = SnowView(); snow = s; layers.insert(s, at: 0) }
        if titleLabel != nil {
            let p = ParadeView(lineup: paradeLineup())
            p.isHidden = true
            let end: () -> Void = { [weak self] in
                guard let self = self else { return }
                if self.sceneShowing == .work, !self.sceneWasAsked {   // peek at the status, then back to the town
                    self.peekUntil = Date().addingTimeInterval(15)
                    self.handBackUntil = .distantPast
                }
                self.lastEvent = Date(); self.askedScene = nil; self.update()
            }
            p.onTouch = end
            p.translatesAutoresizingMaskIntoConstraints = true
            parade = p
            sceneViews = [:]
            let kinds: [(Scene, SceneView.Type)] = [(.duel, DuelView.self), (.boss, LimitBossView.self), (.heist, HeistView.self), (.work, SideProjectView.self)]
                + (config.season.isWinterNow ? [(.sleigh, SleighView.self)] : [])
            for (kind, type) in kinds {
                let v = type.init(frame: .zero)
                v.isHidden = true
                v.onTouch = end
                v.onBeat = { [weak self] in self?.sceneBeat($0, in: kind) }
                v.onSound = { [weak self] cue in
                    guard let self = self else { return }
                    if kind == .work { Sounds.work(cue); return }
                    Sounds.scene(cue, asked: self.sceneWasAsked || !self.live)   // the preview only plays scenes you asked for
                }
                v.translatesAutoresizingMaskIntoConstraints = true
                sceneViews[kind] = v
            }
        }
        for layer in layers {
            layer.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(layer)
            NSLayoutConstraint.activate([
                layer.leadingAnchor.constraint(equalTo: content.leadingAnchor),
                layer.trailingAnchor.constraint(equalTo: content.trailingAnchor),
                layer.topAnchor.constraint(equalTo: content.topAnchor),
                layer.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            ])
        }
        if let p = parade { content.addSubview(p) }
        for v in sceneViews.values { content.addSubview(v) }   // above the widgets; placed by updateParade
        let inset = live ? closeBoxInset : 0
        let lead = content.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: inset)
        let width = root.widthAnchor.constraint(equalToConstant: Layout.width + inset)
        NSLayoutConstraint.activate([
            lead, width,
            content.topAnchor.constraint(equalTo: root.topAnchor),
            content.widthAnchor.constraint(equalToConstant: Layout.width),
            content.heightAnchor.constraint(equalToConstant: 30),
            root.heightAnchor.constraint(equalToConstant: 30),
        ])
        insetConstraints = (lead, width)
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
    @objc private func allowOnce() { guard canPress() else { return }; KeySender.type("1"); show(.status) }
    @objc private func alwaysAllow() { guard canPress() else { return }; KeySender.type("2"); show(.status) }
    @objc private func reject() { guard canPress() else { return }; KeySender.tap(KeySender.escape); show(.status) }

    @objc private func voiceSend() { guard live else { return }; voice.send() }
    @objc private func voiceClear() { guard live else { return }; voice.clear() }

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
