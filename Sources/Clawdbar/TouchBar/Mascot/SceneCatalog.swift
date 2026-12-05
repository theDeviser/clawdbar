import Foundation

/// Every scripted scene, in one list: the bar, the menu, Settings and the
/// website export all read it. A new scene is one line here plus its file.
/// (The parade is older and drawn separately, so it isn't listed.)
enum SceneCatalog {
    struct Entry {
        let id: String              // file names on the website: docs/scenes/<id>.png
        let title: String           // menu and Settings
        let type: SceneView.Type
        var winterOnly = false
        var takesTurns = true       // part of "Take turns" when idle
        var whileWorking = false    // plays while Claude works, not when idle
    }

    static let all: [Entry] = [
        Entry(id: "duel", title: "Duel", type: DuelView.self),
        Entry(id: "boss", title: "Limit Boss", type: LimitBossView.self, takesTurns: false),   // turns up at 80%
        Entry(id: "heist", title: "The Heist", type: HeistView.self),
        Entry(id: "sleigh", title: "Sleigh Ride", type: SleighView.self, winterOnly: true),
        Entry(id: "side-project", title: "Side Project", type: SideProjectView.self, takesTurns: false, whileWorking: true),
    ]

    static func entry(_ id: String) -> Entry? { all.first { $0.id == id } }
}
