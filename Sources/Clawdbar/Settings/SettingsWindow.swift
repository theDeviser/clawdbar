import AppKit
import SwiftUI

/// Widget list: switch on/off and drag to reorder. Changes save to
/// ~/.clawdbar/config.json and apply immediately — both to the real Touch Bar
/// (kept on screen while this window is open) and to a full-size simulated
/// bar at the top of the window.
final class SettingsModel: ObservableObject {
    struct Row: Identifiable, Equatable {
        let widget: Widget
        var enabled: Bool
        var id: String { widget.rawValue }
    }

    @Published var rows: [Row] { didSet { if rows != oldValue { commit() } } }
    @Published var diagnostics: Bool { didSet { if diagnostics != oldValue { commit() } } }
    @Published var mascot: MascotCharacter {
        didSet { if mascot != oldValue { commit(); nickname = config.mascotNames[mascot.id] ?? "" } }
    }
    @Published var season: Season { didSet { if season != oldValue { commit() } } }
    /// Which state the in-window preview shows (not saved).
    @Published var previewPermission = false
    /// Mood acted out on the mascot stage (not saved).
    @Published var stageMood: Mood = .idle {
        didSet { if stageMood != oldValue, let cue = Sounds.cue(for: stageMood) { Sounds.preview(cue) } }
    }
    @Published var studioOpen = false
    /// Bumped by Reload so previews redraw re-read sprites.
    @Published var revision = 0
    @Published var mascots: [MascotCharacter] = MascotCharacter.all
    let studio = MascotStudio()
    /// The section on show (not saved).
    @Published var pane: SettingsView.Pane = .touchBar
    /// Plays a scene in the preview, or on the real Touch Bar ("Try a cutscene").
    /// Play a scene: which one, which ending (nil rolls one), on the Touch Bar?
    var startScene: ((TouchBarController.Scene, Int?, Bool) -> Void)?
    /// Stop whatever Settings started, on the preview and the bar.
    var stopScenes: (() -> Void)?
    /// Where "Try a cutscene" plays (not saved).
    @Published var tryOnBar = false
    @Published var sceneSounds: Bool { didSet { if sceneSounds != oldValue { commit() } } }
    @Published var paradeAfter: Int { didSet { if paradeAfter != oldValue { commit() } } }
    @Published var workSceneAfter: Int { didSet { if workSceneAfter != oldValue { commit() } } }
    @Published var sideProjectMusic: Bool { didSet { if sideProjectMusic != oldValue { commit() } } }
    @Published var sideProjectMusicVolume: Double { didSet { if sideProjectMusicVolume != oldValue { commit() } } }
    @Published var sideProjectSounds: Bool { didSet { if sideProjectSounds != oldValue { commit(); if sideProjectSounds { Sounds.preview(.huss) } } } }
    @Published var idleScene: IdleScene { didSet { if idleScene != oldValue { commit() } } }
    /// Your name for the mascot on show; empty keeps its own name.
    @Published var nickname: String = "" {
        didSet {
            guard nickname != oldValue else { return }
            let n = String(nickname.prefix(20))
            config.mascotNames[mascot.id] = n.trimmingCharacters(in: .whitespaces).isEmpty ? nil : n
            try? config.save()
            onChange(config)
        }
    }
    @Published var tokenCounts: Bool { didSet { if tokenCounts != oldValue { commit() } } }
    @Published var showUsageAge: Bool { didSet { if showUsageAge != oldValue { commit() } } }
    @Published var limitLabel: LimitLabel { didSet { if limitLabel != oldValue { commit() } } }
    @Published var limitStyle: LimitStyle { didSet { if limitStyle != oldValue { commit() } } }
    @Published var ringLegend: RingLegend { didSet { if ringLegend != oldValue { commit() } } }
    @Published var sounds: SoundMode {
        // Save first (that updates Sounds.mode), then let people hear it.
        didSet { if sounds != oldValue { commit(); Sounds.preview(.done) } }
    }
    @Published var outfit: Outfit { didSet { if outfit != oldValue { commit() } } }
    @Published private(set) var config: Config
    private let onChange: (Config) -> Void
    let makePreview: (Config, Bool) -> NSView

