import Foundation
import Testing
@testable import JarvisCore

@Test(arguments: [("Woah, dragons!", "🐉"), ("whoa a shark", "🦈"), ("Oh my god, spiders everywhere!", "🕷️"), ("Look out, it's a T-Rex!", "🦖"), ("Release the penguins!", "🐧"), ("Wow, puppies", "🐕"),
                  ("Argh, there are so many spiders", "🕷️"), ("Shark attack!", "🦈"), ("Here come the pirates", "🏴‍☠️"), ("Unleash an army of cats", "🐈")])
func makesUpAScene(said: String, first: String) { #expect(parseFresh(said, seed: 3)?.cast.first == first, "\(said)") }

@Test(arguments: [("Woah, zombies!", Trick.zombies), ("whoa zombies", .zombies), ("Zombie apocalypse", .zombies), ("Raise the dead", .zombies), ("Boo!", .ghosts), ("Argh, a ghost!", .ghosts), ("Woah, aliens", .ufo),
                  ("Enter the matrix", .matrix), ("Let it snow", .snow), ("Summon a storm", .storm), ("Unlimited power!", .storm), ("Open a black hole", .blackHole), ("I passed my driving test!", .confetti),
                  ("We did it!", .confetti), ("Mic drop", .mic), ("Drop the mic.", .mic), ("Slime me", .slime), ("Smash my screen", .crack)])
func hearsNewTricks(said: String, expected: Trick) { #expect(parseTrick(said) == expected, "\(said)") }

@Test(arguments: ["Look at my calendar", "Search for dragons", "Open Penguin Books", "Play Thunder", "Find me a pizza place", "Pizza", "Heart attack", "Help me with my email", "Look for flights to Rome", "Release notes",
                  "Run the car app", "Order a pizza", "Wow, that was good", "Close the window", "Play Let It Snow", "Send in my application", "What is a black hole", "", "Oh", "Show me cats on YouTube", "Is it going to snow"])
func onlyPlaysWhenPlaying(said: String) { #expect(parseTrick(said) == nil && parseFresh(said, seed: 3) == nil, "\(said)") }

@Test func variesEachTime() {
    let scenes = (0..<60).compactMap { parseFresh("woah dragons", seed: $0) }
    #expect(Set(scenes.map(\.move)).count == 3 && Set(scenes.map(\.say)).count == 2)
    #expect(Set((0..<2000).compactMap { parseFresh("surprise me", seed: $0)?.cast }).count > 30)
}

@Test func everyThemeWorks() {
    for theme in Fresh.themes {
        for name in theme.names.split(separator: ",") { #expect(Fresh.about(String(name), seed: 1) != nil, "\(name)") }
        #expect(Fresh.make(theme, 1)?.cast.count == theme.cast.count, "\(theme.names)")
    }
}

@Test func claudeCanMakeOneUp() throws {
    let plan = try #require(Plan(reply: #"{"steps":[{"do":"fun","v":"🥒🥒","move":"march","sky":"night","sound":"boing","line":"That got out of hand."}],"more":false,"say":""}"#))
    guard case .fun(let scene) = plan.steps.first else { Issue.record("not fun"); return }
    #expect(scene.cast == ["🥒", "🥒"] && scene.move == .march && scene.sky == .night && scene.noise == .boing && scene.say == "That got out of hand.")
    #expect(Plan(reply: #"{"steps":[{"do":"fun","v":"no pictures 123"}]}"#) == nil)
    let odd = try #require(Fresh(cast: "x🐙1#️⃣ 🐙🐙🐙🐙🐙", move: "teleport", say: String(repeating: "ha ", count: 90)))
    #expect(odd.cast == Array(repeating: "🐙", count: 4) && odd.say.count == 90)
}

@Test func freshSoundsAreSafe() throws {
    for noise in Fresh.Noise.allCases {
        let wave = Soundtrack.samples(for: try #require(Fresh(cast: "🐙", noise: noise.rawValue)))
        #expect(wave.allSatisfy { abs($0) <= 1 } && (wave.map(abs).max() ?? 0) > 0.05 && abs(wave.last ?? 1) < 0.02, "\(noise)")
        #expect(Double(wave.count) / SoundSet.rate <= Fresh.length + 1, "\(noise)")
    }
}
