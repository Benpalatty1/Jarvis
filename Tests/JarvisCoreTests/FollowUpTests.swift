import Foundation
import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Can you try and find me Avengers Doomsday tickets on the View Cinemas app?", [Command.searchSite("avengers doomsday tickets", site: "view cinemas")]),
    ("Look for Avengers Doomsday tickets on the Vue website", [.searchSite("avengers doomsday tickets", site: "vue")]),
    ("Go to Vue Cinemas and find Avengers Doomsday tickets", [.open("vue cinemas"), .search("avengers doomsday tickets", youtube: false)]),
    ("Play peaceful music on YouTube", [.search("peaceful music", youtube: true), .click("first video")]),
    ("Play headlines on Spotify", [.play("headlines")]),
] as [(String, [Command])])
func parsesNamedPlaces(transcript: String, expected: [Command]) {
    #expect(parseSteps(transcript) == expected)
}

@Test(arguments: [
    ("Avengers Doomsday tickets", "avengers doomsday tickets"),
    ("Search for the gaming lemon", "the gaming lemon"),
    ("Can you find me a desk lamp?", "desk lamp"),
    ("Search Google for lamps", nil), ("Search the web for lamps", nil), ("Search for lamps on Google", nil),
    ("Open YouTube", nil), ("Pause", nil),
    ("Actually, Lucille will love that. She loves birds. Hey, what's up, guys?", nil),
    ("This is me two years ago getting ready to do a trip", nil),
] as [(String, String?)])
func picksOutPossibleFollowUps(transcript: String, query: String?) {
    #expect(followUpQuery(transcript) == query)
}

@Test func splitsOffAPossiblePlace() {
    #expect(possiblePlace(in: "avengers doomsday tickets on vue")?.place == "vue")
    #expect(possiblePlace(in: "avengers doomsday tickets on vue")?.query == "avengers doomsday tickets")
    #expect(possiblePlace(in: "a drill from screwfix")?.place == "screwfix")
    #expect(possiblePlace(in: "cats") == nil)
}

@Test func looksPastTheWordTickets() {
    #expect(subject(ofTicketSearch: "avengers doomsday tickets") == "avengers doomsday")
    #expect(subject(ofTicketSearch: "tickets for jumanji") == "jumanji")
    #expect(subject(ofTicketSearch: "desk lamp") == nil)
    #expect(subject(ofTicketSearch: "tickets") == nil)
}

@Test func hearsZ4() {
    #expect(siteSearchURL("bmwz for 2008", site: "autotrader")?.query()?.hasPrefix("make=BMW&model=Z4") == true)
}

@Test func findsVueFromItsFrontPage() {
    let results = [PageLink("What's On at Vue Cinemas?", "www.myvue.com"),
                   PageLink("Vue | Cinema Listings and Latest Movies | Book Film Tickets", "www.myvue.com", isHome: true)]
    #expect(resultIndex(0, for: "vue cinemas", in: results) == 1)
    let trusts = [PageLink("Wildlife Trust", "wildlifetrust.org", isHome: true), PageLink("National Trust: Home", "nationaltrust.org.uk", isHome: true)]
    #expect(resultIndex(0, for: "national trust", in: trusts) == 1)
}

@Test func takesGooglesSpelling() {
    #expect(correctedSpelling("Did you mean: vue cinemas") == "vue cinemas")
    #expect(correctedSpelling("Showing results for vue cinemas") == "vue cinemas")
    #expect(correctedSpelling("Vue") == nil)
}

@Test func ignoresGooglesOwnLinks() {
    #expect(isGooglesOwn(URL(string: "https://www.google.com/maps/contrib/123")!))
    #expect(isGooglesOwn(URL(string: "https://maps.google.co.uk/x")!))
    #expect(!isGooglesOwn(URL(string: "https://www.myvue.com/")!))
}

@Test(arguments: ["How do I make money currently?", "The best way to make money", "What time does Tesco close", "Why is the sky blue?"])
func questionsGoToGoogle(transcript: String) {
    let words = transcript.lowercased().trimmingCharacters(in: .punctuationCharacters)
    #expect(parseSteps(transcript) == [.search(words, youtube: false)])
    #expect(followUpQuery(transcript) == nil)
}

@Test func questionsInsideOtherCommandsStayPut() {
    #expect(parseSteps("Click hello, how are you?") == [.click("hello how are you")])
    #expect(parseSteps("Search YouTube for how to make money") == [.search("how to make money", youtube: true)])
    #expect(parseSteps("What") == [.unknown("what")])
    #expect(parseSteps("Do I have any new emails?") == [.open("emails")])
    #expect(parseSteps("Open Chrome, then how do I make money") == [.open("chrome"), .search("how do i make money", youtube: false)])
}

@Test func youTubeOnlyCarriesOnWhenItWasNamed() {
    #expect(mayFollowUp(on: "www.youtube.com", after: "Open YouTube"))
    #expect(!mayFollowUp(on: "www.youtube.com", after: "Click the second link"))
    #expect(mayFollowUp(on: "www.myvue.com", after: "Click the first link"))
}

@Test(arguments: ["Do not talk", "Don't speak today", "What new emails do I have", "Is there anything new in my mailbox", "Tell me if I have any new messages", "Shut down the sound", "Shut down the laptop"])
func notQuestionsForGoogle(transcript: String) {
    // Left for the on-device model to work out.
    guard case .unknown = parse(transcript) else { Issue.record("\(parse(transcript))"); return }
}
