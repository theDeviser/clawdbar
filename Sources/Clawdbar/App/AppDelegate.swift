import AppKit

/// Wires hook events → state → Touch Bar. The bar takes over only while a
/// Claude session is alive AND one of `config.apps` is frontmost (or while
/// Settings is open, as a live preview).
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var config = Config.load()
    private let usage = PlanUsage()
    private let voice = VoiceController()
    private lazy var touchBar = TouchBarController(config: config, usage: usage, activity: activity, voice: voice)

    // One tracker per Claude session; the bar shows the most urgent one.
    private struct Session {
        let tracker: ActivityTracker
        var project: String?, host: String?, mode: String?, effort: String?
        var last = Date()
    }
    private var sessions: [String: Session] = [:]
    private var activeID: String?
    private var pinned: (id: String, until: Date)?
    private let idle = ActivityTracker()
    private var activity: ActivityTracker { activeID.flatMap { sessions[$0]?.tracker } ?? idle }
    private let settings = SettingsWindowController()

    private var server: HookServer?
    private var statusItem: NSStatusItem?
    private var permissionMessage: String?
    private var sawSubagentStop = false
    /// The last session to finish a turn, for the duel rematch.
    private var lastFinish: (id: String, at: Date)?
    private static let agentTools: Set<String> = ["Agent", "Task"]
    private var watchedAppFrontmost = false
    private var settingsOpen = false
    /// "Show on Touch Bar" in the menu; off hides the bar until switched back.
    private var paused = false
    /// Drives the simulated bar in Settings (kept alive while it's shown).
    private var previewController: TouchBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard Device.hasTouchBar else {
            let alert = NSAlert()
            alert.messageText = "Clawdbar needs a Touch Bar"
            alert.informativeText = "This Mac (\(Device.model)) has no Touch Bar. Clawdbar runs on MacBook Pro models from 2016–2022 that have one."
            alert.runModal()
            NSApp.terminate(nil)
            return
        }

        setUpMenu()
        KeySender.requestAccess()
        try? FileManager.default.createDirectory(at: Config.directory, withIntermediateDirectories: true)
        chmod(Config.directory.path, 0o700)
        for log in ["events.log", "voice.log"] {   // diagnostics logs: yours only
            chmod(Config.directory.appendingPathComponent(log).path, 0o600)
        }
        VoiceController.diagnostics = config.diagnostics
        Sounds.mode = config.sounds
        Sounds.sceneSounds = config.sceneSounds
        Sounds.sideProjectSounds = config.sideProjectSounds
        Sounds.musicVolume = Float(config.sideProjectMusicVolume)
        Sounds.isAway = { [weak self] in !(self?.watchedAppFrontmost ?? false) }

        let server = HookServer(socketPath: Config.socketPath) { [weak self] data in
            DispatchQueue.main.async { self?.handle(data) }
        }
        do { try server.start(); self.server = server } catch { NSLog("Clawdbar: hook socket — \(error)") }

        touchBar.onOpenSettings = { [weak self] in self?.openSettings() }
        touchBar.onStatusTap = { [weak self] in self?.statusTapped() }
        touchBar.onMascotSwipe = { [weak self] in self?.swipeMascot($0) }
        settings.onVisibilityChange = { [weak self] open in
            self?.settingsOpen = open
            if !open { self?.previewController?.stopScene() }   // the preview goes with the window
            self?.refresh()
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(frontmostChanged(_:)),
            name: NSWorkspace.didActivateApplicationNotification, object: nil)
        watchedAppFrontmost = NSWorkspace.shared.frontmostApplication.map(isWatched) ?? false
    }

    // MARK: - Hook events

    private func handle(_ data: Data) {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = obj["hook_event_name"] as? String else { return }

        // Start a scene now (only changes what the bar shows); "ending": n
        // plays that ending instead of rolling one.
        let ending = obj["ending"] as? Int
        if name == "ClawdbarParade" { touchBar.startParade(); return }
        if name == "ClawdbarSleigh" { touchBar.startScene(.sleigh, ending: ending); return }
        if name == "ClawdbarDuel" { touchBar.startScene(.duel, ending: ending); return }
        if name == "ClawdbarBoss" { touchBar.startScene(.boss, ending: ending); return }
        if name == "ClawdbarHeist" { touchBar.startScene(.heist, ending: ending); return }
        if name == "ClawdbarSideProject" { touchBar.startScene(.work, ending: nil); return }
        if name == "ClawdbarRematch" { touchBar.startScene(.duel, rematch: true); return }

        // Diagnostics only: open Settings (to check the bar while it's in front).
        if name == "ClawdbarDebugSettings" { if config.diagnostics { openSettings() }; return }
        // Diagnostics only: drive the Talk button as a finger would.
        if name == "ClawdbarDebugMic" {
            guard config.diagnostics else { return }
            if obj["action"] as? String == "down" { voice.touchDown() } else { voice.touchUp() }
            return
        }

        let id = obj["session_id"] as? String ?? "default"
        touchBar.lastEvent = Date()
        if name == "SessionEnd" {
            sessions.removeValue(forKey: id)
            permissionMessage = nil
            chooseActive()
            refresh()
            return
        }
        // Any event registers its session, so already-open sessions count.
        let activity = session(id)
        sessions[id]?.last = Date()
        if let p = obj["project"] as? String { sessions[id]?.project = p }
        if let h = obj["host"] as? String { sessions[id]?.host = h }
        if let m = obj["mode"] as? String { sessions[id]?.mode = m }
        if let e = obj["effort"] as? String { sessions[id]?.effort = e }
        var prefer: String?

        switch name {
        case "SessionStart":
            activity.ready()
        case "UserPromptSubmit":
            permissionMessage = nil
            voice.promptSubmitted()
            activity.startTurn()
        case "PreToolUse":
            if Self.agentTools.contains(obj["tool_name"] as? String ?? "") { activity.agentStarted() }
            activity.tool(name: obj["tool_name"] as? String ?? "", input: obj["tool_input"] as? [String: Any] ?? [:])
        case "PostToolUse":
            permissionMessage = nil
            // Installs without the SubagentStop hook count agents down here.
            if !sawSubagentStop, Self.agentTools.contains(obj["tool_name"] as? String ?? "") { activity.agentFinished() }
            activity.toolFinished()
        case "SubagentStop":
            sawSubagentStop = true
            if activity.agentFinished() { Sounds.play(.done) }
        case "Notification":
            let message = obj["message"] as? String ?? ""
            let type = obj["notification_type"] as? String
            // "Claude is waiting for your input" comes a minute after a turn
            // ends. That session is simply idle; it mustn't outrank busy ones.
            if type == "idle_prompt" || message.localizedCaseInsensitiveContains("waiting for your input") {
                break
            }
            if type == "permission_prompt" || (type == nil && message.localizedCaseInsensitiveContains("permission")) {
                if permissionMessage == nil { Sounds.play(.attention) }
                permissionMessage = message
                prefer = id
                activity.needsPermission()
            } else if type == nil || type == "elicitation_dialog" {
                activity.waiting()
            }
        case "Stop":
            permissionMessage = nil
            let finished = activity.isWorking
            if activity.isWorking && activity.agents == 0 { Sounds.play(.done) }
            activity.finishTurn()
            // Two sessions finishing within a minute of each other: a rematch,
            // one Clawd per session (only when the scenes are on).
            if finished {
                if let other = lastFinish, other.id != id, Date().timeIntervalSince(other.at) < 60, config.paradeAfter > 0 {
                    lastFinish = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                        guard let self = self, self.permissionMessage == nil,
                              !self.sessions.values.contains(where: { $0.tracker.isWorking }) else { return }
                        self.touchBar.startScene(.duel, rematch: true)
                    }
                } else {
                    lastFinish = (id, Date())
                }
            }
        default:
            break
        }
        chooseActive(prefer: prefer)
        refresh()
    }

    // MARK: - Sessions

    private func session(_ id: String) -> ActivityTracker {
        if let s = sessions[id] { return s.tracker }
        let t = ActivityTracker()
        t.onUpdate = { [weak self] in
            guard let self = self else { return }
            self.chooseActive()
            self.touchBar.update()
        }
        sessions[id] = Session(tracker: t)
        return t
    }

    /// Needs-you beats working beats done beats ready; ties go to the most
    /// recent. A tap on the status pins a session for 30 s.
    private func chooseActive(prefer: String? = nil) {
        // Forget sessions that went quiet (closed windows never send
        // SessionEnd): 20 minutes idle, 45 working, 2 hours on a permission.
        let now = Date()
        sessions = sessions.filter { _, s in
            let t = s.tracker
            let limit: TimeInterval = t.state == .permission ? 7200 : t.isWorking ? 2700 : 1200
            return now.timeIntervalSince(s.last) < limit
        }
        if let p = prefer, sessions[p] != nil {
            activeID = p; pinned = nil
        } else if let p = pinned, p.until > Date(), sessions[p.id] != nil {
            activeID = p.id
        } else {
            pinned = nil
            func rank(_ s: Session) -> Int {
                switch s.tracker.state {
                case .permission, .waiting: return 3
                case _ where s.tracker.isWorking: return 2
                case .done: return 1
                default: return 0
                }
            }
            activeID = sessions.max { (rank($0.value), $0.value.last) < (rank($1.value), $1.value.last) }?.key
        }
        if touchBar.activity !== activity { touchBar.activity = activity }
        let s = activeID.flatMap { sessions[$0] }
        if touchBar.sessionMode != s?.mode { touchBar.sessionMode = s?.mode }
        if touchBar.sessionEffort != s?.effort { touchBar.sessionEffort = s?.effort }
    }

    /// Tap on the status: say which project this is, bring its app forward
    /// if it's elsewhere, and with several sessions step to the next one.
    private func statusTapped() {
        let ids = sessions.keys.sorted { sessions[$0]!.last > sessions[$1]!.last }
        guard var target = activeID ?? ids.first else { return }
        if ids.count > 1, let i = ids.firstIndex(of: target) {
            target = ids[(i + 1) % ids.count]
            pinned = (target, Date().addingTimeInterval(30))
            chooseActive()
        }
        let s = sessions[target]
        // "clawdbar · Opus · plan mode · high effort"
        var bits = [s?.project ?? "Claude"]
        if let m = ClaudeSettings.defaultModel { bits.append(m) }
        if let mode = s?.mode, mode != "default" { bits.append(Self.modeName(mode)) }
        if let e = s?.effort { bits.append("\(e) effort") }
        if config.tokenCounts, let p = s?.project, let t = TokenStats.lastSession(project: p) {
            bits.append("\(TokenStats.short(t.total)) tokens last session")
        }
        let project = bits.joined(separator: " · ")
        let app = s?.host.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }
        if ids.count > 1, let i = ids.firstIndex(of: target) {
            touchBar.announce(["\(project) · \(i + 1) of \(ids.count)", "\(bits.prefix(2).joined(separator: " · ")) · \(i + 1)/\(ids.count)", "\(bits[0]) · \(i + 1)/\(ids.count)"])
        } else {
            touchBar.announce([project, bits.prefix(3).joined(separator: " · "), bits.prefix(2).joined(separator: " · "), bits[0]])
        }
        if let app = app, app.bundleIdentifier != NSWorkspace.shared.frontmostApplication?.bundleIdentifier {
            if #available(macOS 14, *) { app.activate() } else { app.activate(options: []) }
        }
    }

    private static func modeName(_ m: String) -> String {
        switch m {
        case "plan": return "plan mode"
        case "acceptEdits": return "auto-accept edits"
        case "bypassPermissions": return "skip permissions"
        default: return m
        }
    }

    /// Swipe on the mascot: next or previous character, swapped in place.
    private func swipeMascot(_ step: Int) {
        let all = MascotCharacter.all
        let i = all.firstIndex(of: config.mascot) ?? 0
        config.mascot = all[(i + step + all.count) % all.count]
        try? config.save()
        touchBar.switchMascot(to: config.mascot, direction: step)
        Sounds.play(.tap)
    }

    // MARK: - Visibility

    @objc private func frontmostChanged(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        watchedAppFrontmost = isWatched(app)
        refresh()
    }

    private func isWatched(_ app: NSRunningApplication) -> Bool {
        app.bundleIdentifier.map(config.apps.contains) ?? false
    }

    private func refresh() {
        // Re-check the front app each time: a notification missed during
        // launch must not leave the bar hidden.
        watchedAppFrontmost = NSWorkspace.shared.frontmostApplication.map(isWatched) ?? false
        guard settingsOpen || (!paused && !sessions.isEmpty && watchedAppFrontmost) else {
            touchBar.dismiss()
            AnimationClock.shared.stop()
            return
        }
        AnimationClock.shared.start()
        touchBar.sessionHost = activeID.flatMap { sessions[$0]?.host }
        touchBar.show(permissionMessage.map { .permission(message: $0) } ?? .status)
    }

    // MARK: - Menu bar & settings

    private func setUpMenu() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.menuBarIcon
        item.button?.setAccessibilityLabel("Clawdbar")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    /// Rebuilt on every open, so status and limits are always current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func info(_ title: String, _ symbol: String) {
            let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            i.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            i.isEnabled = false
            menu.addItem(i)
        }
        func action(_ title: String, _ selector: Selector, _ key: String = "") -> NSMenuItem {
            let i = NSMenuItem(title: title, action: selector, keyEquivalent: key)
            i.target = self
            menu.addItem(i)
            return i
        }

        info(sessions.isEmpty ? "No Claude session" : activity.title, sessions.isEmpty ? "moon.zzz" : "sparkle")
        if sessions.count > 1 { info("\(sessions.count) Claude sessions", "square.stack") }
        if let m = ClaudeSettings.defaultModel { info("Default model: \(m)", "cpu") }
        if config.tokenCounts {
            let today = TokenStats.today()
            if let p = activeID.flatMap({ sessions[$0]?.project }), let t = TokenStats.lastSession(project: p) {
                info("Last session in \(p): \(TokenStats.short(t.total)) tokens (in \(TokenStats.short(t.input)) · out \(TokenStats.short(t.output)) · cache \(TokenStats.short(t.cacheRead + t.cacheWrite)))", "number")
            }
            if today.tokens > 0 { info("Today: \(TokenStats.short(today.tokens)) tokens across \(today.projects) project\(today.projects == 1 ? "" : "s")", "chart.bar") }
        }
        if usage.isStale, let age = usage.ageText { info("Limits \(age): open Claude Code to refresh", "clock.badge.exclamationmark") }
        for (name, window, symbol) in [("5-hour limit", usage.fiveHour, "clock"), ("Weekly limit", usage.sevenDay, "calendar")] {
            guard let w = window else { continue }
            let reset = w.resetsAt.map { " · resets " + LimitBarView.resetTime($0) } ?? ""
            info("\(name): \(w.percent)%\(reset)", symbol)
        }

        if config.showUsageAge, let age = usage.ageText {
            info("Usage " + age + " by Claude Code", "arrow.clockwise")
        }

        if !KeySender.hasAccess {
            menu.addItem(.separator())
            let fix = action("Allow Accessibility Access…", #selector(openAccessibility))
            fix.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Warning")
            fix.toolTip = "Without it, Talk and the permission buttons can't press keys. If Clawdbar already looks switched on, that entry is from an older build: remove it with − and add it again (or reinstall)."
        }

        menu.addItem(.separator())
        action("Show on Touch Bar", #selector(togglePaused)).state = paused ? .off : .on
        let scenes = NSMenu()
        for (title, scene) in [("Side Project", TouchBarController.Scene.work), ("Parade", .parade), ("Duel", .duel), ("Limit Boss", .boss), ("The Heist", .heist)]
            + (config.season.isWinterNow ? [("Sleigh Ride", .sleigh)] : []) {
            let i = NSMenuItem(title: title, action: #selector(startScene(_:)), keyEquivalent: "")
            i.target = self
            i.representedObject = scene
            scenes.addItem(i)
        }
        let scenesItem = NSMenuItem(title: "Cutscenes", action: nil, keyEquivalent: "")
        scenesItem.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil)
        scenesItem.submenu = scenes
        menu.addItem(scenesItem)
        _ = action("Settings…", #selector(openSettings), ",")
        menu.addItem(.separator())
        _ = action("About Clawdbar", #selector(showAbout))
        menu.addItem(NSMenuItem(title: "Quit Clawdbar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func togglePaused() { paused.toggle(); refresh() }
    @objc private func startScene(_ sender: NSMenuItem) {
        if let scene = sender.representedObject as? TouchBarController.Scene { touchBar.startScene(scene) }
    }
    @objc private func openAccessibility() { KeySender.openAccessibilitySettings() }
    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    /// Clawd's silhouette as a template image (eyes cut out), so macOS tints
    /// it for light, dark and highlighted menu bars.
    static let menuBarIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let u: CGFloat = 1, ox: CGFloat = 0, oy: CGFloat = 4
            func px(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
                NSRect(x: ox + CGFloat(x) * u, y: oy + CGFloat(y) * u, width: CGFloat(w) * u, height: CGFloat(h) * u).fill()
            }
            NSColor.black.setFill()
            px(2, 2, 14, 8)                        // body
            px(0, 6, 2, 2); px(16, 6, 2, 2)        // arms
            for x in [3, 5, 12, 14] { px(x, 0, 1, 2) }   // legs
            NSGraphicsContext.current?.compositingOperation = .clear
            px(5, 6, 1, 2); px(12, 6, 1, 2)        // eyes
            return true
        }
        image.isTemplate = true
        return image
    }()

    @objc private func openSettings() {
        // One scene at a time: starting it on one stops the other, sounds and all.
        settings.onStartScene = { [weak self] scene, ending, onBar in
            guard let self = self else { return }
            if onBar { self.previewController?.stopScene(); self.touchBar.startScene(scene, ending: ending) }
            else { self.touchBar.stopScene(); self.previewController?.startScene(scene, ending: ending) }
        }
        settings.onStopScenes = { [weak self] in self?.previewController?.stopScene(); self?.touchBar.stopScene() }
        settings.show(config: config) { [weak self] newConfig in
            guard let self = self else { return }
            self.config = newConfig
            VoiceController.diagnostics = newConfig.diagnostics
            Sounds.mode = newConfig.sounds
            Sounds.sceneSounds = newConfig.sceneSounds
            Sounds.sideProjectSounds = newConfig.sideProjectSounds
            Sounds.musicVolume = Float(newConfig.sideProjectMusicVolume)
            self.touchBar.apply(newConfig)
        } makePreview: { [weak self] config, permission in
            guard let self = self else { return NSView() }
            let preview = TouchBarController(config: config, usage: self.usage, activity: self.activity,
                                             voice: self.voice, live: false)
            self.previewController?.stopScene()   // a rebuilt preview replaces this one
            self.previewController = preview
            let bar = preview.previewBar(permission: permission)
            return bar
        }
    }
}
