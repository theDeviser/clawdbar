import AppKit
import ObjectiveC

/// Puts a Touch Bar on screen above whichever app is in front.
///
/// AppKit can do this, but only through two class methods that aren't in the
/// public headers. We resolve them at runtime and call their implementations
/// directly. If a future macOS drops them, `isAvailable` is false and the app
/// simply shows nothing — it never crashes.
enum TouchBarPresenter {
    private typealias PresentIMP = @convention(c) (AnyClass, Selector, NSTouchBar, NSString?) -> Void
    private typealias DismissIMP = @convention(c) (AnyClass, Selector, NSTouchBar) -> Void

    private static let presentSelector = Selector(("presentSystemModalTouchBar:systemTrayItemIdentifier:"))
    private static let dismissSelector = Selector(("dismissSystemModalTouchBar:"))

    private static func implementation(_ selector: Selector) -> IMP? {
        class_getClassMethod(NSTouchBar.self, selector).map(method_getImplementation)
    }

    static var isAvailable: Bool { implementation(presentSelector) != nil }

    static func present(_ bar: NSTouchBar) {
        guard let imp = implementation(presentSelector) else { return }
        unsafeBitCast(imp, to: PresentIMP.self)(NSTouchBar.self, presentSelector, bar, nil)
    }

    static func dismiss(_ bar: NSTouchBar) {
        guard let imp = implementation(dismissSelector) else { return }
        unsafeBitCast(imp, to: DismissIMP.self)(NSTouchBar.self, dismissSelector, bar)
    }
}
