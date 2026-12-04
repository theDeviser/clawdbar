import AppKit

/// Clawdbar's own small sound cues (Resources/Sounds, synthesised by
/// scripts/make-sounds.py), each timed to its interaction.
///   off      silent
///   away     only "needs you", "done" and "limit reached", and only while
///            you're in another app, so you hear Claude without watching it
///   always   every cue, including taps and Talk on/off
enum Sounds {
    enum Cue: String {
        case talkStart = "talk-start", talkStop = "talk-stop", tap, attention, done, rest
        // Scene effects
        case ignite, clash, whoosh, hit, ko, powerup, alarm, buzz, sparkle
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

    private static func output(_ cue: Cue, volume: Float = 0.6) {
        if cache[cue] == nil,
           let url = Bundle.main.url(forResource: cue.rawValue, withExtension: "wav", subdirectory: "Sounds") {
            cache[cue] = NSSound(contentsOf: url, byReference: true)
        }
        guard let sound = cache[cue] else { return }
        sound.stop()
        sound.volume = volume
        sound.play()
    }
}
