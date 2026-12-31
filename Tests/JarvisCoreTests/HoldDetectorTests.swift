import Testing
@testable import JarvisCore

private let down = HoldDetector.Event.modifiers(control: true, others: false)
private let up = HoldDetector.Event.modifiers(control: false, others: false)
private let chord = HoldDetector.Event.modifiers(control: true, others: true)

private func actions(_ events: [HoldDetector.Event]) -> [HoldDetector.Action] {
    var detector = HoldDetector()
    return events.map { detector.handle($0) }
}

@Test func holdingControlListensThenRuns() {
    #expect(actions([down, .thresholdElapsed, up]) == [.armTimer, .startListening, .stopAndRun])
}
@Test func quickTapDoesNothing() {
    #expect(actions([down, up, .thresholdElapsed]) == [.armTimer, .cancel, .none])
}
@Test func controlPlusKeyNeverListens() {
    #expect(actions([down, .otherInput, .thresholdElapsed, up]) == [.armTimer, .cancel, .none, .none])
}
@Test func hyperkeyChordNeverListens() {
    #expect(actions([chord, .thresholdElapsed]) == [.none, .none])
}
@Test func chordReducedToControlDoesNotArm() {
    #expect(actions([chord, down, .thresholdElapsed, up, down]) == [.none, .none, .none, .none, .armTimer])
}
@Test func addingModifierWhileListeningCancels() {
    #expect(actions([down, .thresholdElapsed, chord, up]) == [.armTimer, .startListening, .cancel, .none])
}
@Test func keyWhileListeningCancelsUntilRelease() {
    #expect(actions([down, .thresholdElapsed, .otherInput, down, up, down])
        == [.armTimer, .startListening, .cancel, .none, .none, .armTimer])
}
@Test func ordinaryTypingIsIgnored() {
    #expect(actions([.otherInput, .modifiers(control: false, others: true), up]) == [.none, .none, .none])
}
