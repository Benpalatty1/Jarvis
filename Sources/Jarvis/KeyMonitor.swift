import AppKit
import JarvisCore

/// Watches the keyboard and mouse and reports when Control is held alone. Requires Accessibility.
@MainActor
final class KeyMonitor {
    private static let holdTime = 0.35
    private static let longestCommand = 20.0

    private let onAction: (HoldDetector.Action) -> Void
    private var detector = HoldDetector()
    private var monitors: [Any] = []
    private var holdTimer: Timer?
    private var releaseCheck: Timer?
    private var controlDown = Date()

    init(onAction: @escaping (HoldDetector.Action) -> Void) {
        self.onAction = onAction
    }

    func start() {
        guard monitors.isEmpty else { return }
        let modifiers = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            let flags = event.modifierFlags
            MainActor.assumeIsolated { self?.modifiersChanged(flags) }
        }
        let others = NSEvent.addGlobalMonitorForEvents(
            matching: [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.send(.otherInput) }
        }
        let scrolling = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            // Ignore the glide after a flick, which isn't the user doing anything now.
            guard event.momentumPhase.isEmpty else { return }
            MainActor.assumeIsolated { self?.send(.otherInput) }
        }
        monitors = [modifiers, others, scrolling].compactMap { $0 }
    }

    func stop() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        send(.otherInput)
        detector = HoldDetector()
    }

    /// macOS keeps its own shortcuts, such as Control+arrow, from our monitors, but still counts the key press.
    private var keyPressedSinceControlDown: Bool {
        let sinceKey = min(CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown),
                           CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown))
        return sinceKey < Date().timeIntervalSince(controlDown)
    }

    private func modifiersChanged(_ flags: NSEvent.ModifierFlags) {
        send(.modifiers(control: flags.contains(.control),
                        others: !flags.isDisjoint(with: [.command, .option, .shift, .function])))
    }

    private func send(_ event: HoldDetector.Event) {
        let action = detector.handle(event)
        switch action {
        case .none: return
        case .armTimer:
            controlDown = Date()
            holdTimer = .scheduledTimer(withTimeInterval: Self.holdTime, repeats: false) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.send(self.keyPressedSinceControlDown ? .otherInput : .thresholdElapsed)
                }
            }
        case .startListening: watchForMissedRelease()
        case .cancel, .stopAndRun:
            holdTimer?.invalidate()
            releaseCheck?.invalidate()
        }
        onAction(action)
    }

    /// Password fields can hide key events from us, so also check the real key state,
    /// and never record for longer than a command could take.
    private func watchForMissedRelease() {
        let started = Date()
        releaseCheck = .scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.keyPressedSinceControlDown {
                    self.send(.otherInput)
                } else if !CGEventSource.flagsState(.combinedSessionState).contains(.maskControl) {
                    self.send(.modifiers(control: false, others: false))
                } else if Date().timeIntervalSince(started) > Self.longestCommand {
                    self.send(.otherInput)
                }
            }
        }
    }
}
