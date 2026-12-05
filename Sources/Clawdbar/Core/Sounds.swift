import AppKit

/// Clawdbar's sound cues (Resources/Sounds: its own, synthesised by
/// scripts/make-sounds.py, plus the CC0 and licensed clips listed in
/// CREDITS.md), each timed to its interaction.
///   off      silent
///   away     only "needs you", "done" and "limit reached", and only while
///            you're in another app, so you hear Claude without watching it
///   always   every cue, including taps and Talk on/off
enum Sounds {
    enum Cue: String {
        case talkStart = "talk-start", talkStop = "talk-stop", tap, attention, done, rest
        // Scene effects
        case ignite, clash, whoosh, hit, ko, powerup, alarm, buzz, sparkle, charge, beam, blip, click, bells, heartbeat, gong, versus, huss
        // Clawd Max: Special edition, licensed voice clips (Resources/Sounds/CREDITS.md)
        case omae, nani
        var isAlert: Bool { self == .attention || self == .done || self == .rest }
    }

    static var mode = SoundMode.away
    /// True while none of the apps you use Claude in is in front.
    static var isAway: () -> Bool = { false }

    private static var cache: [Cue: NSSound] = [:]

    static func play(_ cue: Cue) {
        switch mode {
        case .off: return
        case .away: guard cue.isAlert, isAway() else { return }
        case .always: break
        }
        output(cue)
    }

    /// Settings: let people hear a cue they just triggered (unless Off).
    static func preview(_ cue: Cue) {
        guard mode != .off else { return }
        output(cue)
    }

    /// Scene effects: with Sounds set to Always, or (unless Sounds is Off)
    /// for a scene you started yourself from the menu or Settings.
    static var sceneSounds = true
    static func scene(_ cue: Cue, asked: Bool) {
        guard sceneSounds else { return }
        switch mode {
        case .off: return
        case .away: guard asked else { return }
        case .always: break
        }
        output(cue, volume: 0.45)
    }

    /// Side project effects (Settings → Sounds → Side project sounds): they
    /// play whenever Sounds isn't Off, since the side project only runs while
    /// you're waiting on Claude. Switching them off silences one in flight.
    static var sideProjectSounds = true { didSet { if !sideProjectSounds { stopScene() } } }
    static func work(_ cue: Cue) {
        guard sideProjectSounds, mode != .off else { return }
        output(cue, volume: 0.45)
        // The recorded "HUSS HUSS, HUSS!" carries its own bit of "Numbers":
        // it slots into the song, which steps aside for exactly the clip's
        // length and carries on from where it was, with no gap.
        if cue == .huss, let m = musicPlayer, m.isPlaying {
            m.pause()
            let wait = cache[cue]?.duration ?? 1
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
                if musicWanted, musicPlayer === m, !m.isPlaying { m.resume() }
            }
        }
    }

    /// The cue that goes with a mood, for previews.
    static func cue(for mood: Mood) -> Cue? {
        switch mood {
        case .alert: return .attention
        case .happy: return .done
        case .resting: return .rest
        case .listening: return .talkStart
        default: return .tap
        }
    }

    /// Silence the scene effects (a scene was stopped or swapped).
    static func stopScene() {
        let scene: [Cue] = [.ignite, .clash, .whoosh, .hit, .ko, .powerup, .alarm, .buzz, .sparkle, .charge, .beam, .blip, .click, .bells, .heartbeat, .gong, .versus, .huss, .omae, .nani]
        for c in scene { cache[c]?.stop() }
    }

    /// Background music for Clawd's side project (Settings → Cutscenes &
    /// Seasons), looping softly while it plays: "Numbers" by Temporex, used
    /// as background music only (Resources/Sounds/CREDITS.md). Your own
    /// track in ~/.clawdbar/sounds/side-project-music.* plays instead.
    static var musicURL: URL? {
        customURL("side-project-music")
            ?? ["mp3", "m4a"].lazy.compactMap { Bundle.main.url(forResource: "numbers", withExtension: $0, subdirectory: "Sounds") }.first
    }
    private static var musicPlayer: NSSound?
    /// Settings → Sounds → Side project music volume; changes apply at once.
    static var musicVolume: Float = 0.2 { didSet { musicPlayer?.volume = musicVolume } }
    private static var musicWanted = false
    static func music(_ on: Bool) {
        musicWanted = on && mode != .off && musicURL != nil
        guard on, mode != .off, let url = musicURL else { musicPlayer?.pause(); return }
        if musicPlayer == nil {
            musicPlayer = NSSound(contentsOf: url, byReference: true)
            musicPlayer?.loops = true
            musicPlayer?.volume = musicVolume
        }
        guard let m = musicPlayer, !m.isPlaying else { return }
        if !m.resume() { m.play() }
    }

    /// Your own sound for a cue, if you've put one in ~/.clawdbar/sounds/
    /// named after it (gong.wav, beam.mp3, …). It stays on your Mac.
    static func customURL(_ name: String) -> URL? {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".clawdbar/sounds")
        return ["wav", "mp3", "m4a", "aiff"].lazy.map { dir.appendingPathComponent("\(name).\($0)") }
            .first { FileManager.default.isReadableFile(atPath: $0.path) }
    }

    private static func output(_ cue: Cue, volume: Float = 0.6) {
        if cache[cue] == nil,
           let url = customURL(cue.rawValue)
            ?? ["wav", "mp3", "m4a"].lazy.compactMap({ Bundle.main.url(forResource: cue.rawValue, withExtension: $0, subdirectory: "Sounds") }).first {
            cache[cue] = NSSound(contentsOf: url, byReference: true)
        }
        guard let sound = cache[cue] else { return }
        sound.stop()
        sound.volume = volume
        sound.play()
    }
}