    init(config: Config, onChange: @escaping (Config) -> Void, makePreview: @escaping (Config, Bool) -> NSView) {
        self.config = config
        self.onChange = onChange
        self.makePreview = makePreview
        rows = Self.rows(for: config.widgets)
        diagnostics = config.diagnostics
        mascot = config.mascot
        season = config.season
        outfit = config.outfit
        sounds = config.sounds
        limitLabel = config.limitLabel
        limitStyle = config.limitStyle
        ringLegend = config.ringLegend
        showUsageAge = config.showUsageAge
        paradeAfter = config.paradeAfter
        workSceneAfter = config.workSceneAfter
        sideProjectMusic = config.sideProjectMusic
        sideProjectSounds = config.sideProjectSounds
        sideProjectMusicVolume = config.sideProjectMusicVolume
        idleScene = config.idleScene
        sceneSounds = config.sceneSounds
        tokenCounts = config.tokenCounts
        nickname = config.mascotNames[config.mascot.id] ?? ""
    }

    private static func rows(for widgets: [Widget]) -> [Row] {
        widgets.map { Row(widget: $0, enabled: true) }
            + Widget.allCases.filter { !widgets.contains($0) }.map { Row(widget: $0, enabled: false) }
    }

    func move(from source: IndexSet, to destination: Int) {
        rows.move(fromOffsets: source, toOffset: destination)
    }

    func reload() {
        mascots = MascotCharacter.all
        if !mascots.contains(mascot) { mascot = .clawd }
        revision += 1
        onChange(config)
    }

    func newMascot() { studio.reset(); studioOpen = true }

    func openMascotsFolder() {
        try? FileManager.default.createDirectory(at: CustomSprite.directory, withIntermediateDirectories: true)
        NSWorkspace.shared.open(CustomSprite.directory)
    }

    func restoreDefaults() {
        rows = Self.rows(for: Config.defaultWidgets)
        diagnostics = false
        mascot = .clawd
        season = .auto
        outfit = .seasonal
        sounds = .away
        limitLabel = .countdown
        limitStyle = .ringsNumbers
        ringLegend = .percent
        showUsageAge = false
        paradeAfter = 10
        workSceneAfter = 30
        sideProjectMusic = true
        sideProjectSounds = true
        sideProjectMusicVolume = 0.2
        idleScene = .turns
        sceneSounds = true
        tokenCounts = false
    }

    private func commit() {
        config.widgets = rows.filter(\.enabled).map(\.widget)
        config.diagnostics = diagnostics
        config.mascot = mascot
        config.season = season
        config.outfit = outfit
        config.sounds = sounds
        config.limitLabel = limitLabel
        config.limitStyle = limitStyle
        config.ringLegend = ringLegend
        config.showUsageAge = showUsageAge
        config.paradeAfter = paradeAfter
        config.workSceneAfter = workSceneAfter
        config.sideProjectMusic = sideProjectMusic
        config.sideProjectSounds = sideProjectSounds
        config.sideProjectMusicVolume = sideProjectMusicVolume
        config.idleScene = idleScene
        config.sceneSounds = sceneSounds
        config.tokenCounts = tokenCounts
        try? config.save()
        onChange(config)
    }
}

