import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Open Brave browser and open YouTube.", [Command.open("brave browser"), .open("youtube")]),
    ("Open Brave and YouTube.", [.open("brave"), .open("youtube")]),
    ("Open Brave, then open YouTube, then volume 50%.", [.open("brave"), .open("youtube"), .volume(50)]),
    ("Open Brave browser. Open Gmail.", [.open("brave browser"), .open("gmail")]),
    ("Play Headlines by Drake and set the volume to 40.", [.play("headlines by drake"), .volume(40)]),
    ("Play rock and roll", [.play("rock and roll")]),
    ("Play Hit and Run", [.play("hit and run")]),
    ("Play Mr. Brightside.", [.play("mr. brightside")]),
    ("Search for salt and open fires", [.search("salt and open fires", youtube: false)]),
    ("Volume, 50%.", [.volume(50)]),
    ("Please, open safari.", [.open("safari")]),
    ("Open notes, please.", [.open("notes")]),
    ("Hey Jarvis, pause.", [.pause]),
    ("delete my files and my photos", [.unknown("delete my files and my photos")]),
    ("...", []),
] as [(String, [Command])])
func parsesSteps(transcript: String, expected: [Command]) {
    #expect(parseSteps(transcript) == expected)
}

@Test(arguments: [
    ("Search for cheap flights.", Command.search("cheap flights", youtube: false)),
    ("Google the weather", .search("the weather", youtube: false)),
    ("Search YouTube for lo-fi beats", .search("lo-fi beats", youtube: true)),
    ("Search lo-fi beats on YouTube.", .search("lo-fi beats", youtube: true)),
    ("Open Google", .open("google")),
    ("Go to Reddit", .open("reddit")),
    ("Open the Notes app", .open("notes app")),
    ("OpenYouTube.", .open("youtube")),
    ("Close Safari", .quit("safari")),
    ("Quit Spotify.", .quit("spotify")),
])
func parsesNewCommands(transcript: String, expected: Command) {
    #expect(parse(transcript) == expected)
}

@Test func findsSitesByName() {
    #expect(siteURL("YouTube")?.absoluteString == "https://www.youtube.com")
    #expect(siteURL("you tube")?.absoluteString == "https://www.youtube.com")
    #expect(siteURL("bbc.co.uk")?.absoluteString == "https://bbc.co.uk")
    #expect(siteURL("my essay") == nil)
}

@Test func buildsSearchAddresses() {
    #expect(webSearchURL("rock & roll", youtube: false).absoluteString == "https://www.google.com/search?q=rock%20%26%20roll")
    #expect(webSearchURL("lofi", youtube: true).absoluteString == "https://www.youtube.com/results?search_query=lofi")
}

@Test func splitsOffBrowserName() {
    let browsers = ["Brave Browser", "Safari", "Google Chrome"]
    #expect(splitBrowser("youtube in brave", browsers: browsers)! == ("youtube", "Brave Browser"))
    #expect(splitBrowser("youtube on google chrome", browsers: browsers)! == ("youtube", "Google Chrome"))
    #expect(splitBrowser("notes in french", browsers: browsers) == nil)
    #expect(splitBrowser("youtube", browsers: browsers) == nil)
}
