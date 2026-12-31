import Foundation
import Testing
@testable import JarvisCore

@Test func showsWhoHandledIt() {
    var run = RunLog()
    run.note(.handy, "Turned your voice into words", at: 0.4)
    run.note(.jarvis, "Recognised it", at: 0.41)
    #expect(run.route == "Jarvis itself")
    let step = run.begin(.macAI, "Working out what you meant", at: 0.5)
    #expect(run.steps.last?.took == nil)
    run.end(step, detail: "volume down", at: 0.9)
    #expect(abs((run.steps.last?.took ?? 0) - 0.4) < 0.001 && run.steps.last?.detail == "volume down")
    #expect(run.route == "Mac AI")
    run.note(.claude, "Asked Claude", at: 1)
    #expect(run.route == "Mac AI + Claude")
}

@Test func finishingClosesOpenSteps() {
    var run = RunLog()
    run.heard = "find me a car"
    _ = run.begin(.claude, "Asked Claude", at: 1)
    run.finish("Cancelled", .cancelled, at: 3)
    #expect(run.state == .cancelled && run.took == 3 && run.steps[0].took == 2 && !run.steps[0].ok)
    run.finish("Done", .done, at: 9)
    #expect(run.state == .cancelled)  // The first ending stands.
    #expect(run.text.contains("find me a car") && run.text.contains("Claude") && run.text.contains("Cancelled"))
}

@Test func explainsStepsInPlainEnglish() {
    #expect(explained(.volume(30)) == "Set the volume to 30")
    #expect(explained(.open("youtube")) == "Open youtube")
    #expect(explained(.unknown("blah blah")) == "Didn't recognise “blah blah”")
    #expect(explained(PlanStep.click(4, "Search")) == "Click “Search” (item 4)")
    #expect(!explained(.press(.newTab)).contains("JarvisCore"))
}
