import Foundation

/// A block the user can place on the Touch Bar. Order in `Config.widgets`
/// is the order on the bar; anything not listed is switched off.
enum Widget: String, CaseIterable, Codable, Identifiable {
    case esc, mascot, voice, status, model, fiveHour, sevenDay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .esc: return "Esc key"
        case .mascot: return "Mascot"
        case .voice: return "Talk"
        case .status: return "Live status"
        case .model: return "Model"
        case .fiveHour: return "5-hour limit"
        case .sevenDay: return "Weekly limit"
        }
    }

    var detail: String {
        switch self {
        case .esc: return "For Macs without a physical Esc key"
        case .mascot: return "Acts out what Claude is doing · tap to play · hold for Settings"
        case .voice: return "Tap to toggle or hold to talk · needs Claude voice on"
        case .status: return "Pondering…, Reading file.swift, Done · timer"
        case .model: return "Your default model and the session's mode · tap for details"
        case .fiveHour: return "Time until it resets · tap for the exact time"
        case .sevenDay: return "Days until it resets · tap for the exact time"
        }
    }

    var symbol: String {
        switch self {
        case .esc: return "escape"
        case .mascot: return "face.smiling"
        case .voice: return "mic.fill"
        case .status: return "text.bubble"
        case .model: return "cpu"
        case .fiveHour: return "clock"
        case .sevenDay: return "calendar"
        }
    }
}

/// Which character lives on the bar: built in, or a custom sprite from
/// ~/.clawdbar/mascots/<id>/sprite.json (stored as "custom:<id>").
enum MascotCharacter: Hashable, Codable, Identifiable {
    case clawd, sparky, custom(String)

    var id: String {
        switch self {
        case .clawd: return "clawd"
        case .sparky: return "sparky"
        case .custom(let name): return "custom:" + name
        }
    }

    init(id: String) {
        switch id {
        case "sparky": self = .sparky
        case _ where id.hasPrefix("custom:"): self = .custom(String(id.dropFirst(7)))
        default: self = .clawd
        }
    }

    init(from decoder: Decoder) throws { self.init(id: try decoder.singleValueContainer().decode(String.self)) }
    func encode(to encoder: Encoder) throws { var c = encoder.singleValueContainer(); try c.encode(id) }

    var title: String {
        switch self {
        case .clawd: return "Clawd"
        case .sparky: return "Sparky"
        case .custom(let name): return CustomSprite.load(name)?.name ?? name
        }
    }

    /// Built-ins plus every custom mascot that has a sprite.
    static var all: [MascotCharacter] { [.clawd, .sparky] + CustomSprite.ids().map { .custom($0) } }
}

/// What Clawd wears. `seasonal` puts on the Santa hat while the winter theme
/// is active; the propeller beanie comes with a swirl lollipop.
enum Outfit: String, CaseIterable, Codable, Identifiable {
    case seasonal, propeller, headphones, chef, plain
    var id: String { rawValue }
    var title: String {
        switch self {
        case .seasonal: return "Seasonal (Santa in winter)"
        case .propeller: return "Propeller & lollipop"
        case .headphones: return "Headphones"
        case .chef: return "Chef's hat"
        case .plain: return "None"
        }
    }
}

/// When Clawdbar makes sounds (see Sounds.swift).
enum SoundMode: String, CaseIterable, Codable, Identifiable {
    case off, away, always
    var id: String { rawValue }
    var title: String {
        switch self {
        case .off: return "Off"
        case .away: return "When I'm away"
        case .always: return "Always"
        }
    }
}

/// What the limit bars show before their bar.
enum LimitLabel: String, CaseIterable, Codable, Identifiable {
    case countdown, clock, window
    var id: String { rawValue }
    var title: String {
        switch self {
        case .countdown: return "Time left (3h · 2d)"
        case .clock: return "Reset time (4:30 · Fri)"
        case .window: return "Window name (5h · 7d)"
        }
    }
}

/// How the plan limits look: two bars, or one dial with two rings.
enum LimitStyle: String, CaseIterable, Codable, Identifiable {
    case bars, rings, ringsNumbers
    var id: String { rawValue }
    var title: String {
        switch self {
        case .bars: return "Bars"
        case .rings: return "Rings"
        case .ringsNumbers: return "Rings + legend"
        }
    }
}

/// What the rings' legend says (outer ring's row first, then the inner one).
enum RingLegend: String, CaseIterable, Codable, Identifiable {
    case nearest, clock, percent
    var id: String { rawValue }
    var title: String {
        switch self {
        case .nearest: return "Time left (3h · Sat)"
        case .clock: return "Reset time (14:05 · Sat 09:00)"
        case .percent: return "Time left + percent (3h 42% · Sat 12%)"
        }
    }
}

