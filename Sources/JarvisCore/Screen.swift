import CoreGraphics
import Foundation

/// Something readable on screen. `box` measures from the top left.
public struct ScreenItem: Equatable, Sendable {
    public var text: String
    public var box: CGRect
    public init(text: String, box: CGRect) {
        self.text = text
        self.box = box
    }
}

/// Joins text sitting directly under other text, so a chat's name and last message become "Tom / hi".
public func groupLines(_ lines: [ScreenItem]) -> [ScreenItem] {
    var groups: [ScreenItem] = [], bottoms: [CGRect] = []
    for line in lines.sorted(by: { ($0.box.minY, $0.box.minX) < ($1.box.minY, $1.box.minX) }) {
        let above = bottoms.lastIndex {
            abs($0.minX - line.box.minX) < line.box.height && line.box.minY > $0.midY
                && line.box.minY - $0.maxY < line.box.height
        }
        if let above {
            groups[above].text += " / " + line.text
            groups[above].box = groups[above].box.union(line.box)
            bottoms[above] = line.box
        } else {
            groups.append(line)
            bottoms.append(line.box)
        }
    }
    return groups
}

/// A numbered list for the model, stopping before it exceeds `limit` characters.
public func describe(_ items: [ScreenItem], width: CGFloat, limit: Int) -> String {
    var result = ""
    for (index, item) in items.enumerated() {
        let side = item.box.midX < width / 3 ? "left" : item.box.midX > width * 2 / 3 ? "right" : "middle"
        let line = "\(index + 1). [\(side)] \(item.text.prefix(100))"
        if result.count + line.count + 1 > limit { break }
        result += (result.isEmpty ? "" : "\n") + line
    }
    return result
}

/// An item that says exactly what the user said.
public func exactItem(_ spoken: String, in items: [ScreenItem]) -> ScreenItem? {
    func key(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }
    return items.first { !key(spoken).isEmpty && key($0.text) == key(spoken) }
}

/// Short labels that send, spend, remove or start something. Never clicked on a guess.
public func isRiskyButton(_ label: String) -> Bool {
    let risky: Set<String> = ["send", "delete", "remove", "buy", "pay", "order", "purchase", "checkout", "confirm", "submit",
                              "post", "publish", "call", "unsubscribe", "subscribe", "transfer", "block", "erase", "leave",
                              "accept", "agree", "allow", "share", "reply", "discard", "reset", "uninstall", "install"]
    let words = label.lowercased().split { !$0.isLetter }.map(String.init)
    return words.count <= 4 && words.contains(where: risky.contains)
}

/// "First link" or "third chat": something picked by where it comes in a list.
public struct Position: Equatable, Sendable {
    public enum Kind: Sendable { case result, chat }
    public var index: Int
    public var kind: Kind
    public var wantsVideo = false
    public var wantsListing = false
    public init(index: Int, kind: Kind) {
        self.index = index
        self.kind = kind
    }

