import Testing
@testable import JarvisCore

// Phrases marked M are from Amazon's MASSIVE dataset (CC BY 4.0).
@Test(arguments: [
    ("Put on some Led Zeppelin.", Command.play("led zeppelin")),                       // M
    ("I want to hear Purple Haze.", .play("purple haze")),                             // M
    ("Could you please play the song from the artist Madonna?", .play("madonna")),     // M
    ("Play me a song by Van Halen.", .play("van halen")),                              // M
    ("I would like to hear jazz music.", .play("jazz music")),                         // M
    ("Play some music.", .resume), ("Play Spotify.", .resume), ("Play random music", .resume),
    ("Can you turn up your volume?", .volumeUp), ("Raise volume", .volumeUp),          // M
    ("Lower the speaker volume.", .volumeDown), ("Please lower music volume", .volumeDown), // M
    ("Change volume to thirty five percent.", .volume(35)),                            // M
    ("Brightness fifty", .system(.brightness(50))),
    ("Turn off the sound.", .mute), ("Mute the speakers", .mute), ("Turn the sound back on", .unmute), // M
    ("Check for new emails.", .open("emails")), ("Do I have any new emails?", .open("emails")), // M
    ("Check my inbox", .open("emails")), ("Show me my recent emails", .open("emails")),
    ("Switch to Brave.", .open("brave")), ("Bring up Notion", .open("notion")), ("Show me my downloads", .open("downloads")),
    ("Can you open WhatsApp for me?", .open("whatsapp")), ("Turn on the VPN.", .open("vpn")), ("Connect to my VPN", .open("vpn")),
    ("Play Thirty Five.", .play("thirty five")),
] as [(String, Command)])
func parsesRealPhrasing(transcript: String, expected: Command) {
    #expect(parseSteps(transcript) == [expected])
}

@Test(arguments: [
    ("Compose a new email to Ray.", Command.email(to: "Ray", message: "")),            // M
    ("Send an email to Rohit saying I am busy tomorrow", .email(to: "Rohit", message: "I am busy tomorrow")), // M
    ("Email Alice to let her know we are on the way", .email(to: "Alice", message: "we are on the way")),     // M
    ("I want to send an email to my boss", .email(to: "boss", message: "")),
    ("Send email to Sally regarding tomorrow's meeting.", .email(to: "Sally", message: "regarding tomorrow's meeting.")), // M
] as [(String, Command)])
func parsesRealEmails(transcript: String, expected: Command) {
    #expect(parseSteps(transcript) == [expected])
}

@Test func namesMatchHoweverTheyAreWritten() {
    let apps = ["ProtonVPN", "VPN Super", "WhatsApp", "Roblox", "Photos", "Steam"]
    #expect(allMatches("vpn", in: apps) == ["ProtonVPN", "VPN Super"])
    #expect(allMatches("proton vpn", in: apps) == ["ProtonVPN"])
    #expect(allMatches("row blocks", in: apps) == [])
    #expect(closestMatch("robloks", in: apps) == "Roblox")
    #expect(closestMatch("photoshop", in: apps) == nil)
    #expect(closestMatch("team", in: apps) == nil)
}

@Test func findsAppNamesInUnknownWords() {
    let apps = ["VPN Super", "Discord", "Microsoft Word"]
    #expect(nameToOpen("openvpn", in: apps) == "vpn")
    #expect(nameToOpen("discord", in: apps) == "discord")
    #expect(nameToOpen("delete my files", in: apps) == nil)
    #expect(nameToOpen("what is a word for happy", in: apps) == nil)
}