/// Settings, laid out like System Settings: a sidebar of sections, the live
/// bar preview pinned on top, and each section scrolling on its own, so the
/// window fits any screen and can be resized.
struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    enum Pane: String, CaseIterable, Identifiable {
        case touchBar, mascot, scenes, sounds, advanced
        var id: String { rawValue }
        var title: String {
            switch self {
            case .touchBar: return "Touch Bar"
            case .mascot: return "Mascot"
            case .scenes: return "Cutscenes & Seasons"
            case .sounds: return "Sounds"
            case .advanced: return "Advanced"
            }
        }
        var symbol: String {
            switch self {
            case .touchBar: return "rectangle.split.3x1"
            case .mascot: return "face.smiling"
            case .scenes: return "sparkles"
            case .sounds: return "speaker.wave.2"
            case .advanced: return "slider.horizontal.3"
            }
        }
    }

    private var pane: Pane { model.pane }
    /// Wide enough for "Cutscenes & Seasons" on one line.
    static let sidebarWidth: CGFloat = 212

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: Self.sidebarWidth)
            Divider()
            VStack(spacing: 0) {
                previewHeader
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(pane.title).font(.title2.bold())
                        switch pane {
                        case .touchBar: touchBarPane
                        case .mascot: mascotPane
                        case .scenes: scenesPane
                        case .sounds: soundsPane
                        case .advanced: advancedPane
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(minWidth: 196 + 1 + Layout.width + 56, minHeight: 460)
        .sheet(isPresented: $model.studioOpen) {
            MascotStudioView(studio: model.studio) { model.studioOpen = false; model.reload() }
        }
    }

    // MARK: Frame

    private var sidebar: some View {
        VStack(spacing: 0) {
            // Plain buttons rather than a selectable List: one click always
            // switches section, even before the window has become active.
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Pane.allCases) { p in
                        let on = p == pane
                        Button { model.pane = p } label: {
                            HStack(spacing: 8) {
                                Image(systemName: p.symbol).frame(width: 20)
                                Text(p.title).lineLimit(1)
                            }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .foregroundColor(on ? .white : .primary)
                                .background(RoundedRectangle(cornerRadius: 6).fill(on ? Color.accentColor : Color.clear))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(10)
            }
            VStack(alignment: .leading, spacing: 8) {
                Button("Restore Defaults", action: model.restoreDefaults)
                Text(Device.summary).font(.caption).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The bar drawn by the real widget code, always in view.
    private var previewHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Preview").font(.headline)
                Spacer()
                Picker("Preview", selection: $model.previewPermission) {
                    Text("Status").tag(false)
                    Text("Permission prompt").tag(true)
                }
                .pickerStyle(.segmented).labelsHidden().fixedSize()
            }
            TouchBarPreview(config: model.config, permission: model.previewPermission, revision: model.revision, make: model.makePreview)
                .frame(width: Layout.width + 16, height: 42)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Preview of your Touch Bar")
            Text("Your real Touch Bar updates too. Click a limit or the mascot here to try it; preview buttons never press keys.")
                .font(.caption).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 22).padding(.vertical, 14)
    }

    // MARK: Sections

    private var touchBarPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            card("Widgets", footer: "Drag rows to reorder. The bar is one fixed width; only the status text shrinks to fit.") {
                List {
                    ForEach($model.rows) { $row in
                        HStack(spacing: 10) {
                            Image(systemName: row.widget.symbol).frame(width: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.widget.title)
                                Text(row.widget.detail).font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Toggle(row.widget.title, isOn: $row.enabled).labelsHidden().toggleStyle(.switch)
                        }
                        .padding(.vertical, 3)
                        .opacity(row.enabled ? 1 : 0.55)
                    }
                    .onMove(perform: model.move)
                }
                .frame(height: CGFloat(model.rows.count) * 46)
                .padding(.horizontal, -8)
            }
            card {
                setting("Limits style", "Bars, or one dial: the outer ring is the 5-hour limit, the inner ring the week. Rings leave more room for the status and cutscenes. Tap the dial for both resets.") {
                    picker("Limits style", $model.limitStyle, LimitStyle.allCases, \.title)
                }
                Divider()
                setting("Ring legend", "Beside the dial, top row for the 5-hour limit, bottom row for the week. Time left shows the nearest hour, and the reset day until that day comes.") {
                    picker("Ring legend", $model.ringLegend, RingLegend.allCases, \.title)
                }
                .disabled(model.limitStyle != .ringsNumbers)
                Divider()
                setting("Limit labels", "What the 5-hour and weekly bars show beside them. Tap a bar for the exact time.") {
                    picker("Limit labels", $model.limitLabel, LimitLabel.allCases, \.title)
                }
                .disabled(model.limitStyle != .bars)
            }
        }
    }

    private var mascotPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 16) {
                VStack(spacing: 10) {
                    MascotStage(config: model.config, mood: model.stageMood, revision: model.revision)
                        .frame(width: 22 * 2.5 * 3, height: 30 * 3)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black))
                        .contentShape(Rectangle())
                        .help("Click for a trick")
                    Picker("Mood", selection: $model.stageMood) {
                        ForEach(Mood.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().fixedSize()
                    .help("Act out a mood on the stage")
                }
                .frame(width: 250)
                card {
                    setting("Mascot") {
                        Picker("Mascot", selection: $model.mascot) {
                            ForEach(model.mascots) { Text($0.title).tag($0) }
                        }
                        .labelsHidden().fixedSize()
                    }
                    Divider()
                    setting("Name", "Leave empty to keep “\(model.mascot.title)”.") {
                        TextField(model.mascot.title, text: $model.nickname).frame(width: 150)
                    }
                    Divider()
                    setting("Outfit", model.mascot == .clawd ? nil : "Outfits are for Clawd.") {
                        picker("Outfit", $model.outfit, Outfit.allCases, \.title).disabled(model.mascot != .clawd)
                    }
                }
            }
            card("Your own mascot", footer: "New Mascot turns a picture into pixel art on this Mac. Reload picks up mascots Claude has just drawn.") {
                HStack {
                    Button("New Mascot…", action: model.newMascot)
                    Button("Reload", action: model.reload)
                    Spacer()
                    Button(action: model.openMascotsFolder) { Label("Show Folder", systemImage: "folder") }
                }
                .padding(.vertical, 10)
            }
        }
    }

    private var scenesPane: some View {
        VStack(alignment: .leading, spacing: 20) {
            card {
                setting("While Claude works", "Clawd keeps you company: he builds a little town beside your task, a block for every step Claude takes, and hands back with “Your turn!” when it's done. A question or a permission request cuts straight to the bar. Tap to peek at the status.") {
                    Picker("While Claude works", selection: $model.workSceneAfter) {
                        Text("Off").tag(0)
                        Text("After 15 seconds").tag(15)
                        Text("After 30 seconds").tag(30)
                        Text("After 1 minute").tag(60)
                        if ![0, 15, 30, 60].contains(model.workSceneAfter) {   // set by hand in config.json
                            Text("After \(model.workSceneAfter) seconds").tag(model.workSceneAfter)
                        }
                    }
                    .labelsHidden().fixedSize()
                }
                Divider()
                setting("Play cutscenes when idle", "When nothing has happened for a while, a short cutscene plays where the status sits. Any touch or Claude event cuts straight back to the status.") {
                    Picker("Play cutscenes when idle", selection: $model.paradeAfter) {
                        Text("Off").tag(0)
                        Text("After 5 minutes").tag(5)
                        Text("After 10 minutes").tag(10)
                        Text("After 30 minutes").tag(30)
                        if ![0, 5, 10, 30].contains(model.paradeAfter) {   // set by hand in config.json
                            Text("After \(model.paradeAfter) minute\(model.paradeAfter == 1 ? "" : "s")").tag(model.paradeAfter)
                        }
                    }
                    .labelsHidden().fixedSize()
                }
                Divider()
                setting("Idle cutscene", "Take turns plays the parade, the duel and the heist in order (and the sleigh ride in winter). The limit boss turns up by itself once per 5-hour window when you pass 80%.") {
                    picker("Idle cutscene", $model.idleScene, IdleScene.allCases.filter { $0 != .sleigh || model.config.season.isWinterNow || model.idleScene == .sleigh }, \.title)
                }
                .disabled(model.paradeAfter == 0)
                Divider()
                setting("Winter theme", "Snow on the bar, a Santa hat for Clawd and the sleigh ride. Automatic runs 1 Dec – 6 Jan.") {
                    picker("Winter theme", $model.season, Season.allCases, \.title)
                }
            }
            card("Try a cutscene", footer: "Plays once through. Pick an ending from a cutscene's menu, or tap the bar to skip.") {
                HStack(spacing: 10) {
                    Text("Play in").foregroundColor(.secondary)
                    Picker("Play in", selection: $model.tryOnBar) {
                        Text("Preview").tag(false)
                        Text("Touch Bar").tag(true)
                    }
                    .pickerStyle(.segmented).labelsHidden().fixedSize()
                    // Switching where it plays stops the one already playing.
                    .onChange(of: model.tryOnBar) { _ in model.stopScenes?() }
                    Spacer()
                    Button("Stop") { model.stopScenes?() }
                }
                .padding(.top, 10)
                HStack(spacing: 10) {
                    Text("While Claude works").foregroundColor(.secondary)
                    Button("Side Project") { model.startScene?(.work, nil, model.tryOnBar) }
                        .help("A 30-second sample task; on the bar it runs as long as Claude works")
                    Spacer()
                }
                .padding(.top, 10)
                HStack(spacing: 10) {
                    Button("Parade") { model.startScene?(.parade, nil, model.tryOnBar) }
                    sceneMenu("Duel", .duel, DuelView.self)
                    sceneMenu("Limit Boss", .boss, LimitBossView.self)
                    sceneMenu("The Heist", .heist, HeistView.self)
                    Button("Sleigh Ride") { model.startScene?(.sleigh, nil, model.tryOnBar) }
                        .disabled(!model.config.season.isWinterNow)
                        .help(model.config.season.isWinterNow ? "" : "Turn the winter theme on to ride")
                    Spacer()
                }
                .padding(.vertical, 10)
            }
        }
    }

    /// A scene button: click plays a random ending; its menu plays any one.
    private func sceneMenu(_ title: String, _ scene: TouchBarController.Scene, _ type: SceneView.Type) -> some View {
        Menu {
            ForEach(Array(type.endings.enumerated()), id: \.offset) { i, name in
                Button(name) { model.startScene?(scene, i, model.tryOnBar) }
            }
        } label: { Text(title) } primaryAction: { model.startScene?(scene, nil, model.tryOnBar) }
        .menuStyle(.borderedButton).fixedSize()
        .help("Click for a random ending, or open the menu for one: " + type.endings.joined(separator: ", "))
    }

    private var soundsPane: some View {
        card(footer: "Small original chirps for “needs you”, “done” and “limit reached”. “When I'm away” plays them only while your editor or terminal isn't in front.") {
            setting("Play sounds") {
                HStack(spacing: 6) {
                    Picker("Sounds", selection: $model.sounds) {
                        ForEach(SoundMode.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().fixedSize()
                    Button(action: { Sounds.preview(.attention); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { Sounds.preview(.done) } }) {
                        Image(systemName: "play.fill")
                    }
                    .help("Hear the “needs you” and “done” sounds")
                    .disabled(model.sounds == .off)
                }
            }
            Divider()
            setting("Cutscene sounds", "Clashes, hits and the K.O. during cutscenes, played softly. With Sounds on “When I'm away”, only for cutscenes you start yourself.") {
                Toggle("Cutscene sounds", isOn: $model.sceneSounds).labelsHidden().toggleStyle(.switch)
                    .disabled(model.sounds == .off)
            }
            Divider()
            setting("Side project sounds", "The “huss huss huss” when the town throws a party, and the cheer when Claude finishes. Turn it off any time, even mid-build.") {
                Toggle("Side project sounds", isOn: $model.sideProjectSounds).labelsHidden().toggleStyle(.switch)
                    .disabled(model.sounds == .off)
            }
            Divider()
            setting("Side project music", Sounds.musicURL == nil
                    ? "Background music while Clawd builds his town. The track isn't in this build."
                    : "“Numbers” by Temporex plays softly while Clawd builds his town, and pauses when the bar needs you. The song is Temporex's original work.") {
                Toggle("Side project music", isOn: $model.sideProjectMusic).labelsHidden().toggleStyle(.switch)
                    .disabled(model.sounds == .off || Sounds.musicURL == nil)
            }
            setting("Music volume", "Soft by default, so it stays under your work. Changes apply while it plays.") {
                HStack(spacing: 6) {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary).font(.caption)
                    Slider(value: $model.sideProjectMusicVolume, in: 0.02...0.6).frame(width: 140)
                        .accessibilityLabel("Side project music volume")
                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary).font(.caption)
                }
                .disabled(model.sounds == .off || Sounds.musicURL == nil || !model.sideProjectMusic)
            }
        }
    }

    private var advancedPane: some View {
        card {
            setting("Show how old usage is", "Adds “updated 12m ago” to limit details and the menu. Claude Code refreshes usage on its own schedule; Clawdbar never fetches it.") {
                Toggle("Show how old usage is", isOn: $model.showUsageAge).labelsHidden().toggleStyle(.switch)
            }
            Divider()
            setting("Show token counts", "The last session in this project and today's total, in the menu and when you tap the status. Numbers Claude Code saves when a session ends, never your conversations.") {
                Toggle("Show token counts", isOn: $model.tokenCounts).labelsHidden().toggleStyle(.switch)
            }
            Divider()
            setting("Diagnostics", "Logs event names and Talk steps to ~/.clawdbar (never prompts or file contents) and accepts test events. Leave off unless you're reporting a problem.") {
                Toggle("Diagnostics", isOn: $model.diagnostics).labelsHidden().toggleStyle(.switch)
            }
        }
    }

    // MARK: Building blocks

    /// A rounded group of rows, with an optional heading and footnote.
    private func card<C: View>(_ title: String? = nil, footer: String? = nil, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title = title { Text(title).font(.headline) }
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.horizontal, 14).padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.09)))
            if let footer = footer {
                Text(footer).font(.caption).foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }

    /// One setting: name and explanation on the left, its control on the right.
    private func setting<C: View>(_ label: String, _ detail: String? = nil, @ViewBuilder _ control: () -> C) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(label)
                if let detail = detail {
                    Text(detail).font(.caption).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            control()
        }
        .padding(.vertical, 10)
    }

    private func picker<T: Hashable & Identifiable, Items: RandomAccessCollection>(
        _ title: String, _ selection: Binding<T>, _ items: Items, _ name: @escaping (T) -> String
    ) -> some View where Items.Element == T {
        Picker(title, selection: selection) {
            ForEach(items) { Text(name($0)).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
    }
}

/// The bar drawn by the real widget code, full size, in a Touch Bar frame.
/// Rebuilt whenever the config changes; its buttons never press keys.
struct TouchBarPreview: NSViewRepresentable {
    let config: Config
    let permission: Bool
    let revision: Int
    let make: (Config, Bool) -> NSView

    final class Coordinator { var shown: (Config, Bool, Int)? }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let frame = NSView()
        frame.wantsLayer = true
        frame.layer?.backgroundColor = NSColor.black.cgColor
        frame.layer?.cornerRadius = 8
        frame.layer?.borderWidth = 1
        frame.layer?.borderColor = NSColor(white: 0.3, alpha: 1).cgColor
        return frame
    }

    func updateNSView(_ frame: NSView, context: Context) {
        if let (c, p, r) = context.coordinator.shown, c == config, p == permission, r == revision { return }
        context.coordinator.shown = (config, permission, revision)
        frame.subviews.forEach { $0.removeFromSuperview() }
        let bar = make(config, permission)
        bar.translatesAutoresizingMaskIntoConstraints = false
        frame.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.centerXAnchor.constraint(equalTo: frame.centerXAnchor),
            bar.centerYAnchor.constraint(equalTo: frame.centerYAnchor),
        ])
    }
}

