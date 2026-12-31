/// Decides whether an Esc press is meant for Jarvis. Anything it doesn't act on carries on to the app in front.
public struct EscapeWatch: Sendable {
    public struct Key: Sendable {
        let isDown: Bool, isEscape: Bool, fromJarvis: Bool, withModifiers: Bool
        public init(isDown: Bool, isEscape: Bool = true, fromJarvis: Bool = false, withModifiers: Bool = false) {
            (self.isDown, self.isEscape, self.fromJarvis, self.withModifiers) = (isDown, isEscape, fromJarvis, withModifiers)
        }
    }
    public enum Decision: Sendable { case pass, swallow, cancel }

    /// Whether Jarvis is working or talking.
    public var busy = false
    /// The press that cancelled is still held, so its repeats and release are kept from other apps too.
    private var held = false

    public init() {}
    public var isNeeded: Bool { busy || held }

    public mutating func handle(_ key: Key) -> Decision {
        guard key.isEscape, !key.fromJarvis else { return .pass }
        if held {
            if !key.isDown { held = false }
            return .swallow
        }
        guard busy, key.isDown, !key.withModifiers else { return .pass }
        held = true
        return .cancel
    }
}
