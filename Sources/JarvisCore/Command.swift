import Foundation

public enum Command: Equatable, Sendable {
    case play(String), pause, resume, next, previous
    case volumeUp, volumeDown, volume(Int)
    case open(String), quit(String), search(String, youtube: Bool)
    case press(Shortcut), type(String), click(String), email(to: String, message: String), mute, unmute, system(SystemControl)
    /// Search inside a known site, or inside whatever page is in front.
    case searchSite(String, site: String), searchHere(String), hide(String)
    case tab(TabAction), repeated(Shortcut, Int), previousApp, hideAll, quitAll(confirmed: Bool), arrange(Arrangement), directions(String)
    /// In screenfuls; negative is up.
    case scroll(Double)
    case run(String), unknown(String), nothing
}

public func parse(_ transcript: String) -> Command {
    let junk = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,!?…%"))
    // Handy adds commas at pauses: "Volume, 50%."
    var text = transcript.lowercased().replacing(#/(\d),(\d{3})\b/#) { "\($0.1)\($0.2)" }
        .split { $0.isWhitespace || $0 == "," }.joined(separator: " ")
        .trimmingCharacters(in: junk)
    text = String(text[(text.prefixMatch(of: politeness)?.range.upperBound ?? text.startIndex)...])
    for ending in [" please", " for me", " okay", " right now"] where text.hasSuffix(ending) {
        text = String(text.dropLast(ending.count)).trimmingCharacters(in: junk)
    }
    if text.isEmpty { return .nothing }
    text = withoutStutter(text)

    if let shortcut = Shortcut(spoken: text) { return .press(shortcut) }
    if let command = parseGettingAround(text) { return command }
    if let control = parseSystemControl(text) { return control }

    switch text {
    case "play", "resume", "unpause": return .resume
    case "pause", "stop", "pause music", "stop music", "pause the music", "stop the music",
         "stop playing", "stop the song", "pause the song", "stop spotify", "pause spotify": return .pause
    case "next", "skip", "next song", "next track", "skip song", "skip this song": return .next
    case "previous", "previous song", "previous track", "last song": return .previous
    case "volume up", "turn it up", "louder": return .volumeUp
    case "volume down", "turn it down", "quieter": return .volumeDown
    default: break
    }

    for prefix in ["set the volume to ", "set volume to ", "volume to ", "volume "] where text.hasPrefix(prefix) {
        if let level = Int(text.dropFirst(prefix.count)) {
            return .volume(min(max(level, 0), 100))
        }
    }

    for prefix in ["search youtube for ", "youtube search for "] where text.hasPrefix(prefix) {
        return .search(String(text.dropFirst(prefix.count)), youtube: true)
    }
    if let match = text.wholeMatch(of: #/(?:in [a-z ]+? |on [a-z ]+? )?(?:search|look) (?:this site|this page|the site|this website|the website|here|on here|in here) for (.+)|(?:in|on|under) (?!youtube|google)[a-z]+(?: [a-z]+)? search for (.+)|search for (.+) (?:on|in) (?:here|this site|this page|this website|the site)/#),
       let query = match.1 ?? match.2 ?? match.3 {
        if let site = text.wholeMatch(of: #/(?:in|on|under) ([a-z ]+?) search for .+/#)?.1, isSearchable(String(site)) {
            return .searchSite(withoutArticle(String(query)), site: String(site))
        }
        return .searchHere(tidied(String(query)))
    }
    if let search = parseSiteSearch(text) { return search }
    for prefix in ["search google for ", "search the web for ", "search for ", "search ", "google ", "look up ",
                   "look for ", "find me ", "find "]
        where text.hasPrefix(prefix) && text != "find my" {
        let query = tidied(String(text.dropFirst(prefix.count)))
        let onYouTube = " on youtube"
        if query == "youtube" || query == "google" { return .open(query) }
        return query.hasSuffix(onYouTube)
            ? .search(String(query.dropLast(onYouTube.count)), youtube: true)
            : .search(query, youtube: false)
    }
    if isEmailCheck(text) { return .open("emails") }
    if text.wholeMatch(of: #/(?:go|click|get|open) (?:in|on|into|onto|in to|on to)?\s?(?:it|the site|the website|that|that site|the page|the link)/#) != nil {
        return .click("first result")
    }
    if let app = text.wholeMatch(of: #/(?:minimi[sz]e|hide) (.+)/#)?.1 { return .hide(withoutArticle(String(app))) }
    if text.hasPrefix("go google ") { return .open(String(text.dropFirst("go ".count))) }
    for prefix in ["go to ", "go onto ", "go on to ", "go on ", "go into ", "check "] where text.hasPrefix(prefix) {
        return .open(withoutArticle(String(text.dropFirst(prefix.count))))
    }
    if let email = parseEmail(transcript) { return email }
    // Typed text keeps the capitals and punctuation Handy gave it.
    if let typed = transcript.wholeMatch(of: #/\s*(please )?(type|write)[,:]?\s+(.+?)\s*/#.ignoresCase().dotMatchesNewlines()) {
        return .type(String(typed.3))
    }

    if text.wholeMatch(of: #/(turn on|connect|connect to|start|enable) (the |my )?vpn/#) != nil { return .open("vpn") }
    for prefix in ["switch to ", "bring up ", "pull up ", "show me ", "take me to ", "load up ", "start up "]
        where text.hasPrefix(prefix) {
        return .open(withoutArticle(String(text.dropFirst(prefix.count))))
    }
    for prefix in ["put on ", "listen to ", "hear "] where text.hasPrefix(prefix) {
        return play(String(text.dropFirst(prefix.count)))
    }

    let words = text.split(separator: " ", maxSplits: 1)
    if words.count == 2 {
        let rest = String(words[1]).trimmingCharacters(in: junk)
        switch words[0] {
        case "play": return play(rest)
        case "open", "launch": return .open(withoutArticle(rest))
        case "close", "quit", "exit", "shut", "kill":
            var name = withoutArticle(rest.hasPrefix("down ") ? String(rest.dropFirst("down ".count)) : rest)
            for ending in [" app", " application", " completely"] where name.hasSuffix(ending) { name = String(name.dropLast(ending.count)) }
            let notApps = ["down", "sound", "sounds", "volume", "speakers", "laptop", "computer", "mac", "pc"]
            if !notApps.contains(name) { return .quit(name) }
        case "run": return .run(rest)
        case "click", "press", "tap", "select", "choose":
            // Handy may write quotes around the words: click the 'person saying hi'.
            let quotes = CharacterSet(charactersIn: "\"'“”‘’")
            let plain = rest.split(separator: " ").map { $0.trimmingCharacters(in: quotes) }.joined(separator: " ")
            var target = plain.hasPrefix("on ") ? String(plain.dropFirst("on ".count)) : plain
            target = withoutArticle(target)
            return .click(target.hasSuffix(" button") ? String(target.dropLast(" button".count)) : target)
        default: break
        }
    }
    // Handy often joins "open" to a site: "Openyoutube.com."
    if text.hasPrefix("open"), siteURL(String(text.dropFirst("open".count))) != nil {
        return .open(String(text.dropFirst("open".count)))
    }
    if isQuestion(text) { return .search(text, youtube: false) }
    return .unknown(text)
}

/// "a BMW" means "BMW".
private func tidied(_ query: String) -> String {
    query.replacing(#/^(?:a|an|some) (?=.)/#, with: "")
}

/// "Search eBay for a lamp" or "find me a lamp on eBay".
private func parseSiteSearch(_ text: String) -> Command? {
    var found: (query: Substring, site: Substring)?
    if let match = text.wholeMatch(of: #/(?:search|look|check)(?: on| in| through)? (.+?) for (.+)/#) { found = (match.2, match.1) }
    if found.map({ isSearchable(String($0.site)) }) != true,
       let match = text.wholeMatch(of: #/(?:search for|search|look for|look up|find me|find|show me|get me) (.+) (?:on|in) (.+)/#) { found = (match.1, match.2) }
    if found.map({ isSearchable(String($0.site)) }) != true,
       let match = text.wholeMatch(of: #/(?:search for|search|look for|look up|find me|find|get me) (.+) (?:on|in|at|from) (?:the )?(.+) (?:app|website|site|web page|page)/#) {
        return .searchSite(tidied(String(match.1)), site: String(match.2))
    }
    guard let found, isSearchable(String(found.site)) else { return nil }
    let query = tidied(String(found.query))
    return String(found.site) == "youtube" ? .search(query, youtube: true) : .searchSite(query, site: String(found.site))
}

/// Joins steps that belong together: opening a site and then searching means searching that site.
private func joined(_ commands: [Command]) -> [Command] {
    var result: [Command] = []
    var onPage = false  // Whether the steps so far have put a web page in front.
    for command in commands {
        switch (result.last, command) {
        case (.open(let site)?, .search(let query, false)) where isSearchable(site):
            result[result.count - 1] = site == "youtube" ? .search(query, youtube: true) : .searchSite(query, site: site)
        case (.open("auto trader")?, .click(let name)), (.open("auto trader")?, .open(let name)),
             (.open("autotrader")?, .click(let name)), (.open("autotrader")?, .open(let name)):
            if namesCarMake(name) { result[result.count - 1] = .searchSite(name, site: "auto trader") } else { result.append(command) }
        case (.searchSite(let query, let site)?, .click(let name)) where isSearchable(site) && site.hasPrefix("auto") && Position(name) == nil && !query.contains(name):
            result[result.count - 1] = .searchSite(query + " " + name, site: site)
        case (_, .search(let query, false)) where onPage:
            result.append(.searchHere(query))
        default: result.append(command)
        }
        switch command {
        case .click, .searchHere, .searchSite: onPage = true
        case .open(let name): onPage = siteURL(name) != nil
        default: break
        }
    }
    return result.flatMap { command -> [Command] in
        // "Type BMW in the search box" is a click and then typing.
        guard case .type(let text) = command,
              let match = text.wholeMatch(of: #/(.+?) (?:in|into|in to) (?:the |my )?(.+ (?:box|bar|field))/#.ignoresCase()) else { return [command] }
        return [.click(match.2.lowercased()), .type(String(match.1))]
    }
}

/// Words people put before a request. Handy may add a comma after them.
private var politeness: Regex<Substring> {
    #/(?:(?:hey |ok |okay )?(?:jarvis|siri|alexa)[,.!]? |(?:hey |ok |okay )google[,.!]? |please,? |(?:can|could|would|will) you |i want to |i wanna |i'd like to |i would like to |let's |just |now |(?:try and |try to |go and |help me )(?=\w))+/#.ignoresCase()
}

/// "Some music" or "Spotify" just means press play; "a song by Van Halen" means Van Halen.
private func play(_ spoken: String) -> Command {
    let anything: Set<String> = ["music", "some music", "my music", "the music", "random music", "something", "spotify",
                                 "a song", "some songs", "some tunes", "songs"]
    if anything.contains(spoken) { return .resume }
    let lead = #/(?:me )?(?:(?:a|the|some|any) )?(?:(?:song|songs|music|track|something) (?:by|from|called) )?(?:the artist |artist )?/#
    let name = spoken.replacing(lead, with: "", maxReplacements: 1)
    let startsWithLead = spoken.prefixMatch(of: #/(me |some |any |(a |the )?(song|songs|music|track|something) (by|from|called) )/#) != nil
    return .play(startsWithLead && !name.isEmpty ? name : spoken)
}

private func isEmailCheck(_ text: String) -> Bool {
    text.wholeMatch(of: #/(check|show|show me|do i have|have i got|are there|any|open|see|read|get)\b.*\b(emails?|e-mails?|inbox|mails?)( for me)?/#) != nil
        && text.firstMatch(of: #/\b(from|about|for|to|settings|in)\b(?! new)/#) == nil
}

/// "Email Sam saying I'll be late". The message may be empty.
private func parseEmail(_ transcript: String) -> Command? {
    let request = #/\s*(?:please )?(?:email|(?:send|write|draft|compose|start|prepare) (?:an? )?(?:new )?email to)\s+(?:my )?(?<rest>.+?)\s*/#
        .ignoresCase().dotMatchesNewlines()
    let start = transcript.prefixMatch(of: politeness)?.range.upperBound ?? transcript.startIndex
    guard let rest = transcript[start...].wholeMatch(of: request).map({ String($0.rest) }) else { return nil }
    let joiner = #/,?\s+(?:saying(?: that)?|to say(?: that)?|and say(?: that)?|(?:and tell|telling|to let|to tell) (?:him|her|them)(?: know)?(?: that)?),?\s+/#
        .ignoresCase()
    var name = rest, message = ""
    if let gap = rest.firstMatch(of: joiner) {
        name = String(rest[..<gap.range.lowerBound])
        message = String(rest[gap.range.upperBound...])
    } else if let gap = rest.firstMatch(of: #/,?\s+(?=(?:about|regarding)\s)/#.ignoresCase()) {
        name = String(rest[..<gap.range.lowerBound])
        message = String(rest[gap.range.upperBound...])
    }
    name = name.trimmingCharacters(in: CharacterSet(charactersIn: " .,!?"))
    return name.isEmpty ? nil : .email(to: name, message: message)
}

private func withoutArticle(_ name: String) -> String {
    for article in ["up ", "the ", "my "] where name.hasPrefix(article) { return String(name.dropFirst(article.count)) }
    return name
}

/// Splits "open Brave and open YouTube, then volume 50" into steps, leaving titles such as "Rock and Roll" whole.
public func parseSteps(_ transcript: String) -> [Command] {
    // The comma in "yes, close everything" isn't a new step.
    if case .quitAll(true) = parse(transcript) { return [.quitAll(confirmed: true)] }
    var text = transcript
    if let greeting = text.prefixMatch(of: politeness) { text = String(text[greeting.range.upperBound...]) }

    // "In Brave, open YouTube" is "open YouTube in Brave".
    if let match = text.prefixMatch(of: #/(?:in|on|using) (?<browser>(?:google )?chrome|brave|safari|firefox|edge|arc|opera),? (?:open|go to) (?<site>.+?)(?=$|[.!?]$|,? and |,? then |, )/#.ignoresCase()) {
        text = "open \(match.site) in \(match.browser)" + text[match.range.upperBound...]
    }

    var steps: [String] = []
    var rest = text[...]
    var joiner = ""
    while !rest.isEmpty {
        let gap = rest.firstMatch(of: #/[,.!?;]?\s+(and then|then|and)\s+|[,.!?;]\s+/#.ignoresCase())
        let piece = String(rest[..<(gap?.range.lowerBound ?? rest.endIndex)])
        if let last = steps.last, !startsNewStep(piece, after: parse(last), joiner: joiner) {
            steps[steps.count - 1] = last + joiner + piece
        } else {
            steps.append(piece)
        }
        joiner = gap.map { String(rest[$0.range]) } ?? ""
        rest = gap.map { rest[$0.range.upperBound...] } ?? ""
    }

    var previousWasOpen = false
    let understood = steps.flatMap { step -> [Command] in
        let command = parse(step)
        if case .play(let name) = command {
            if name.hasSuffix(" on youtube") { return [.search(String(name.dropLast(" on youtube".count)), youtube: true), .click("first video")] }
            if name.hasSuffix(" on spotify") { return [.play(String(name.dropLast(" on spotify".count)))] }
        }
        guard steps.count > 1 else { return [command] }
        // Later steps need the site and the browser apart: "Reddit in Brave".
        if case .open(let name) = command, let split = name.wholeMatch(of: #/(.+) (?:in|on|using) ((?:google )?chrome|brave|safari|firefox|edge|arc|opera)/#),
           siteURL(String(split.1)) != nil { return [.open(String(split.2)), .open(String(split.1))] }
        // Asking for Google by name means Google, even while on another site.
        if case .search(let query, false) = command, step.lowercased().contains(#/^\W*(google|search google|search the web) /#) {
            return [.searchSite(query, site: "google")]
        }
        return [command]
    }
    return joined(understood.compactMap { command in
        defer { if case .open = command { previousWasOpen = true } else if case .unknown = command {} else { previousWasOpen = false } }
        // "Open Brave and YouTube": the second name is also something to open.
        if case .unknown(let name) = command, previousWasOpen { return .open(name) }
        return command == .nothing ? nil : command
    })
}

private func startsNewStep(_ piece: String, after previous: Command, joiner: String) -> Bool {
    let next = parse(piece)
    // Everything after "email Sam saying" is the message, so no command there can send it.
    if case .email = previous { return false }
    if next == .nothing || next == .unknown("please") { return false }
    let explicit = joiner.lowercased().contains("then")
    // "Click hello, how are you": the question is what to click.
    if isQuestion(piece), !explicit {
        if case .open = previous { return true }
        return false
    }
    let punctuated = joiner.contains { ",.;!?".contains($0) }
    switch (previous, next) {
    case (.unknown(let place), .search) where place.contains(#/^(in|on|under) \w+( \w+)?$/#): return false
    case (.search, .click), (.searchSite, .click), (.searchHere, .click): return true
    case (.search, .search), (.search, .searchHere): return explicit || punctuated
    case (.type, .press(.enter)): return true
    // "Go to the Pride and Prejudice tab" is one name.
    case (.open, .unknown(let name)): return !name.hasSuffix(" tab")
    case (_, .unknown): return false
    // Song titles and searches often contain these words, so they need "then".
    case (.search, _), (.searchSite, _), (.searchHere, _), (.type, _), (.play, .press), (.play, .click), (.play, .play), (.play, .run), (.play, .search): return explicit
    case (.play, .open), (.play, .quit): return explicit || piece.contains(" ")
    default: return true
    }
}
