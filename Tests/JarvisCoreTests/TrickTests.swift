import Foundation
import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Launch my missiles.", Trick.missiles), ("Jarvis, fire the missiles!", .missiles), ("launch missiles", .missiles), ("Launch the nukes", .missiles),
    ("Self-destruct.", .selfDestruct), ("Start the self destruct sequence", .selfDestruct), ("Snap your fingers", .snap), ("Do the Thanos snap.", .snap),
    ("Release the ducks!", .ducks), ("Make it rain", .money), ("Abduct me.", .ufo), ("Beam me up", .ufo), ("Do a barrel roll!", .barrelRoll),
    ("Party mode", .party), ("Let's party!", .party), ("Happy New Year!", .newYear), ("Set off some fireworks", .newYear),
    ("Flip a coin", .coin), ("Heads or tails?", .coin), ("Can you roll a dice?", .dice), ("Roll the die", .dice), ("Magic 8 ball.", .eightBall),
    ("Magic 8-ball, will I be rich?", .eightBall), ("Ask the magic eight ball if I'll be famous", .eightBall), ("Tell me a joke", .joke), ("Tell me another joke please", .joke),
    ("Roast me", .roast), ("Who's your daddy?", .daddy), ("Who’s your daddy", .daddy), ("Good morning, Jarvis.", .morning), ("Goodnight", .night), ("Good night Jarvis", .night),
    ("I love you, Jarvis", .hearts), ("Open the pod bay doors", .podBay), ("Open the pod bay doors, HAL.", .podBay),
])
func hearsTricks(said: String, expected: Trick) { #expect(parseTrick(said) == expected) }

@Test(arguments: ["Launch Spotify", "Launch missile command", "Play Make It Rain", "Search for rubber ducks", "Open the door", "Play party music", "Good morning Vietnam",
                  "Play I Love You by Celine Dion", "Close everything", "Find me a joke book", "What is a barrel roll", "Search for happy new year cards", "Undo that", "Restart", "", "Go to sleep",
                  "Type happy new year", "Email Sam happy new year", "When I say party mode, open Spotify"])
func leavesRealRequestsAlone(said: String) { #expect(parseTrick(said) == nil) }

@Test func everyTrickHasSomethingToSay() {
    for trick in Trick.allCases {
        for seed in 0..<40 { #expect(!TrickResult(trick, seed: seed).words.isEmpty, "\(trick)") }
    }
}

@Test func chanceIsFair() {
    var random = SystemRandomNumberGenerator()
    let coins = (0..<4000).map { _ in TrickResult(.coin, seed: .random(in: 0..<1_000_000, using: &random)).number }
    #expect(Set(coins) == [0, 1] && (1800...2200).contains(coins.filter { $0 == 1 }.count))
    let dice = (0..<6000).map { _ in TrickResult(.dice, seed: .random(in: 0..<1_000_000, using: &random)).number }
    for face in 1...6 { #expect((850...1150).contains(dice.filter { $0 == face }.count)) }
    #expect(TrickResult(.dice, seed: 3).words.contains("\(TrickResult(.dice, seed: 3).number)"))
}

@Test func newYearIsTheRightOne() throws {
    let calendar = Calendar(identifier: .gregorian)
    func date(_ y: Int, _ m: Int, _ d: Int) throws -> Date { try #require(calendar.date(from: DateComponents(year: y, month: m, day: d))) }
    #expect(TrickResult.newYear(on: try date(2026, 12, 31), calendar) == 2027)
    #expect(TrickResult.newYear(on: try date(2027, 1, 1), calendar) == 2027)
}

@Test func everyAnimationHasSafeSound() {
    for trick in Trick.allCases {
        let wave = Soundtrack.samples(for: trick).map { Double(max(abs($0.x), abs($0.y))) }
        #expect(!wave.isEmpty, "\(trick)")
        #expect(wave.allSatisfy { abs($0) <= 1 }, "\(trick)")
        #expect((wave.map(abs).max() ?? 0) > 0.05, "\(trick)")
        #expect(abs(wave.last ?? 1) < 0.02, "\(trick)")
        #expect(Double(wave.count) / SoundSet.rate <= trick.length + 1, "\(trick)")
    }
}

@Test func tricksAreOnUnlessTurnedOff() throws {
    #expect(try JSONDecoder().decode(Config.self, from: Data("{}".utf8)).tricks)
    #expect(try !JSONDecoder().decode(Config.self, from: Data(#"{"tricks":false}"#.utf8)).tricks)
}
