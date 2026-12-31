import Foundation

/// Looks the name up in the user's contacts, or accepts an address said outright.
public func emailAddress(for name: String, in contacts: [String: String]) -> String? {
    if name.wholeMatch(of: #/[^\s@]+@[^\s@]+\.[^\s@]+/#) != nil { return name.lowercased() }
    return bestMatch(name, in: contacts.keys.sorted()).flatMap { contacts[$0] }
}

/// Opens Gmail's compose window with everything filled in. It cannot send.
public func gmailDraftURL(to address: String, subject: String, body: String) -> URL {
    URL(string: "https://mail.google.com/mail/?"
        + formEncoded(["view": "cm", "fs": "1", "to": address, "su": subject, "body": body]))!
}

public func greeting(for name: String) -> String {
    if name.contains("@") { return "Hi," }
    let titles: Set<String> = ["dr", "mr", "mrs", "ms", "miss", "prof", "professor", "sir"]
    let words = name.split(separator: " ").map(String.init)
    let hasTitle = words.first.map { titles.contains($0.lowercased().filter(\.isLetter)) } ?? false
    return "Hi \((hasTitle ? words : Array(words.prefix(1))).joined(separator: " ").capitalized),"
}
