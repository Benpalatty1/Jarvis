import Foundation

/// What to look up, if these words might belong to whatever the user was just doing. Nil when they clearly don't:
/// another kind of command, a search that names Google, or talk that isn't meant for Jarvis.
public func followUpQuery(_ transcript: String) -> String? {
    if transcript.lowercased().contains(#/\b(google|the web|online|the internet)\b/#) { return nil }
    if isQuestion(transcript) { return nil }
    let steps = parseSteps(transcript)
    guard steps.count == 1 else { return nil }
    switch steps[0] {
    case .search(let query, false): return query
    case .unknown(let words):
        let sentences = transcript.split { ".!?".contains($0) }.filter { $0.contains(where: \.isLetter) }
        return sentences.count == 1 && words.split(separator: " ").count <= 7 ? words : nil
    default: return nil
    }
}

/// "Avengers tickets on Vue": the last part may be where to look, or may not ("things to do on Saturday").
public func possiblePlace(in query: String) -> (query: String, place: String)? {
    guard let match = query.wholeMatch(of: #/(.+) (?:on|at|from) (?:the )?(.+)/#) else { return nil }
    return (String(match.1), String(match.2))
}

/// The film or show in "Avengers Doomsday tickets". Sites list those by name, without the word "tickets".
public func subject(ofTicketSearch query: String) -> String? {
    let extra: Set<String> = ["ticket", "tickets", "showing", "showings", "showtimes", "times", "book", "booking"]
    let words = query.lowercased().split(separator: " ").map(String.init)
    guard words.contains(where: extra.contains) else { return nil }
    let rest = words.filter { !extra.contains($0) && !["for", "to", "see", "some"].contains($0) }
    return rest.isEmpty ? nil : rest.joined(separator: " ")
}

/// A general question, which belongs on Google whatever is on screen.
func isQuestion(_ text: String) -> Bool {
    let text = text.lowercased()
    let count = text.split(separator: " ").count
    // "Do not talk" is an order, and Google can't see the user's email.
    if text.contains(#/^\W*do not\b|\b(e-?mails?|inbox|mailbox|mail|my messages|new messages)\b/#) { return false }
    return (3...20).contains(count)
        && text.contains(#/^\W*(how|what|what's|whats|why|when|when's|where|where's|who|who's|which|is|are|does|do|did|should|will|tell me|(the )?(best|cheapest|easiest|fastest|quickest) (way|ways|place|places|time))\b/#)
}

/// YouTube only carries on when it was asked for by name, because videos turn up for any search.
public func mayFollowUp(on host: String, after request: String) -> Bool {
    !host.contains("youtube.") || request.lowercased().contains("youtube")
}
