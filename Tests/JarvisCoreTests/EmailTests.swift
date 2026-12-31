import Foundation
import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Email Sam saying I'll be late.", Command.email(to: "Sam", message: "I'll be late.")),
    ("Send an email to Sam Jones, saying I'll be late", .email(to: "Sam Jones", message: "I'll be late")),
    ("Write an email to mum about Sunday lunch.", .email(to: "mum", message: "about Sunday lunch.")),
    ("Email Sam and tell him the meeting moved to 3.", .email(to: "Sam", message: "the meeting moved to 3.")),
    ("Please email Sam.", .email(to: "Sam", message: "")),
    ("Open my emails", .open("emails")),
    ("Email", .unknown("email")),
] as [(String, Command)])
func parsesEmails(transcript: String, expected: Command) {
    #expect(parse(transcript) == expected)
}

@Test func nothingAfterAnEmailRunsAsACommand() {
    #expect(parseSteps("Email Sam saying hello, then click send.")
        == [.email(to: "Sam", message: "hello, then click send.")])
}
@Test func otherStepsCanComeFirst() {
    #expect(parseSteps("Pause and email Sam saying hi") == [.pause, .email(to: "Sam", message: "hi")])
}

@Test func findsAddresses() {
    let contacts = ["Sam Jones": "sam@example.com", "Mum": "mum@example.com"]
    #expect(emailAddress(for: "sam", in: contacts) == "sam@example.com")
    #expect(emailAddress(for: "mum", in: contacts) == "mum@example.com")
    #expect(emailAddress(for: "alex@example.org", in: contacts) == "alex@example.org")
    #expect(emailAddress(for: "Alex", in: contacts) == nil)
}

@Test func buildsGmailDraft() {
    let url = gmailDraftURL(to: "sam@example.com", subject: "Late & sorry", body: "Hi Sam,\n\nBye").absoluteString
    #expect(url == "https://mail.google.com/mail/?view=cm&fs=1&to=sam%40example.com&su=Late%20%26%20sorry&body=Hi%20Sam%2C%0A%0ABye")
}

@Test func guessesNeverStartEmails() {
    #expect(checkGuess(["email Sam saying hi"]) == .suggest("email Sam saying hi"))
}

@Test func readsContactsFromSettings() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    try Data(#"{"contacts":{"Sam":"sam@example.com"}}"#.utf8).write(to: url)
    #expect(Config.load(from: url).contacts == ["Sam": "sam@example.com"])
}

@Test func greetsPeopleNaturally() {
    #expect(greeting(for: "sam jones") == "Hi Sam,")
    #expect(greeting(for: "Dr Patel") == "Hi Dr Patel,")
    #expect(greeting(for: "mrs. smith") == "Hi Mrs. Smith,")
    #expect(greeting(for: "alex@example.org") == "Hi,")
}
