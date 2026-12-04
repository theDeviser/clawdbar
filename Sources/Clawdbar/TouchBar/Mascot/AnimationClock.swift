import Foundation

/// One 15 fps clock for every animated view (mascot, snow, parade). It runs
/// only while the bar or Settings is on screen: macOS keeps a dismissed bar's
/// views alive, so per-view timers would keep drawing nothing all day.
final class AnimationClock {
    static let shared = AnimationClock()
    static let fps: Double = 15

    private struct Entry { weak var owner: AnyObject?; let tick: () -> Void }
    private var entries: [Entry] = []
    private var timer: Timer?

    /// `tick` should capture `owner` weakly; the entry goes when the owner does.
    func add(_ owner: AnyObject, _ tick: @escaping () -> Void) {
        entries.append(Entry(owner: owner, tick: tick))
    }

    func start() {
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1 / Self.fps, repeats: true) { [weak self] _ in self?.fire() }
        t.tolerance = 0.01
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() { timer?.invalidate(); timer = nil }

    private func fire() {
        entries.removeAll { $0.owner == nil }
        entries.forEach { $0.tick() }
    }
}
