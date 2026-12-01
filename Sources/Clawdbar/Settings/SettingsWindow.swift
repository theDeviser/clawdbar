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
    /// General or Advanced (not saved).
    @Published var tab = 0
    @Published var paradeAfter: Int { didSet { if paradeAfter != oldValue { commit() } } }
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
        showUsageAge = config.showUsageAge
        paradeAfter = config.paradeAfter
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
        showUsageAge = false
        paradeAfter = 10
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
        config.showUsageAge = showUsageAge
        config.paradeAfter = paradeAfter
        config.tokenCounts = tokenCounts
        try? config.save()
        onChange(config)
    }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    private let labelWidth: CGFloat = 92, controlWidth: CGFloat = 214

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Touch Bar").font(.title2.bold())
                Spacer()
                Picker("Preview", selection: $model.previewPermission) {
                    Text("Status").tag(false)
                    Text("Permission prompt").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 260)
            }
            TouchBarPreview(config: model.config, permission: model.previewPermission, revision: model.revision, make: model.makePreview)
                .frame(width: Layout.width + 16, height: 42)
                .accessibilityLabel("Preview of your Touch Bar")
            Text("The preview and your real Touch Bar update as you change settings. Click a limit or the mascot in the preview to try it; preview buttons never press keys.")
                .font(.callout)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Picker("Section", selection: $model.tab) {
                Text("General").tag(0)
                Text("Advanced").tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 240)
            .frame(maxWidth: .infinity)

            if model.tab == 0 {
                GroupBox(label: Text("Widgets").font(.headline)) {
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
                    .frame(height: 280)
                    Text("Drag rows to reorder.").font(.caption).foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        row("Winter theme") { menu("Winter theme", $model.season, Season.allCases, \.title) }
                        row("Limit labels") { menu("Limit labels", $model.limitLabel, LimitLabel.allCases, \.title) }
                        row("Sounds") {
                            HStack(spacing: 6) {
                                Picker("Sounds", selection: $model.sounds) {
                                    ForEach(SoundMode.allCases) { Text($0.title).tag($0) }
                                }
                                .labelsHidden().fixedSize()
                                .help("“When I'm away” plays “needs you”, “done” and “limit reached” only while your editor or terminal isn't in front.")
                                Button(action: { Sounds.preview(.attention); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { Sounds.preview(.done) } }) {
                                    Image(systemName: "play.fill")
                                }
                                .help("Hear the “needs you” and “done” sounds")
                                .disabled(model.sounds == .off)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    mascotPanel
                }
            } else {
                advanced
            }

            Divider()
            HStack {
                Button("Restore Defaults", action: model.restoreDefaults)
                Spacer()
                Text(Device.summary).font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(20)
        .frame(width: Layout.width + 56)
        .sheet(isPresented: $model.studioOpen) {
            MascotStudioView(studio: model.studio) { model.studioOpen = false; model.reload() }
        }
    }

    /// The empty right-hand corner becomes the mascot's stage: the current
    /// character at 3×, acting out any mood, with its outfit and the way in
    /// to making your own.
    private var mascotPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Mascot").font(.headline)
            VStack(spacing: 10) {
                MascotStage(config: model.config, mood: model.stageMood, revision: model.revision)
                    .frame(width: 22 * 2.5 * 3, height: 30 * 3)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.black))
                    .help("Click for a trick")
                panelRow("Mood") {
                    Picker("Mood", selection: $model.stageMood) {
                        ForEach(Mood.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
                panelRow("Mascot") {
                    Picker("Character", selection: $model.mascot) {
                        ForEach(model.mascots) { Text($0.title).tag($0) }
                    }
                }
                panelRow("Name") {
                    TextField(model.mascot.title, text: $model.nickname)
                        .frame(width: 150)
                        .help("Give your mascot a name, or leave it empty to keep “\(model.mascot.title)”.")
                }
                panelRow("Outfit") {
                    Picker("Outfit", selection: $model.outfit) {
                        ForEach(Outfit.allCases) { Text($0.title).tag($0) }
                    }
                    .disabled(model.mascot != .clawd)
                }
                HStack {
                    Button("New Mascot…", action: model.newMascot)
                    Spacer()
                    Button("Reload", action: model.reload).help("Pick up mascots Claude has just drawn")
                    Button(action: model.openMascotsFolder) { Image(systemName: "folder") }
                        .help("Show the mascots folder")
                }
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.1)))
        }
        .frame(width: 302)
    }

    /// Classic macOS form row: right-aligned label, control in a fixed column.
    private func row<C: View>(_ label: String, @ViewBuilder _ control: () -> C) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label.isEmpty ? "" : label + ":").frame(width: labelWidth, alignment: .trailing)
            control().frame(width: controlWidth, alignment: .leading)
            Spacer(minLength: 0)
        }
    }

    /// Settings you rarely need, kept off the main page.
    private var advanced: some View {
        VStack(alignment: .leading, spacing: 14) {
            row("Usage") {
                Toggle("Show how old usage is", isOn: $model.showUsageAge)
            }
            note("Adds “updated 12m ago” to limit details and the menu. Claude Code refreshes usage on its own schedule; Clawdbar never fetches it.")
            row("Tokens") { Toggle("Show token counts", isOn: $model.tokenCounts) }
            note("Tokens from the last session in the current project, and today's total, in the menu and when you tap the status. Read from the totals Claude Code saves when a session ends (terminal sessions; editor sessions may not save them): numbers only, never your conversations.")
            row("Idle parade") {
                Picker("Idle parade", selection: $model.paradeAfter) {
                    Text("Off").tag(0)
                    Text("After 5 minutes").tag(5)
                    Text("After 10 minutes").tag(10)
                    Text("After 30 minutes").tag(30)
                }
                .labelsHidden().fixedSize()
            }
            note("When nothing has happened for a while, a few mascots wander across the status area. Any touch or Claude event ends it.")
            row("Diagnostics") { Toggle("Log for troubleshooting", isOn: $model.diagnostics) }
            note("Writes event names and Talk steps to ~/.clawdbar (never prompts or file contents), and accepts test events. Leave off unless you're reporting a problem.")
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func note(_ text: String) -> some View {
        HStack(spacing: 8) {
            Spacer().frame(width: labelWidth)
            Text(text).font(.caption).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, -8)
    }

    /// Mascot panel row: short right-aligned label, menu on a shared edge.
    private func panelRow<C: View>(_ label: String, @ViewBuilder _ control: () -> C) -> some View {
        HStack(spacing: 8) {
            Text(label + ":").frame(width: 58, alignment: .trailing)
            control().labelsHidden().fixedSize()
            Spacer(minLength: 0)
        }
    }

    /// A pop-up menu on the control column's left edge, so all menus line up.
    private func menu<T: Hashable & Identifiable, Items: RandomAccessCollection>(
        _ title: String, _ selection: Binding<T>, _ items: Items, _ name: @escaping (T) -> String
    ) -> some View where Items.Element == T {
        Picker(title, selection: selection) {
            ForEach(items) { Text(name($0)).tag($0) }
        }
        .labelsHidden()
        .fixedSize()
        .frame(width: controlWidth, alignment: .leading)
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

final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    var onVisibilityChange: ((Bool) -> Void)?

    func show(config: Config, onChange: @escaping (Config) -> Void, makePreview: @escaping (Config, Bool) -> NSView) {
        if window == nil {
            let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "Clawdbar Settings"
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.contentView = NSHostingView(rootView: SettingsView(model: SettingsModel(config: config, onChange: onChange, makePreview: makePreview)))
            w.center()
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
