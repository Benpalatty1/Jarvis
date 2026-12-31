import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Click Send.", Command.click("send")),
    ("Click on the sign in button", .click("sign in")),
    ("Press Continue", .click("continue")),
    ("Press enter", .press(.enter)),
    ("Tap search bar", .click("search bar")),
])
func parsesClicks(transcript: String, expected: Command) {
    #expect(parse(transcript) == expected)
}

@Test func songTitlesDoNotClick() {
    #expect(parseSteps("Play stay and press on") == [.play("stay and press on")])
}

@Test func harmlessGuessesRunAsSteps() {
    #expect(checkGuess(["open Brave", "volume down"]) == .run([.open("brave"), .volumeDown]))
}
@Test(arguments: ["press enter", "type hello", "click send", "close safari", "close tab", "paste", "run backup", "save"])
func riskyGuessesAreOnlySuggested(guess: String) {
    #expect(checkGuess(["volume down", guess]) == .suggest("volume down, then " + guess))
}
@Test func searchingASiteWithNoWordsOpensIt() {
    #expect(checkGuess(["open Brave", "search youtube"]) == .run([.open("brave"), .open("youtube")]))
}
@Test func uselessGuessesAreRejected() {
    #expect(checkGuess([]) == .giveUp)
    #expect(checkGuess(["delete files"]) == .giveUp)
}