/// Seasonal dressing: Santa hat + falling snow.
enum Season: String, CaseIterable, Codable, Identifiable {
    case auto, winter, off
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: return "Automatic (1 Dec – 6 Jan)"
        case .winter: return "Always winter"
        case .off: return "Off"
        }
    }
    var isWinterNow: Bool {
        switch self {
        case .winter: return true
        case .off: return false
        case .auto:
            let c = Calendar.current.dateComponents([.month, .day], from: Date())
            return c.month == 12 || (c.month == 1 && (c.day ?? 99) <= 6)
        }
    }
}

/// Claude Code's own settings (~/.claude/settings.json), read-only.
enum ClaudeSettings {
    static func value(_ key: String) -> Any? {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json")
        guard let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return root[key]
    }

    /// Your default model, in words: "opus" → "Opus", "claude-sonnet-5-5" → "Sonnet 5.5".
    /// Hooks don't report the model, and /model can change it mid-session,
    /// so this is labelled as the default wherever it's shown.
    static var defaultModel: String? {
        guard let raw = value("model") as? String, !raw.isEmpty else { return nil }
        var parts = raw.lowercased().replacingOccurrences(of: "claude-", with: "").split(separator: "-").map(String.init)
        parts = parts.filter { !$0.allSatisfy(\.isNumber) || $0.count <= 2 }   // drop date stamps
        guard let family = parts.first else { return nil }
        let version = parts.dropFirst().joined(separator: ".")
        return family.prefix(1).uppercased() + family.dropFirst() + (version.isEmpty ? "" : " " + version)
    }
}

/// Which scene plays when the bar has been quiet for a while.
enum IdleScene: String, Codable, CaseIterable, Identifiable {
    case turns, parade, duel, heist, boss, sleigh
    var id: String { rawValue }
    var title: String {
        switch self {
        case .turns: return "Take turns"
        case .parade: return "Parade"
        case .duel: return "Duel"
        case .heist: return "The heist"
        case .boss: return "Limit boss"
        case .sleigh: return "Sleigh ride"
        }
    }
}

/// ~/.clawdbar/config.json. Every key is optional.
struct Config: Codable, Equatable {
    var widgets: [Widget]
    /// Apps that count as "where you use Claude". The bar only takes over
    /// while one of these is frontmost.
    var apps: [String]
    /// Troubleshooting only: logs to ~/.clawdbar and accepts test events.
    var diagnostics: Bool
    var mascot: MascotCharacter
    var season: Season
    var outfit: Outfit
    var sounds: SoundMode
    var limitLabel: LimitLabel
    /// Mention how old the usage numbers are (tap details and menu).
    var showUsageAge: Bool
    /// Minutes of nothing happening before mascots parade across the bar (0 = off).
    var paradeAfter: Int
    /// The idle scene, or all of them taking turns.
    var idleScene: IdleScene = .turns
    /// Sound effects in scenes (still follows Sounds: never when that's Off).
    var sceneSounds = true
    /// Seconds into a task before Clawd's side project plays (0 = off).
    var workSceneAfter = 30
    /// Background music while it plays ("Numbers" by Temporex).
    var sideProjectMusic = true
    /// How loud the music plays, 0–1 (soft by default: it runs under your work).
    var sideProjectMusicVolume = 0.2
    /// Its sound effects: the party's "huss huss huss" and the cheer when Claude finishes.
    var sideProjectSounds = true
    /// Rings + legend (time left and percent) by default: the most room for
    /// the status and the side project.
    var limitStyle: LimitStyle = .ringsNumbers
    var ringLegend: RingLegend = .percent
    /// Opt-in: token totals Claude Code records per project (numbers only).
    var tokenCounts: Bool
    /// Names you gave your mascots, keyed by mascot id ("clawd", "custom:tempo").
    var mascotNames: [String: String]

    /// What to call a mascot: your name for it, or its own.
    func name(for m: MascotCharacter) -> String {
        let n = mascotNames[m.id]?.trimmingCharacters(in: .whitespaces) ?? ""
        return n.isEmpty ? m.title : n
    }

    static var defaultWidgets: [Widget] {
        (Device.hasPhysicalEsc ? [] : [.esc]) + [.mascot, .voice, .status, .fiveHour, .sevenDay]
    }

