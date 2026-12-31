import CoreGraphics
import Foundation
import JarvisCore

/// Sends keys to the app in front. Uses the Accessibility permission Jarvis already needs.
enum Keyboard {
    static func press(_ shortcut: Shortcut) {
        let (key, flags) = keys(for: shortcut)
        send(key, flags)
    }

    /// Stops, returning false, as soon as `mayContinue` says the wrong app is in front.
    @MainActor
    static func type(_ text: String, while mayContinue: () -> Bool) async -> Bool {
        // Keyboard events carry only a few characters each. Splitting by Character keeps emoji whole.
        for character in text {
            guard !Task.isCancelled, mayContinue() else { return false }
            let units = Array(String(character).utf16)
            for down in [true, false] {
                let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)
                event?.flags = []
                event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                event?.post(tap: .cghidEventTap)
            }
            try? await Task.sleep(for: .milliseconds(4))
        }
        return true
    }

    private static func send(_ key: CGKeyCode, _ flags: CGEventFlags) {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }

    /// Key positions on a standard Mac keyboard.
    private static func keys(for shortcut: Shortcut) -> (CGKeyCode, CGEventFlags) {
        let command = CGEventFlags.maskCommand
        let commandShift: CGEventFlags = [.maskCommand, .maskShift]
        switch shortcut {
        case .newTab: return (17, command)
        case .closeTab: return (13, command)
        case .reopenTab: return (17, commandShift)
        case .nextTab: return (48, .maskControl)
        case .previousTab: return (48, [.maskControl, .maskShift])
        case .back: return (33, command)
        case .forward: return (30, command)
        case .refresh: return (15, command)
        case .newWindow: return (45, command)
        case .closeWindow: return (13, commandShift)
        case .minimise: return (46, command)
        case .fullScreen: return (3, [.maskCommand, .maskControl])
        case .copy: return (8, command)
        case .paste: return (9, command)
        case .cut: return (7, command)
        case .undo: return (6, command)
        case .redo: return (6, commandShift)
        case .selectAll: return (0, command)
        case .save: return (1, command)
        case .find: return (3, command)
        case .enter: return (36, [])
        case .escape: return (53, [])
        case .nextField: return (48, [])
        case .deleteBack: return (51, [])
        case .up: return (126, [])
        case .down: return (125, [])
        case .left: return (123, [])
        case .right: return (124, [])
        case .space: return (49, [])
        case .zoomIn: return (24, command)
        case .zoomOut: return (27, command)
        case .actualSize: return (29, command)
        case .nextWindow: return (50, command)
        case .previousDesktop: return (123, [.maskControl, .maskSecondaryFn, .maskNumericPad])
        case .nextDesktop: return (124, [.maskControl, .maskSecondaryFn, .maskNumericPad])
        case .top: return (126, command)
        case .bottom: return (125, command)
        case .screenshot: return (20, commandShift)
        case .lock: return (12, [.maskCommand, .maskControl])
        }
    }
}
