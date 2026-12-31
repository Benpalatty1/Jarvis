import Foundation
import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Undo that.", PersonalRequest.undo), ("Put it back.", .undo), ("Jarvis, change it back please", .undo), ("undo what you just did", .undo),
    ("Remember that my postcode is B1 1AA.", .remember("my postcode is B1 1AA")), ("Remember my favourite cinema is Vue.", .remember("my favourite cinema is Vue")),
    ("Please remember I use Brave.", .remember("I use Brave")),
    ("What do you know about me?", .recall), ("What do you remember about me", .recall), ("What are my shortcuts?", .listRoutines),
    ("Forget my postcode.", .forget("my postcode")), ("Forget the work mode shortcut", .forget("work mode")), ("Delete the work mode shortcut.", .forget("work mode")),
    ("Turn your voice off.", .voice(false)), ("Stop talking", .voice(false)), ("Talk to me", .voice(true)), ("Turn your voice on", .voice(true)),
] as [(String, PersonalRequest)])
func understandsPersonalRequests(said: String, meant: PersonalRequest) { #expect(parsePersonal(said) == meant) }

@Test(arguments: [
    ("When I say work mode, open Gmail and Spotify and turn the volume to 20.", "work mode", "open Gmail and Spotify and turn the volume to 20"),
    ("Whenever I say \"movie time\", turn on dark mode, then brightness 40", "movie time", "turn on dark mode, then brightness 40"),
    ("When I say work mode open Gmail", "work mode", "open Gmail"),
    ("Jarvis, when I say good night, I want you to mute and turn off Bluetooth.", "good night", "mute and turn off Bluetooth"),
])
func learnsShortcuts(said: String, name: String, actions: String) { #expect(parsePersonal(said) == .teach(name, actions)) }

@Test(arguments: ["undo", "remember to buy milk", "do you remember that film with the boat", "when does Vue open", "forget it", "open Gmail", "turn the volume off",
                  "what is the weather", "when I say hello", "delete the first email"])
func leavesOtherRequestsAlone(said: String) { #expect(parsePersonal(said) == nil) }

@Test(arguments: ["Remember my password is hunter2", "remember that my card number is 4111 1111 1111 1111", "Remember my PIN is 1234", "remember my bank account is 12345678"])
func refusesToRememberSecrets(said: String) { #expect(parsePersonal(said) == .secret) }

@Test func findsAShortcutByName() {
    let mine = [Routine(name: "Work mode", actions: "open gmail"), Routine(name: "Good night", actions: "mute")]
    #expect(routine(for: "Work mode.", in: mine)?.actions == "open gmail")
    #expect(routine(for: "Jarvis, start work mode please", in: mine)?.actions == "open gmail")
    #expect(routine(for: "Goodnight!", in: mine)?.actions == "mute")
    #expect(routine(for: "how does work mode work", in: mine) == nil)
    #expect(routine(for: "mode", in: mine) == nil)
}

@Test func findsWhatToForget() {
    let facts = ["my postcode is B1 1AA", "my favourite cinema is Vue"]
    #expect(factIndex(about: "my postcode", in: facts) == 0)
    #expect(factIndex(about: "my favourite cinema", in: facts) == 1)
    #expect(factIndex(about: "my", in: facts) == nil)
    #expect(factIndex(about: "my dentist", in: facts) == nil)
}

@Test func aNewFactReplacesTheOldOne() {
    #expect(adding("my postcode is M1 2AB", to: ["my postcode is B1 1AA", "I use Brave"]) == ["I use Brave", "my postcode is M1 2AB"])
    #expect(adding("my sister is Priya", to: ["my brother is Sam"]) == ["my brother is Sam", "my sister is Priya"])
}

@Test func saysShortPlainSentences() {
    #expect(spokenVersion("Opening https://www.vue.com/film?x=1 now.") == "Opening the page now.")
    #expect(spokenVersion("") == "")
    let long = String(repeating: "This is a sentence. ", count: 40)
    #expect(spokenVersion(long).count <= 260)
    #expect(spokenVersion(long).hasSuffix("."))
}

@Test func describesWhatItIsDoing() {
    #expect(progress(.url(URL(string: "https://www.autotrader.co.uk/car-search?make=BMW")!)) == "Opening autotrader.co.uk…")
    #expect(progress(.url(URL(string: "https://www.google.com/search?q=red+shoes")!)) == "Searching for red shoes…")
    #expect(progress(.settings("wallpaper")) == "Opening wallpaper settings…")
    #expect(progress(.type("hello", into: 2)) == "Typing…")
    #expect(progress(.wait) == nil)
}

@Test func settingsSurviveSaving() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    var config = Config()
    config.memories = ["I use Brave"]
    config.routines = [Routine(name: "work mode", actions: "open gmail")]
    config.speaks = false
    config.contacts = ["sam": "sam@example.com"]
    config.spotifyClientID = "abc"
    try config.save(to: url)
    let back = Config.load(from: url)
    #expect(back.memories == config.memories && back.routines.first?.actions == "open gmail" && !back.speaks)
    #expect(back.contacts == config.contacts && back.spotifyClientID == "abc")
}

@Test func anUnreadableSettingsFileIsKept() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let copy = url.appendingPathExtension("unreadable")
    defer { for file in [url, copy] { try? FileManager.default.removeItem(at: file) } }
    try Data("{ \"contacts\": {".utf8).write(to: url)
    try Config().save(to: url)
    #expect(try String(contentsOf: copy, encoding: .utf8) == "{ \"contacts\": {")
}

@Test func oldSettingsFilesStillWork() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    try Data(#"{"shortcutAllowList":[],"spotifyClientID":"abc","contacts":{}}"#.utf8).write(to: url)
    let config = Config.load(from: url)
    #expect(config.spotifyClientID == "abc" && config.speaks && config.routines.isEmpty && config.memories.isEmpty)
}

@Test func tellsPagesApart() {
    func page(_ text: String) -> URL { URL(string: text)! }
    let blue = page("https://www.google.com/search?q=blue+shoes")
    #expect(isSamePage(page("https://www.google.com/search?q=blue+shoes&sei=abc123"), blue))
    #expect(isSamePage(page("https://www.google.com/search?q=blue%20shoes"), blue))
    #expect(!isSamePage(page("https://www.google.com/search?q=red+shoes"), blue))
    #expect(!isSamePage(page("https://www.gov.uk/"), blue))
    #expect(isSamePage(page("https://bbc.co.uk"), page("https://www.bbc.co.uk/")))
}

@Test func readsAnAddressBar() {
    #expect(addressBarURL("google.com/search?q=blue+shoes&sei=1").map { isSamePage($0, URL(string: "https://www.google.com/search?q=blue+shoes")!) } == true)
    #expect(addressBarURL("https://www.bbc.co.uk")?.host() == "www.bbc.co.uk")
    #expect(addressBarURL("blue shoes") == nil)
    #expect(addressBarURL("") == nil)
}

@Test func onlySpeaksInANaturalVoiceUnlessOneIsChosen() {
    let basic = VoiceChoice(id: "daniel", language: "en-GB", quality: 1)
    let american = VoiceChoice(id: "ava", language: "en-US", quality: 3)
    let british = VoiceChoice(id: "jamie", language: "en-GB", quality: 3)
    let enhanced = VoiceChoice(id: "kate", language: "en-GB", quality: 2)
    #expect(voiceToUse(chosen: nil, from: [basic]) == nil)
    #expect(voiceToUse(chosen: nil, from: []) == nil)
    #expect(voiceToUse(chosen: nil, from: [basic, american, enhanced, british]) == "jamie")
    #expect(voiceToUse(chosen: nil, from: [basic, enhanced]) == "kate")
    #expect(voiceToUse(chosen: "daniel", from: [basic, british]) == "daniel")
    #expect(voiceToUse(chosen: "deleted", from: [basic]) == nil)
}