    public init?(_ spoken: String) {
        let order = ["first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
        let numbers = ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th", "9th", "10th"]
        let words = spoken.lowercased().split(separator: " ").map(String.init)
        guard let word = words.first, let index = order.firstIndex(of: word) ?? numbers.firstIndex(of: word) else { return nil }
        let results: Set<String> = ["link", "result", "one", "video", "item", "car", "listing", "page", "website", "site", "advert", "article", "recipe"]
        // "Chart" is how "chat" is often heard.
        let chats: Set<String> = ["chat", "chart", "conversation", "person", "message"]
        guard words.count <= 3, let noun = words.dropFirst().last else { return nil }
        if results.contains(noun) { self.init(index: index, kind: .result) }
        else if chats.contains(noun) { self.init(index: index, kind: .chat) }
        else { return nil }
        wantsVideo = noun == "video"
        wantsListing = ["car", "item", "listing", "advert"].contains(noun)
    }
}

/// Chats are the title-and-message pairs down the left side.
public func nthChat(_ index: Int, in items: [ScreenItem], width: CGFloat) -> ScreenItem? {
    let chats = items.filter { $0.text.contains(" / ") && $0.box.minX < width * 0.35 }.sorted { $0.box.minY < $1.box.minY }
    return chats.indices.contains(index) ? chats[index] : nil
}

public func withoutTimes(_ items: [ScreenItem]) -> [ScreenItem] {
    items.filter { $0.text.wholeMatch(of: #/\d{1,2}[:.]\d\d( ?[ap]m)?|yesterday|today/#.ignoresCase()) == nil }
}

/// The speech model now and then writes English in Russian letters.
public func isWrongAlphabet(_ text: String) -> Bool {
    let letters = text.unicodeScalars.filter(\.properties.isAlphabetic)
    return !letters.isEmpty && letters.filter { $0.value > 0x24F }.count * 2 > letters.count
}

/// Picks out a page's listings: the biggest set of links that differ only by an id, like /car-details/2026110.
public func listingIndexes(_ links: [URL]) -> [Int] {
    var groups: [String: [Int]] = [:], seen: Set<String> = []
    for (index, link) in links.enumerated() where link.lastPathComponent.filter(\.isNumber).count >= 4 {
        guard seen.insert((link.host() ?? "") + link.path()).inserted else { continue }
        groups[(link.host() ?? "") + link.deletingLastPathComponent().path(), default: []].append(index)
    }
    let best = groups.values.max { ($0.count, $1[0]) < ($1.count, $0[0]) } ?? []
    return best.count >= 3 ? best : []
}

public func isVideo(_ link: URL) -> Bool {
    link.path().contains("/watch") || link.path().contains("/video")
}

/// A page showing a choice about cookies, which only the user should make.
public func isConsentWall(_ labels: [String]) -> Bool {
    let labels = labels.map { $0.lowercased() }
    return labels.contains { $0.contains(#/^(accept|allow|agree)( to)? (all|cookies|and|&)|^i (accept|agree)|accept (all )?cookies/#) }
        && labels.contains { $0.contains(#/^(reject|decline|manage|cookie|only|necessary|more options|customi[sz]e|settings)|privacy policy/#) }
}

public struct PageLink: Sendable {
    var text: String, host: String, isHome: Bool
    /// The title and address run together, so "auto trader" matches "Autotrader".
    public init(_ label: String, _ host: String, isHome: Bool = false) {
        func plain(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }
        text = plain(label + host)
        self.host = plain(host)
        self.isHome = isHome
    }
}

private func searchWords(_ query: String) -> [String] {
    let small: Set<String> = ["the", "and", "for", "a", "an", "of", "in", "on", "to", "my", "uk"]
    return query.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init).filter { !small.contains($0) }
        .map { $0.count > 3 && $0.hasSuffix("s") && !$0.hasSuffix("ss") ? String($0.dropLast()) : $0 }  // "cinemas" finds "cinema"
}

/// With `strict`, only a match will do, because the page may still be loading.
/// The nth result, counting those that match the search first, so an advert for something else isn't "the first link".
public func resultIndex(_ index: Int, for query: String?, in results: [PageLink], strict: Bool = false) -> Int? {
    let wanted = query.map(searchWords) ?? []
    // "Go into the site" means its front page, not an advert for one of its other pages.
    if index == 0, !wanted.isEmpty,
       let home = results.firstIndex(where: { result in result.isHome && wanted.allSatisfy { result.host.contains($0) } })
           // Vue's address is myvue.com, so also accept the front page of whichever site matches first.
           ?? results.first(where: { result in wanted.allSatisfy { result.text.contains($0) } }).flatMap({ match in
               results.firstIndex { $0.isHome && $0.host == match.host && !match.host.isEmpty }
           }) { return home }
    let matching = wanted.isEmpty ? [] : results.indices.filter { index in wanted.allSatisfy { results[index].text.contains($0) } }
    if strict, !wanted.isEmpty, matching.count <= index { return nil }
    // One or two headings that don't match are more likely a footer than results.
    if !wanted.isEmpty, matching.isEmpty, results.count < 3 { return nil }
    let choices = matching.count > index ? matching : Array(results.indices)
    return choices.indices.contains(index) ? choices[index] : nil
}

/// Links that mention any word searched for, on pages whose results aren't marked as headings.
public func matchingLinks(_ query: String, in links: [PageLink]) -> [Int] {
    let wanted = searchWords(query).filter { $0.count > 3 }
    return links.indices.filter { index in wanted.contains { links[index].text.contains($0) } }
}

/// Whether a box searches the whole site, rather than finding a place or signing up.
public func isSiteSearchBox(_ label: String) -> Bool {
    label.lowercased().contains(#/search|find|looking for/#) && !isOtherBox(label)
}

private func isOtherBox(_ label: String) -> Bool {
    label.lowercased().contains(#/post ?code|town|location|near|city|address|email/#)
}

/// The box to search with: one that says so, or the only box on a page with a search button.
public func searchBoxIndex(_ labels: [String], hasSearchButton: Bool) -> Int? {
    if let index = labels.firstIndex(where: isSiteSearchBox) { return index }
    return hasSearchButton && labels.count == 1 && !isOtherBox(labels[0]) ? 0 : nil
}

/// A button or link that brings up a site's search box.
public func opensSearch(_ label: String) -> Bool {
    label.lowercased().trimmingCharacters(in: .whitespaces)
        .wholeMatch(of: #/((open|show|toggle|site|expand) )?(the )?search( (the )?(menu|bar|box|site|website|button|icon|panel|form|dialog|overlay))?/#) != nil
}

/// What Google thinks was meant: "view cinemas" is often heard for "Vue Cinemas".
public func correctedSpelling(_ heading: String) -> String? {
    heading.wholeMatch(of: #/(?:Did you mean|Showing results for|Including results for):?\s+(.+)/#.ignoresCase()).map { String($0.1) }
}

/// Maps, reviews and further searches, rather than a site that was found.
public func isGooglesOwn(_ link: URL) -> Bool {
    link.host()?.contains(#/(^|\.)google\.[a-z.]+$/#) == true
}
