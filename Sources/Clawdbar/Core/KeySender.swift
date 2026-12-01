import AppKit

/// Synthesises key presses in the app that's in front — the only way the
/// Touch Bar buttons can answer Claude, whose prompts are keyboard-driven.
/// macOS discards these events unless Clawdbar has Accessibility access.
enum KeySender {
    static let escape: CGKeyCode = 0x35
    static let space: CGKeyCode = 0x31
    static let f18: CGKeyCode = 0x4F
    static let returnKey: CGKeyCode = 0x24
    static let aKey: CGKeyCode = 0x00
    static let deleteKey: CGKeyCode = 0x33
    static let uKey: CGKeyCode = 0x20

    /// Asks macOS for Accessibility access (shows the system prompt once).
    @discardableResult
    static func requestAccess() -> Bool {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue()
        return AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
    }

    static var hasAccess: Bool { AXIsProcessTrusted() }

    /// Opens System Settings → Privacy & Security → Accessibility.
    static func openAccessibilitySettings() {
        guard let pane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(pane)
    }

    static func tap(_ code: CGKeyCode, flags: CGEventFlags = []) {
        key(code, down: true, flags: flags)
        key(code, down: false, flags: flags)
    }

    /// Posts one key-down or key-up; `autorepeat` marks a held-key repeat.
    static func key(_ code: CGKeyCode, down: Bool, autorepeat: Bool = false, flags: CGEventFlags = []) {
        let event = CGEvent(keyboardEventSource: CGEventSource(stateID: .hidSystemState), virtualKey: code, keyDown: down)
        if !flags.isEmpty { event?.flags = flags }
        if autorepeat { event?.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
        event?.post(tap: .cghidEventTap)
    }

    /// Types a short string as Unicode, whatever the keyboard layout.
    static func type(_ text: String) {
        let units = Array(text.utf16)
        let origin = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: origin, virtualKey: 0, keyDown: down) else { continue }
            event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            event.post(tap: .cghidEventTap)
        }
    }
}
