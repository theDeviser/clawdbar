import Foundation

/// Which Mac we're on. Touch Bar MacBook Pros shipped 2016–2022; models from
/// late 2019 on also have a physical Esc key, so the on-bar Esc is optional.
enum Device {
    static let model: String = {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var buffer = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.model", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }()

    /// 13"/15" 2016–2019: Esc exists only on the Touch Bar.
    private static let touchBarWithoutEsc: Set<String> = [
        "MacBookPro13,2", "MacBookPro13,3", "MacBookPro14,2", "MacBookPro14,3",
        "MacBookPro15,1", "MacBookPro15,2", "MacBookPro15,3", "MacBookPro15,4",
    ]
    /// 16" 2019, 13" 2020 (Intel + M1), 13" 2022 (M2): physical Esc key.
    private static let touchBarWithEsc: Set<String> = [
        "MacBookPro16,1", "MacBookPro16,2", "MacBookPro16,3", "MacBookPro16,4",
        "MacBookPro17,1", "Mac14,7",
    ]

    static var hasTouchBar: Bool { touchBarWithoutEsc.contains(model) || touchBarWithEsc.contains(model) }
    static var hasPhysicalEsc: Bool { !touchBarWithoutEsc.contains(model) }

    static var summary: String {
        "\(model) · " + (hasPhysicalEsc ? "physical Esc key" : "Esc only on Touch Bar")
    }
}
