import Foundation
import Testing
@testable import JarvisCore

@Test(arguments: [
    ("spotify", ["Spotify", "Safari"], "Spotify"),
    ("chrome", ["Google Chrome"], "Google Chrome"),
    ("word", ["Microsoft Word", "WhatsApp"], "Microsoft Word"),
    ("whats app", ["WhatsApp"], "WhatsApp"),
    ("notes", ["Voice Notes", "Notes"], "Notes"),
    ("photoshop", ["Photos"], nil),
    ("", ["Photos"], nil),
] as [(String, [String], String?)])
func matchesNames(spoken: String, names: [String], expected: String?) {
    #expect(bestMatch(spoken, in: names) == expected)
}

@Test func recognisesWebsites() {
    #expect(websiteURL("youtube.com")?.absoluteString == "https://youtube.com")
    #expect(websiteURL("bbc.co.uk/news")?.absoluteString == "https://bbc.co.uk/news")
    #expect(websiteURL("notion") == nil)
    #expect(websiteURL("my essay.docx file") == nil)
    #expect(websiteURL("file:///etc.x") == nil)
}

@Test func missingConfigAllowsNoShortcuts() {
    let config = Config.load(from: URL(fileURLWithPath: "/nonexistent"))
    #expect(config.shortcutAllowList.isEmpty)
    #expect(config.spotifyClientID == nil)
}

@Test func configToleratesMissingKeys() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    try Data(#"{"shortcutAllowList":["Start Pomodoro"]}"#.utf8).write(to: url)
    #expect(Config.load(from: url).shortcutAllowList == ["Start Pomodoro"])
    try Data(#"{"spotifyClientID":" "}"#.utf8).write(to: url)
    #expect(Config.load(from: url).spotifyClientID == nil)
}
