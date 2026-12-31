import CoreGraphics
import Foundation
import JarvisCore
import Synchronization

/// Lets Esc cancel Jarvis. It only watches keys while Jarvis is busy, so typing is untouched the rest of the time.
/// It has its own thread, so typing never waits for Jarvis. Requires Accessibility.
final class EscapeKey: @unchecked Sendable {
    private let watch = Mutex(EscapeWatch())
    private let onCancel: @MainActor @Sendable () -> Void
    private var tap: CFMachPort?  // Set once, before the thread starts.

    init(onCancel: @escaping @MainActor @Sendable () -> Void) { self.onCancel = onCancel }

    @MainActor
    var busy: Bool {
        get { watch.withLock { $0.busy } }
        set {
            if newValue, tap == nil { start() }
            watch.withLock { $0.busy = newValue }
            update()
        }
    }

    @MainActor
    var isWatching: Bool { tap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

    private func update() {
        guard let tap else { return }
        watch.withLock { CGEvent.tapEnable(tap: tap, enable: $0.isNeeded) }
    }

    private func start() {
        let events = CGEventMask(1 << CGEventType.keyDown.rawValue | 1 << CGEventType.keyUp.rawValue)
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: events, callback: { _, type, event, me in
            guard let me else { return Unmanaged.passUnretained(event) }
            return Unmanaged<EscapeKey>.fromOpaque(me).takeUnretainedValue().pressed(type, event) ? Unmanaged.passUnretained(event) : nil
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap, let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else { return }
        nonisolated(unsafe) let toAdd = source
        Thread.detachNewThread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), toAdd, .commonModes)
            CFRunLoopRun()
        }
    }

    /// Whether the app in front should get the key.
    private func pressed(_ type: CGEventType, _ event: CGEvent) -> Bool {
        guard type == .keyDown || type == .keyUp else {
            update()  // macOS switched the watching off, so switch it back on if it's still needed.
            return true
        }
        let key = EscapeWatch.Key(isDown: type == .keyDown,
                                  isEscape: event.getIntegerValueField(.keyboardEventKeycode) == 53,
                                  fromJarvis: event.getIntegerValueField(.eventSourceUnixProcessID) == Int64(getpid()),
                                  withModifiers: !event.flags.isDisjoint(with: [.maskCommand, .maskAlternate, .maskShift, .maskControl]))
        let decision = watch.withLock { $0.handle(key) }
        if decision == .cancel { Task { @MainActor in onCancel() } }
        if decision == .swallow { update() }
        return decision == .pass
    }
}
