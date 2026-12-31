import Foundation

/// One thing for Jarvis to do, chosen by Claude. Anything not listed here can't be done at all.
public enum PlanStep: Equatable, Sendable {
    case url(URL)
    /// By its number in the list of what's on screen, or else by its words.
    case click(Int?, String)
    case type(String, into: Int?)
    case command(Command)
    case doubleClick(Int)
    /// A place in the picture Claude was shown, for things with no name.
    case clickAt(Int, Int)
    /// Moves a slider, from 0 to 100.
    case set(Int, Double)
    case menu([String])
    case settings(String)
    case wait
    /// Something made up just for fun.
    case fun(Fresh)
    /// One of the animations that come with Jarvis.
    case trick(Trick)
    /// One made up earlier, by name.
    case replay(String)
}

public struct Plan: Equatable, Sendable {
    public var steps: [PlanStep]
    /// Whether Claude wants to see the screen again afterwards.
    public var more: Bool
    public var say: String
    /// False when Claude says it couldn't do what was asked.
    public var ok = true

    /// Nil if any part of the reply isn't understood, so half a plan is never carried out.
    public init?(reply: String) {
        struct Raw: Decodable {
            struct Step: Decodable { var `do`: String, v: String?, n: Int?, x: Double?, y: Double?, name: String?, star: Who?, foe: Who?, count: Int?, props: String?, acts: [String]?, sky: String?, line: String? }
            struct Who: Decodable { var body: String?, colour: String?, extras: [String]?, face: String?
                var player: Player? { Player(body: body ?? "", colour: colour ?? "", extras: extras ?? [], face: face ?? "") } }
            var steps: [Step], more: Bool?, say: String?, ok: Bool?
        }
        guard let start = reply.firstIndex(of: "{"), let end = reply.lastIndex(of: "}"), start < end,
              let raw = try? JSONDecoder().decode(Raw.self, from: Data(reply[start...end].utf8)) else { return nil }
        var steps: [PlanStep] = []
        for step in raw.steps {
            let text = step.v ?? ""
            switch step.do {
            case "url":
                guard let url = URL(string: text), ["https", "http"].contains(url.scheme?.lowercased()), url.host() != nil else { return nil }
                steps.append(.url(url))
            case "click" where step.x != nil && step.y != nil: steps.append(.clickAt(Int(step.x!), Int(step.y!)))
            case "open" where step.n != nil: steps.append(.doubleClick(step.n!))
            case "set":
                guard let item = step.n, let level = Double(text), (0...100).contains(level) else { return nil }
                steps.append(.set(item, level))
            case "menu":
                let path = text.split(separator: ">").map { $0.trimmingCharacters(in: .whitespaces) }
                guard path.count > 1 else { return nil }
                steps.append(.menu(path))
            case "settings" where !text.isEmpty: steps.append(.settings(text.lowercased()))
            case "click" where step.n != nil || !text.isEmpty: steps.append(.click(step.n, text))
            case "type" where !text.isEmpty: steps.append(.type(text, into: step.n))
            case "app" where !text.isEmpty: steps.append(.command(.open(text)))
            case "quit" where !text.isEmpty: steps.append(.command(.quit(text)))
            case "key":
                guard let key = Shortcut(spoken: text.lowercased()) ?? Shortcut(spoken: "press " + text.lowercased()) else { return nil }
                steps.append(.command(.press(key)))
            case "scroll": steps.append(.command(.scroll(text == "up" ? -1 : 1)))
            case "play" where !text.isEmpty: steps.append(.command(.play(text)))
            case "wait": steps.append(.wait)
            case "fun":
                guard let star = step.star?.player else { return nil }
                steps.append(.fun(Fresh(name: step.name ?? "", star: star, count: step.count ?? 1, foe: step.foe?.player, props: step.props ?? "", acts: (step.acts ?? []).compactMap { Act(rawValue: $0.lowercased()) },
                                        sky: step.sky ?? "", say: step.line ?? "", seed: .random(in: 0..<1_000_000))))
            case "scene":
                guard let trick = Trick(rawValue: text) ?? Trick.allCases.first(where: { $0.rawValue.lowercased() == text.lowercased().replacing(" ", with: "") }) else { return nil }
                steps.append(.trick(trick))
            case "replay" where !text.isEmpty: steps.append(.replay(text))
            case "jarvis":
                let commands = parseSteps(text)
                guard !commands.isEmpty, isInstant(commands) else { return nil }
                steps += commands.map(PlanStep.command)
            default: return nil
            }
        }
        (self.steps, more, say, ok) = (steps, raw.more ?? false, raw.say ?? "", raw.ok ?? true)
    }
}

/// Commands plain enough to do straight away, without asking Claude.
public func isInstant(_ steps: [Command]) -> Bool {
    !steps.isEmpty && steps.allSatisfy { step in
        switch step {
        case .press, .repeated, .scroll, .tab, .previousApp, .hideAll, .arrange, .quit, .hide, .play, .pause, .resume, .next, .previous,
             .volume, .volumeUp, .volumeDown, .mute, .unmute, .system: true
        case .quitAll(let confirmed): !confirmed
        default: false
        }
    }
}

private func words(_ text: String) -> [String] { text.lowercased().split { !$0.isLetter }.map(String.init) }

/// Whether Claude may press a button. Text on a web page could try to mislead it, so this is decided here.
public func mayPress(_ label: String, said: String) -> Bool {
    let label = words(label)
    let phrase = " " + label.joined(separator: " ") + " "
    if ["firewall", "filevault", "gatekeeper", "lockdown", "find my mac"].contains(where: { phrase.contains(" \($0) ") }) { return false }
    for (button, asked) in [("shut down", "shut"), ("restart", "restart"), ("log out", "log"), ("sign out", "sign"), ("empty", "empty")]
    where phrase.contains(" \(button) ") && label.count <= 5 { return words(said).contains(asked) }
    let money: Set<String> = ["pay", "buy", "order", "purchase", "checkout", "confirm", "transfer", "bid", "donate", "subscribe"]
    // "Buy tickets" only leads to choosing seats.
    if label == ["buy", "tickets"] { return true }
    if label.count <= 6, label.contains(where: money.contains) { return false }
    guard isRiskyButton(label.joined(separator: " ")) else { return true }
    let said = words(said)
    return label.contains { word in isRiskyButton(word) && said.contains(word) }
}

/// Return in a message box sends the message, so it needs asking for. In a search box it only searches.
public func mayPressReturn(in box: String?, isSearchBox: Bool, said: String) -> Bool {
    if isSearchBox || words(said).contains(where: ["send", "enter", "return"].contains) { return true }
    guard let box else { return false }
    return words(box).contains(where: ["search", "find", "postcode", "location", "destination", "address", "where", "city", "town"].contains)
}
