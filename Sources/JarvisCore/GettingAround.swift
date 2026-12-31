import Foundation

public enum TabAction: Equatable, Sendable {
    case closeAll, closeOthers
    case close(String), go(String)
    /// Counted from 1. 9 is the last tab, as it is on the keyboard.
    case closeNumber(Int), goNumber(Int)
}

public enum Arrangement: String, Equatable, Sendable { case fill = "Fill", left = "Left", right = "Right", centre = "Center" }

private let numbers = ["one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10]
private let places = ["first": 1, "second": 2, "third": 3, "fourth": 4, "fifth": 5, "sixth": 6, "seventh": 7, "eighth": 8, "last": 9]

private func number(_ word: Substring) -> Int? { Int(word) ?? numbers[String(word)] ?? places[String(word)] }

/// "Clo close Chrome": drops a word the speaker started twice.
func withoutStutter(_ text: String) -> String {
    guard let match = text.prefixMatch(of: #/(\w+) (close|open|search|click|play|find|scroll|switch|show|go|quit)\b/#),
          match.2.hasPrefix(match.1) else { return text }
    return String(text[match.2.startIndex...])
}

/// Moving between tabs, windows and apps. `text` is lowercase with no punctuation.
func parseGettingAround(_ text: String) -> Command? {
    // Tabs
    if text.wholeMatch(of: #/(?:close|shut|get rid of) (?:all|every|my|the|all of my|all my|all the|all of the|all of)(?: open)? ?tabs?(?: (?:on|in) .+)?/#) != nil,
       !text.hasSuffix("the tab"), !text.hasSuffix("my tab") { return .tab(.closeAll) }
    if text.wholeMatch(of: #/close (?:all )?(?:of )?(?:the |my )?other tabs|close (?:all|every)(?: my| the)? tabs? (?:except|but|apart from) this(?: one)?/#) != nil {
        return .tab(.closeOthers)
    }
    if let match = text.wholeMatch(of: #/close (?:the last |the next )?(\w+) tabs/#), let count = number(match.1), count <= 20 {
        return .repeated(.closeTab, count)
    }
    if ["switch tab", "switch tabs", "change tab", "change tabs"].contains(text) { return .press(.nextTab) }
    if let match = text.wholeMatch(of: #/(close|go to|switch to|open|show me|take me to|go back to) (?:the |my )?(?:(.+) tab|tab (?:number )?(\w+))/#) {
        let closing = match.1 == "close"
        guard let name = match.2 ?? match.3 else { return nil }
        if name != "last", let shortcut = Shortcut(spoken: name + " tab"), !closing { return .press(shortcut) }
        if ["this", "current", "new"].contains(name) { return nil }
        if let place = number(name), place < 10 { return .tab(closing ? .closeNumber(place) : .goNumber(place)) }
        return .tab(closing ? .close(String(name)) : .go(String(name)))
    }

    // Scrolling
    if ["keep scrolling", "keep going", "scroll", "scroll more", "carry on scrolling", "go down", "further down", "page down"].contains(text) { return .scroll(1) }
    if ["go up", "further up", "page up"].contains(text) { return .scroll(-1) }
    if let match = text.wholeMatch(of: #/(?:scroll|go|move) (up|down)(?: (.+))?/#) {
        let sign = match.1 == "up" ? -1.0 : 1.0
        switch match.2 {
        case nil, "more", "again", "some more", "the page": return .scroll(sign)
        case "a bit", "a little", "a little bit", "slightly", "a bit more", "a tiny bit": return .scroll(sign * 0.4)
        case "a lot", "loads", "a lot more", "lots", "way down", "far": return .scroll(sign * 3)
        default: break
        }
    }

    // Going back, and doing things more than once
    if text.wholeMatch(of: #/(?:take me|go|get) back(?: (?:a|one) page| to the (?:last|previous) page)?/#) != nil { return .press(.back) }
    if ["switch app", "switch apps", "last app", "previous app", "go back to the last app", "go back to the previous app", "go to the last app",
        "switch back"].contains(text) { return .previousApp }
    if let match = text.wholeMatch(of: #/(.+) (?:(twice)|(\w+) times)/#), let shortcut = Shortcut(spoken: String(match.1)) {
        let count = match.2 != nil ? 2 : match.3.flatMap(number)
        if let count, (1...20).contains(count) { return .repeated(shortcut, count) }
    }
    if let match = text.wholeMatch(of: #/go back to (.+)/#) { return .open(String(match.1.replacing(#/^(the|my) /#, with: ""))) }

    // Windows and apps
    switch text {
    case "show all windows", "show me all windows", "show all my windows", "show me everything open", "what's open": return .open("mission control")
    case "show desktop", "show the desktop", "show me the desktop", "show my desktop", "minimise everything", "minimize everything", "hide everything",
         "hide all windows", "minimise all windows", "minimize all windows": return .hideAll
    case "close everything", "close all apps", "close all my apps", "close all the apps", "quit everything", "quit all apps",
         "close every app": return .quitAll(confirmed: false)
    case "yes close everything", "yes close all apps", "yes quit everything": return .quitAll(confirmed: true)
    case "maximise", "maximize", "maximise window", "make it bigger", "make this bigger", "fill the screen", "fill screen": return .arrange(.fill)
    default: break
    }
    if text.contains(#/^(maximi[sz]e) (this|the|it|my)( window| screen)?$/#) { return .arrange(.fill) }
    if let match = text.wholeMatch(of: #/(?:move|put|snap) (?:this|it|the|my)(?: window| app)? ?(?:(?:to|on|in) )?(?:the )?(left|right|middle|centre|center)(?: side| half)?/#) {
        return .arrange(match.1 == "left" ? .left : match.1 == "right" ? .right : .centre)
    }

    // Maps
    if let match = text.wholeMatch(of: #/(?:(?:set|change|make|put)(?: the| my)? destination (?:to|as)|(?:get |give |show )?(?:me )?directions to|navigate to|drive to|how do i get to|how to get to|route to) (.+)/#) {
        return .directions(String(match.1))
    }
    return nil
}

public func matchingTab(_ spoken: String, in titles: [String]) -> Int? {
    if let title = bestMatch(spoken, in: titles) { return titles.firstIndex(of: title) }
    // "Auto trader" for "Autotrader UK".
    func plain(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }
    let wanted = plain(spoken)
    return wanted.count < 3 ? nil : titles.firstIndex { plain($0).contains(wanted) }
}
