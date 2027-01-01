import Foundation
import Testing
@testable import JarvisCore

@Test(arguments: [("Woah, dragons!", "dragon"), ("whoa a shark", "shark"), ("Oh my god, spiders everywhere!", "spider"), ("Look out, it's a T-Rex!", "dinosaur"), ("Release the penguins!", "penguin"), ("Wow, puppies", "dog"),
                  ("Argh, there are so many spiders", "spider"), ("Shark attack!", "shark"), ("Here come the pirates", "pirate"), ("Unleash an army of cats", "cat"), ("What if dragons attacked", "dragon"),
                  ("Imagine if a shark turned up in here", "shark"), ("What if there were ninjas", "ninja"), ("Imagine loads of penguins", "penguin"), ("What if dinosaurs took over the world?", "dinosaur")])
func makesUpAScene(said: String, name: String) { #expect(parseFresh(said, seed: 3)?.name == name, "\(said)") }

@Test(arguments: [("Woah, zombies!", Trick.zombies), ("Oh, zombies", .zombies), ("What if zombies appeared", .zombies), ("What if zombies appeared right now?", .zombies), ("Imagine if there were zombies outside", .zombies), ("whoa zombies", .zombies),
                  ("Zombie apocalypse", .zombies), ("Raise the dead", .zombies), ("Boo!", .ghosts), ("Argh, a ghost!", .ghosts), ("Woah, aliens", .ufo), ("What if aliens invaded", .ufo),
                  ("Enter the matrix", .matrix), ("Let it snow", .snow), ("Summon a storm", .storm), ("Unlimited power!", .storm), ("Open a black hole", .blackHole), ("I passed my driving test!", .confetti),
                  ("We did it!", .confetti), ("Mic drop", .mic), ("Drop the mic.", .mic), ("Slime me", .slime), ("Smash my screen", .crack)])
func hearsNewTricks(said: String, expected: Trick) { #expect(parseTrick(said) == expected, "\(said)") }

@Test(arguments: ["Look at my calendar", "Search for dragons", "Open Penguin Books", "Play Thunder", "Find me a pizza place", "Pizza", "Heart attack", "Help me with my email", "Look for flights to Rome", "Release notes",
                  "Run the car app", "Order a pizza", "Wow, that was good", "Close the window", "Play Let It Snow", "Send in my application", "What is a black hole", "", "Oh", "Show me cats on YouTube", "Is it going to snow",
                  "What if I miss my train", "What if I bought a car", "What would happen if dinosaurs came back", "Imagine Dragons", "Picture of a cat", "Play Imagine", "What if it rains tomorrow"])
func onlyPlaysWhenPlaying(said: String) { #expect(parseTrick(said) == nil && parseFresh(said, seed: 3) == nil, "\(said)") }

@Test func variesEachTime() {
    let scenes = (0..<60).compactMap { parseFresh("woah pirates", seed: $0) }
    #expect(Set(scenes.map(\.acts)).count > 5 && Set(scenes.map(\.say)).count == 2 && Set(scenes.map(\.count)).count == 3)
    #expect(Set((0..<2000).compactMap { parseFresh("surprise me", seed: $0)?.name }).count > 30)
}

@Test func everyThemeWorks() {
    for theme in Fresh.themes {
        for name in theme.names.split(separator: ",") { #expect(Fresh.about(String(name), seed: 1) != nil, "\(name)") }
        #expect(Player(short: theme.star)?.extras.count == theme.star.split(separator: " ", maxSplits: 2).dropFirst(2).first?.split(separator: ",").count ?? 0, "\(theme.names)")
        #expect(theme.foe == nil || Player(short: theme.foe!) != nil, "\(theme.names)")
        for seed in 0..<6 {
            guard let scene = Fresh.make(theme, seed) else { Issue.record("\(theme.names)"); continue }
            #expect(scene.acts.first?.part == .entrance && scene.acts.last?.part == .exit && scene.acts.dropFirst().dropLast().allSatisfy { $0.part == .middle } && (3...6).contains(scene.acts.count))
            #expect((4...11).contains(scene.length), "\(theme.names) \(scene.length)")
        }
    }
}

@Test func claudeCanMakeOneUp() throws {
    let plan = try #require(Plan(reply: #"{"steps":[{"do":"fun","name":"Pickle Party","star":{"body":"thing","face":"🥒","colour":"green","extras":["sunglasses","hat"]},"count":3,"foe":{"body":"person","colour":"red"},"props":"🥒✨","acts":["pop up","dance","teleport","fight","explode"],"sky":"night","line":"Big dill."}],"more":false,"say":""}"#))
    guard case .fun(let scene) = plan.steps.first else { Issue.record("not fun"); return }
    #expect(scene.name == "pickle party" && scene.star.face == "🥒" && scene.star.extras == [.sunglasses] && scene.count == 3 && scene.foe?.colour == .red)
    #expect(scene.acts == [.popUp, .dance, .fight, .explode] && scene.sky == .night && scene.say == "Big dill." && scene.props == ["🥒", "✨"])
    #expect(Plan(reply: #"{"steps":[{"do":"fun","star":{"body":"thing"}}]}"#) == nil && Plan(reply: #"{"steps":[{"do":"fun"}]}"#) == nil)
}

@Test func oddScenesAreTidied() throws {
    let star = try #require(Player(body: "sausage dog", colour: "puce", extras: Array(repeating: "horns", count: 9)))
    let odd = Fresh(star: star, count: 900, props: "x1#️⃣🐙🐙🐙🐙🐙🐙", acts: [.poof, .dance, .dance, .walkIn, .jump, .spin, .roar, .eat], say: String(repeating: "ha ", count: 90))
    #expect(star.body == .person && star.colour == .blue && star.extras.count == 5 && odd.count == 7 && odd.props.count == 4 && odd.say.count == 90)
    #expect(odd.acts == [.walkIn, .dance, .jump, .spin, .roar, .poof])
}

@Test func claudeCanPickABuiltInOrSavedOne() {
    #expect(Plan(reply: #"{"steps":[{"do":"scene","v":"zombies"}]}"#)?.steps == [.trick(.zombies)] && Plan(reply: #"{"steps":[{"do":"scene","v":"black hole"}]}"#)?.steps == [.trick(.blackHole)])
    #expect(Plan(reply: #"{"steps":[{"do":"scene","v":"delete everything"}]}"#) == nil)
    #expect(Plan(reply: #"{"steps":[{"do":"replay","v":"pickle party"}]}"#)?.steps == [.replay("pickle party")])
}

@Test func keepsScenesToPlayAgain() throws {
    let star = try #require(Player(body: "thing", face: "🥒"))
    var book = SceneBook()
    for i in 0..<70 { book.keep(Fresh(name: "scene \(i)", star: star)) }
    book.keep(Fresh(name: "Pickle Party", star: star, say: "One")); book.keep(Fresh(name: "pickle party", star: star, say: "Two"))
    #expect(book.scenes.count == 60 && book.named("Pickle party")?.say == "Two" && book.scenes.filter { $0.name == "pickle party" }.count == 1)
    let last = book.scenes[3]
    #expect(book.asked("Do that again", last: last) == last && book.asked("Again!", last: last) == last && book.asked("Do that again", last: nil) == nil)
    for said in ["Do the pickle party again", "Bring back the pickle", "Do the pickle one", "Show me the pickle party scene"] { #expect(book.asked(said, last: nil)?.say == "Two", "\(said)") }
    for said in ["Play pickle", "Do the washing up", "Show me the party", "Play some music again", "Order it again"] { #expect(book.asked(said, last: last) == nil, "\(said)") }

    let file = FileManager.default.temporaryDirectory.appending(path: "scenes-\(UUID()).json")
    defer { try? FileManager.default.removeItem(at: file) }
    try book.save(to: file)
    #expect(SceneBook.load(from: file) == book)
    #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
    let text = try String(contentsOf: file, encoding: .utf8)
    try text.replacing("\"scene 20\"", with: "7").write(to: file, atomically: true, encoding: .utf8)
    #expect(SceneBook.load(from: file).scenes.count == 59)
}

@Test func freshSoundsAreSafe() throws {
    for act in Act.allCases {
        let scene = Fresh(star: try #require(Player(body: "dino")), acts: [act]), wave = Soundtrack.samples(for: scene).map { Double(max(abs($0.x), abs($0.y))) }
        #expect(wave.allSatisfy { abs($0) <= 1 } && (wave.map(abs).max() ?? 0) > 0.05 && abs(wave.last ?? 1) < 0.02, "\(act)")
        #expect(Double(wave.count) / SoundSet.rate <= scene.length + 1.5, "\(act)")
    }
}
