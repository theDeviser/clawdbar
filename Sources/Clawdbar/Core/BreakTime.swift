import Foundation

/// What the status line says while a plan limit is used up: short, kind
/// nudges away from the screen, picked for how long the break is and the
/// time of day. They rotate every 20 seconds, starting with the headline.
enum BreakTime {
    static func lines(until reset: Date, weekly: Bool, now: Date = Date()) -> [String] {
        let left = reset.timeIntervalSince(now)
        let hour = Calendar.current.component(.hour, from: now)
        let night = hour >= 23 || hour < 5, morning = (5..<11).contains(hour), evening = (18..<23).contains(hour)

        if weekly {
            let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("EEEE")
            return ["Weekly limit reached", "Claude's recharging till \(f.string(from: reset))",
                    "Plan something offline", "Read, walk, rest", "See you after the reset"]
        }
        if night {
            return ["Limit reached. Get some sleep", "Claude's napping. You too?", "Back fresh after the reset"]
        }
        if left < 20 * 60 {
            return ["Limit reached. Quick break", "Stretch your back", "Refill your water", "Rest your eyes: look far away"]
        }
        if left < 90 * 60 {
            var l = ["Limit reached. Take a walk", "Make a proper coffee", "Touch some grass", "Tidy your desk"]
            if morning { l.insert("Morning walk?", at: 1) }
            if evening { l.insert("Start dinner early", at: 1) }
            return l
        }
        var l = ["Limit reached. Go outside", "Touch some grass", "Lunch away from the screen", "Call a friend"]
        if morning { l.insert("Long morning walk?", at: 1) }
        if evening { l.insert("Enjoy your evening", at: 1) }
        return l
    }

    /// The line to show now (changes every 20 s).
    static func current(until reset: Date, weekly: Bool, since start: Date, now: Date = Date()) -> String {
        let l = lines(until: reset, weekly: weekly, now: now)
        return l[(Int(now.timeIntervalSince(start)) / 20) % l.count]
    }
}