/// Settings never puts its own controls on the Touch Bar, so Clawdbar's bar
/// stays as it is while you edit.
private final class NoTouchBarWindow: NSWindow {
    override func makeTouchBar() -> NSTouchBar? { nil }
}

final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    var onVisibilityChange: ((Bool) -> Void)?
    var onStartScene: ((TouchBarController.Scene, Int?, Bool) -> Void)?
    var onStopScenes: (() -> Void)?

    func show(config: Config, onChange: @escaping (Config) -> Void, makePreview: @escaping (Config, Bool) -> NSView) {
        if window == nil {
            let model = SettingsModel(config: config, onChange: onChange, makePreview: makePreview)
            model.startScene = { [weak self] in self?.onStartScene?($0, $1, $2) }
            model.stopScenes = { [weak self] in self?.onStopScenes?() }
            // Resizable, and sized to fit the screen it opens on.
            let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
            let size = NSSize(width: min(980, visible.width - 40), height: min(700, visible.height - 40))
            let w = NoTouchBarWindow(contentRect: NSRect(origin: .zero, size: size),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable],
                             backing: .buffered, defer: false)
            w.title = "Clawdbar Settings"
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.contentView = NSHostingView(rootView: SettingsView(model: model))
            w.contentMinSize = NSSize(width: SettingsView.sidebarWidth + 1 + Layout.width + 56, height: 460)
            w.setContentSize(size)
            if !w.setFrameUsingName("ClawdbarSettings") { w.center() }   // last size and place, else centred
            w.setFrameAutosaveName("ClawdbarSettings")
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        onVisibilityChange?(true)
    }

    func windowWillClose(_ notification: Notification) {
        onVisibilityChange?(false)
        window = nil
    }
}

