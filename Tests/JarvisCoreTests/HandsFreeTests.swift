import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Stop the music.", Command.pause),
    ("Stop Spotify", .pause),
    ("Stop playing.", .pause),
    ("Mute", .mute),
    ("Unmute.", .unmute),
    ("New tab", .press(.newTab)),
    ("Open a new tab.", .press(.newTab)),
    ("Close this tab", .press(.closeTab)),
    ("Close the window.", .press(.closeWindow)),
    ("Go back.", .press(.back)),
    ("Refresh the page", .press(.refresh)),
    ("Scroll down.", .scroll(1)),
    ("Copy that", .press(.copy)),
    ("Undo.", .press(.undo)),
    ("Press enter", .press(.enter)),
    ("Take a screenshot.", .press(.screenshot)),
    ("Lock my laptop", .press(.lock)),
    ("Type Hello Sam, how are you?", .type("Hello Sam, how are you?")),
    ("Open my emails.", .open("emails")),
    ("Check my email", .open("emails")),
    ("Close this.", .press(.closeTab)),
    ("type", .unknown("type")),
])
func parsesHandsFree(transcript: String, expected: Command) {
    #expect(parse(transcript) == expected)
}

@Test(arguments: [
    ("Type Hello Sam, then press enter.", [Command.type("Hello Sam"), .press(.enter)]),
    ("Type stop and open the door", [.type("stop and open the door")]),
    ("Open Brave, open a new tab and search for shoes", [.open("brave"), .press(.newTab), .search("shoes", youtube: false)]),
    ("Pause and open my emails", [.pause, .open("emails")]),
] as [(String, [Command])])
func parsesHandsFreeSteps(transcript: String, expected: [Command]) {
    #expect(parseSteps(transcript) == expected)
}

@Test func emailMeansGmail() {
    #expect(siteURL("emails")?.absoluteString == "https://mail.google.com")
}
