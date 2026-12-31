import Foundation

/// Something you taught Jarvis: say the name, and it does the actions.
public struct Routine: Codable, Equatable, Sendable {
    public var name: String, actions: String
    public init(name: String, actions: String) { (self.name, self.actions) = (name, actions) }
}

/// Requests about Jarvis itself. These are only ever taken from your own words, never from a web page or from Claude.
public enum PersonalRequest: Equatable, Sendable {
    case undo, teach(String, String), remember(String), secret, forget(String), recall, listRoutines, voice(Bool)
}

private let edges = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,!?…\"'“”‘’"))

/// The words without "Jarvis", "please" and the punctuation around them. Capitals are kept.
private func core(_ transcript: String) -> String {
    transcript.trimmingCharacters(in: edges)
        .replacing(#/^(?:(?:hey |ok |okay )?jarvis[,.!]? |please,? |(?:can|could|would|will) you (?:please )?)+/#.ignoresCase(), with: "")
        .replacing(#/,? please$/#.ignoresCase(), with: "")
        .trimmingCharacters(in: edges)
}

public func parsePersonal(_ transcript: String) -> PersonalRequest? {
    let text = core(transcript)

    // "When I say work mode, open Gmail": the name ends at a comma, or else at the first word that starts an action.
    let lesson = #/(?:when|whenever|if|every time) i say,? (.+?)(?:["”'’]?[,:]["”]? |["”'’]? (?=(?:open|play|turn|set|close|quit|go|start|search|type|mute|unmute|show|switch|pause|then|i want|you should|do)\b))(?:then |please |i want you to |you should |you )*(.+)/#
        .ignoresCase().dotMatchesNewlines()
    if let match = text.wholeMatch(of: lesson) {
        let name = String(match.1).trimmingCharacters(in: edges), actions = String(match.2).trimmingCharacters(in: edges)
        if name.count > 2, !actions.isEmpty { return .teach(name.lowercased(), actions) }
    }

    if let match = text.wholeMatch(of: #/remember,? (?:that )?((?:my|i|i'm|i’m|we|our|the|me)\b.+)/#.ignoresCase()) {
        let fact = String(match.1)
        return holdsSecret(fact) ? .secret : .remember(fact)
    }

    let said = text.lowercased()
    if said.wholeMatch(of: #/undo (?:that|it|what you (?:just )?did|your last (?:thing|change)|the last (?:thing|change))|(?:put|change|set|switch|turn) (?:it|that|them) back(?: (?:to )?(?:how|the way) it was)?|reverse that/#) != nil { return .undo }
    if said.wholeMatch(of: #/what (?:do|have) you (?:know|remember|remembered)(?: about me)?|what do you know about me/#) != nil { return .recall }
    if said.wholeMatch(of: #/(?:what are|list|show me|show|tell me) (?:all )?(?:my|the) (?:shortcuts|custom commands|own commands)|what shortcuts (?:do i|have i) (?:have|got|made)/#) != nil { return .listRoutines }
    if ["stop talking", "stop speaking", "don't talk", "shut up", "stop reading things out"].contains(said)
        || said.wholeMatch(of: #/(?:turn|switch) (?:off (?:your|the) voice|(?:your|the) voice off)/#) != nil { return .voice(false) }
    if ["talk to me", "speak to me", "start talking", "start speaking", "you can talk", "you can talk again"].contains(said)
        || said.wholeMatch(of: #/(?:turn|switch) (?:on (?:your|the) voice|(?:your|the) voice (?:back )?on)/#) != nil { return .voice(true) }
    if let match = said.wholeMatch(of: #/(?:forget|delete|remove) (?:the |my )?(.+?) shortcut/#) { return .forget(String(match.1)) }
    if let match = said.wholeMatch(of: #/forget (?:about )?(?!it$|that$|about it$)(.+)/#) { return .forget(String(match.1)) }
    return nil
}

/// Facts are sent to Claude with requests, so nothing that could be used to get into an account is kept.
public func holdsSecret(_ text: String) -> Bool {
    text.lowercased().contains(#/\b(passwords?|passcodes?|pin|pin number|pin code|cvv|cvc|security (code|number|question)|card number|sort code|bank account|account number|national insurance|passport number|recovery (code|phrase)|seed phrase|api key)\b/#)
        || text.filter { !$0.isWhitespace && $0 != "-" }.contains(#/\d{13,19}/#)
}

private func plainWords(_ text: String) -> [String] {
    text.lowercased().replacing(#/['’]/#, with: "").split { !$0.isLetter && !$0.isNumber }.map(String.init)
}

/// The shortcut being asked for, if the words are its name and nothing else.
public func routine(for transcript: String, in routines: [Routine]) -> Routine? {
    let said = core(transcript).lowercased()
    let trimmed = said.replacing(#/^(?:start|run|do|activate|turn on|switch to|go into|go to|time for|it's|begin) (?:my |the )?/#, with: "")
    let wanted = Set([said, trimmed].map { plainWords($0).joined() })
    return routines.first { wanted.contains(plainWords($0.name).joined()) && !plainWords($0.name).isEmpty }
}

private let small: Set<String> = ["my", "the", "a", "an", "is", "are", "i", "im", "about", "that", "me", "am", "was", "for", "to", "of", "s"]

/// Which fact "forget my postcode" means: the one holding all of its telling words.
public func factIndex(about words: String, in facts: [String]) -> Int? {
    let wanted = Set(plainWords(words)).subtracting(small)
    guard !wanted.isEmpty else { return nil }
    return facts.firstIndex { wanted.isSubset(of: plainWords($0)) }
}

/// Adds a fact. "My postcode is…" takes the place of what was there about "my postcode".
public func adding(_ fact: String, to facts: [String]) -> [String] {
    func subject(_ fact: String) -> String? { fact.lowercased().firstMatch(of: #/^(.+?) (?:is|are) /#).map { plainWords(String($0.1)).joined(separator: " ") } }
    let about = subject(fact)
    return facts.filter { $0.lowercased() != fact.lowercased() && (about == nil || subject($0) != about) } + [fact]
}

/// What to read aloud: no web addresses, and only the first few sentences.
public func spokenVersion(_ text: String) -> String {
    let plain = text.replacing(#/https?:\/\/\S+/#, with: "the page").replacing("…", with: ".")
    var result = ""
    for match in plain.matches(of: #/.+?(?:[.!?](?=\s|$)|$)/#.dotMatchesNewlines()) {
        let sentence = match.output.trimmingCharacters(in: .whitespacesAndNewlines)
        if !result.isEmpty, result.count + sentence.count > 250 { break }
        result += (result.isEmpty ? "" : " ") + sentence
    }
    guard result.count > 260 else { return result }
    return String(result.prefix(250)).split(separator: " ").dropLast().joined(separator: " ") + "."
}

/// What the bubble says while a step is happening. Nil if it's not worth mentioning.
public func progress(_ step: PlanStep) -> String? {
    func short(_ text: String) -> String { text.count > 40 ? text.prefix(38) + "…" : text }
    switch step {
    case .url(let url):
        let host = (url.host() ?? "").replacing(#/^www\./#, with: "")
        if host.hasPrefix("google."), url.path() == "/search",
           let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "q" })?.value {
            return "Searching for \(short(query.replacing("+", with: " ")))…"
        }
        return "Opening \(host)…"
    case .settings(let page): return "Opening \(page) settings…"
    case .click(_, let words): return words.isEmpty ? "Clicking…" : "Clicking \(short(words))…"
    case .doubleClick: return "Opening it…"
    case .clickAt: return "Clicking…"
    case .type: return "Typing…"
    case .set(_, let level): return "Setting it to \(Int(level))%…"
    case .menu(let path): return "Choosing \(short(path.last ?? "it"))…"
    case .command(.open(let name)): return "Opening \(short(name))…"
    case .command(.quit(let name)): return "Closing \(short(name))…"
    case .command(.play(let name)): return "Finding \(short(name))…"
    case .command, .wait, .fun, .trick, .replay: return nil
    }
}

/// Whether `now` is still the page that was opened. Sites often add their own extras to the end of an address.
public func isSamePage(_ now: URL, _ opened: URL) -> Bool {
    func host(_ url: URL) -> String { (url.host() ?? "").lowercased().replacing(#/^www\./#, with: "") }
    func path(_ url: URL) -> String { url.path() == "/" ? "" : url.path() }
    func details(_ url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, ($0.value ?? "").replacing("+", with: " ")) }) { first, _ in first }
    }
    let there = details(now)
    return host(now) == host(opened) && path(now) == path(opened) && details(opened).allSatisfy { there[$0.key] == $0.value }
}

/// The page an address bar is showing. Browsers leave off the "https://". Nil if it's words being typed.
public func addressBarURL(_ text: String) -> URL? {
    let text = text.trimmingCharacters(in: .whitespaces)
    guard !text.contains(" "), let url = URL(string: text.contains("://") ? text : "https://" + text), url.host()?.contains(".") == true else { return nil }
    return url
}

/// A voice on this Mac. Quality is 1 for the basic, robotic kind, 2 for enhanced and 3 for premium.
public struct VoiceChoice {
    let id: String, language: String, quality: Int
    public init(id: String, language: String, quality: Int) { (self.id, self.language, self.quality) = (id, language, quality) }
}

/// The voice to answer in: the chosen one, or else the best natural one. Nil means stay quiet rather than sound robotic.
public func voiceToUse(chosen: String?, from voices: [VoiceChoice]) -> String? {
    if let chosen, voices.contains(where: { $0.id == chosen }) { return chosen }
    func rank(_ voice: VoiceChoice) -> Int { voice.quality * 10 + (voice.language == "en-GB" ? 5 : 0) }
    return voices.filter { $0.quality > 1 }.max { rank($0) < rank($1) }?.id
}