/// The mascot at 3× (the view's bounds stay at Touch Bar size, so it draws
/// exactly as on the bar, just bigger). Click it for a trick.
struct MascotStage: NSViewRepresentable {
    let config: Config
    let mood: Mood
    let revision: Int

    final class Coordinator { var shown: (MascotCharacter, Int)? }
    func makeCoordinator() -> Coordinator { Coordinator() }
    /// Keeps the 3× mascot centred whenever its size is known or changes
    /// (on first show the host is still 0 × 0, so centring once isn't enough).
    final class Host: NSView {
        override func layout() {
            super.layout()
            for m in subviews {
                m.setFrameOrigin(NSPoint(x: ((bounds.width - m.frame.width) / 2).rounded(),
                                         y: ((bounds.height - m.frame.height) / 2).rounded()))
            }
        }
    }

    func makeNSView(context: Context) -> Host { Host() }

    func updateNSView(_ host: Host, context: Context) {
        if context.coordinator.shown.map({ $0 != (config.mascot, revision) }) ?? true {
            context.coordinator.shown = (config.mascot, revision)
            host.subviews.forEach { $0.removeFromSuperview() }
            let m = MascotView(character: config.mascot)
            let size = MascotView.slot
            m.frame = NSRect(x: 0, y: 0, width: size.width * 3, height: size.height * 3)
            m.bounds = NSRect(origin: .zero, size: size)
            host.addSubview(m)
            host.needsLayout = true
        }
        guard let m = host.subviews.first as? MascotView else { return }
        m.mood = mood
        m.hat = config.hat
    }
}
