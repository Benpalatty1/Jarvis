/// Decides when Control is being held on its own, as opposed to used in a shortcut.
public struct HoldDetector: Sendable {
    public enum Event: Sendable { case modifiers(control: Bool, others: Bool), otherInput, thresholdElapsed }
    public enum Action: Equatable, Sendable { case none, armTimer, startListening, stopAndRun, cancel }

    /// `blocked` means Control is part of a shortcut; ignore it until it is released.
    private enum State { case idle, armed, listening, blocked }
    private var state = State.idle

    public init() {}

    public mutating func handle(_ event: Event) -> Action {
        switch (state, event) {
        case (.idle, .modifiers(control: true, others: false)):
            state = .armed
            return .armTimer
        case (.idle, .modifiers(control: true, others: true)):
            state = .blocked
            return .none
        case (.armed, .thresholdElapsed):
            state = .listening
            return .startListening
        case (.armed, .otherInput), (.listening, .otherInput),
             (.armed, .modifiers(control: true, others: true)),
             (.listening, .modifiers(control: true, others: true)):
            state = .blocked
            return .cancel
        case (.armed, .modifiers(control: false, others: _)),
             (.listening, .modifiers(control: false, others: true)):
            state = .idle
            return .cancel
        case (.listening, .modifiers(control: false, others: false)):
            state = .idle
            return .stopAndRun
        case (.blocked, .modifiers(control: false, others: _)):
            state = .idle
            return .none
        default:
            return .none
        }
    }
}
