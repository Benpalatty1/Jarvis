import Foundation

/// "ProtonVPN" and "WhatsApp" count as two words each.
private func words(_ text: String) -> [String] {
    text.replacing(#/([a-z])([A-Z])/#) { "\($0.1) \($0.2)" }.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
}

/// The exact match if there is one (ignoring case, spaces and punctuation), otherwise every name containing the words.
public func allMatches(_ spoken: String, in names: [String]) -> [String] {
    let wanted = words(spoken)
    guard !wanted.isEmpty else { return [] }
    if let exact = names.first(where: { words($0).joined() == wanted.joined() }) { return [exact] }
    let phrase = " " + wanted.joined(separator: " ") + " "
    return names.filter { (" " + words($0).joined(separator: " ") + " ").contains(phrase) }
}

public func bestMatch(_ spoken: String, in names: [String]) -> String? {
    allMatches(spoken, in: names).min { $0.count < $1.count }
}

/// Forgives a slightly misheard name: about one wrong letter in every four.
public func closestMatch(_ spoken: String, in names: [String]) -> String? {
    let wanted = Array(words(spoken).joined())
    guard wanted.count >= 5 else { return nil }
    return names.map { ($0, distance(wanted, Array(words($0).joined()))) }
        .filter { $0.1 <= (wanted.count + 1) / 4 }
        .min { $0.1 < $1.1 }?.0
}

private func distance(_ a: [Character], _ b: [Character]) -> Int {
    var row = Array(0...b.count)
    for i in a.indices {
        var diagonal = row[0]
        row[0] = i + 1
        for j in b.indices {
            let substituted = diagonal + (a[i] == b[j] ? 0 : 1)
            diagonal = row[j + 1]
            row[j + 1] = min(substituted, diagonal + 1, row[j] + 1)
        }
    }
    return row[b.count]
}

/// For words that aren't a command: "openvpn" run together, or just "Discord".
public func nameToOpen(_ text: String, in names: [String]) -> String? {
    let candidates = text.hasPrefix("open") ? [String(text.dropFirst("open".count)), text] : [text]
    return candidates.first { !allMatches($0, in: names).isEmpty || siteURL($0) != nil }
}

public func websiteURL(_ spoken: String) -> URL? {
    let pattern = #/([a-z0-9-]+\.)+[a-z]{2,}(/[a-z0-9/._-]*)?/#
    let text = spoken.lowercased()
    guard text.wholeMatch(of: pattern) != nil else { return nil }
    return URL(string: "https://" + text)
}

private let sites = [
    "youtube": "www.youtube.com", "google": "www.google.com", "gmail": "mail.google.com",
    "email": "mail.google.com", "emails": "mail.google.com", "inbox": "mail.google.com",
    "googledocs": "docs.google.com", "googledrive": "drive.google.com", "googlemaps": "maps.google.com",
    "googlecalendar": "calendar.google.com", "netflix": "www.netflix.com", "reddit": "www.reddit.com",
    "instagram": "www.instagram.com", "facebook": "www.facebook.com", "tiktok": "www.tiktok.com",
    "twitter": "x.com", "x": "x.com", "linkedin": "www.linkedin.com", "github": "github.com",
    "amazon": "www.amazon.co.uk", "ebay": "www.ebay.co.uk", "autotrader": "www.autotrader.co.uk",
    "gumtree": "www.gumtree.com", "vinted": "www.vinted.co.uk", "johnlewis": "www.johnlewis.com", "rightmove": "www.rightmove.co.uk", "imdb": "www.imdb.com", "wikipedia": "www.wikipedia.org",
    "twitch": "www.twitch.tv", "chatgpt": "chatgpt.com", "claude": "claude.ai", "bbc": "www.bbc.co.uk",
    "bbcnews": "www.bbc.co.uk/news", "outlook": "outlook.live.com", "disneyplus": "www.disneyplus.com",
]

/// A web address, or a well-known site by name.
public func siteURL(_ spoken: String) -> URL? {
    websiteURL(spoken) ?? sites[words(spoken).joined()].flatMap { URL(string: "https://" + $0) }
}

public func webSearchURL(_ query: String, youtube: Bool) -> URL {
    URL(string: youtube ? "https://www.youtube.com/results?" + formEncoded(["search_query": query])
                        : "https://www.google.com/search?" + formEncoded(["q": query]))!
}

/// Splits "youtube in brave" into the site and the installed browser it names.
public func splitBrowser(_ spoken: String, browsers: [String]) -> (target: String, browser: String)? {
    for joiner in [" in ", " on ", " using ", " with "] {
        guard let gap = spoken.range(of: joiner, options: .backwards),
              let browser = bestMatch(String(spoken[gap.upperBound...]), in: browsers) else { continue }
        return (String(spoken[..<gap.lowerBound]), browser)
    }
    return nil
}