    static let defaultApps = [
        "com.todesktop.230313mzl4w4u92", // Cursor
        "com.microsoft.VSCode",
        "com.microsoft.VSCodeInsiders",
        "com.exafunction.windsurf",
        "com.vscodium",
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "dev.warp.Warp-Stable",
        "com.mitchellh.ghostty",
        "net.kovidgoyal.kitty",
        "com.github.wez.wezterm",
        "org.alacritty",
        "com.anthropic.claudefordesktop",
    ]

    static var defaults: Config {
        Config(widgets: defaultWidgets, apps: defaultApps, diagnostics: false, mascot: .clawd, season: .auto, outfit: .seasonal, sounds: .away, limitLabel: .countdown, showUsageAge: false, paradeAfter: 10, tokenCounts: false, mascotNames: [:])
    }

    init(widgets: [Widget], apps: [String], diagnostics: Bool, mascot: MascotCharacter, season: Season, outfit: Outfit, sounds: SoundMode, limitLabel: LimitLabel, showUsageAge: Bool, paradeAfter: Int, tokenCounts: Bool, mascotNames: [String: String]) {
        self.widgets = widgets
        self.apps = apps
        self.diagnostics = diagnostics
        self.mascot = mascot
        self.season = season
        self.outfit = outfit
        self.sounds = sounds
        self.limitLabel = limitLabel
        self.showUsageAge = showUsageAge
        self.paradeAfter = paradeAfter
        self.tokenCounts = tokenCounts
        self.mascotNames = mascotNames
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Unknown widget ids (from a newer version) are skipped, not fatal.
        let ids = try c.decodeIfPresent([String].self, forKey: .widgets)
        widgets = ids.map { $0.compactMap(Widget.init(rawValue:)) } ?? Config.defaultWidgets
        apps = try c.decodeIfPresent([String].self, forKey: .apps) ?? Config.defaultApps
        diagnostics = try c.decodeIfPresent(Bool.self, forKey: .diagnostics) ?? false
        mascot = (try? c.decodeIfPresent(MascotCharacter.self, forKey: .mascot)) ?? .clawd
        season = (try? c.decodeIfPresent(Season.self, forKey: .season)) ?? .auto
        outfit = (try? c.decodeIfPresent(Outfit.self, forKey: .outfit)) ?? .seasonal
        // 0.1 stored a Bool here.
        if let on = try? c.decodeIfPresent(Bool.self, forKey: .sounds) { sounds = on ? .always : .off }
        else { sounds = (try? c.decodeIfPresent(SoundMode.self, forKey: .sounds)) ?? .away }
        limitLabel = (try? c.decodeIfPresent(LimitLabel.self, forKey: .limitLabel)) ?? .countdown
        showUsageAge = try c.decodeIfPresent(Bool.self, forKey: .showUsageAge) ?? false
        paradeAfter = max(0, try c.decodeIfPresent(Int.self, forKey: .paradeAfter) ?? 10)
        idleScene = (try? c.decodeIfPresent(IdleScene.self, forKey: .idleScene)) ?? .turns
        sceneSounds = (try? c.decodeIfPresent(Bool.self, forKey: .sceneSounds)) ?? true
        workSceneAfter = max(0, (try? c.decodeIfPresent(Int.self, forKey: .workSceneAfter)) ?? 30)
        sideProjectMusic = (try? c.decodeIfPresent(Bool.self, forKey: .sideProjectMusic)) ?? true
        sideProjectSounds = (try? c.decodeIfPresent(Bool.self, forKey: .sideProjectSounds)) ?? true
        sideProjectMusicVolume = min(1, max(0.02, (try? c.decodeIfPresent(Double.self, forKey: .sideProjectMusicVolume)) ?? 0.2))
        limitStyle = (try? c.decodeIfPresent(LimitStyle.self, forKey: .limitStyle)) ?? .ringsNumbers
        ringLegend = (try? c.decodeIfPresent(RingLegend.self, forKey: .ringLegend)) ?? .percent
        tokenCounts = try c.decodeIfPresent(Bool.self, forKey: .tokenCounts) ?? false
        mascotNames = (try? c.decodeIfPresent([String: String].self, forKey: .mascotNames)) ?? [:]
    }

    // MARK: Storage

    static var directory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".clawdbar", isDirectory: true)
    }
    static var file: URL { directory.appendingPathComponent("config.json") }
    static var socketPath: String { directory.appendingPathComponent("clawdbar.sock").path }

    static func load() -> Config {
        guard let data = try? Data(contentsOf: file),
              let config = try? JSONDecoder().decode(Config.self, from: data) else { return .defaults }
        return config
    }

    func save() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: Config.file, options: .atomic)
        chmod(Config.file.path, 0o600)
    }
}
