import Foundation

/// What happened to one instruction, for the debug window. Kept in memory only.
public struct RunLog: Identifiable, Sendable {
    public enum Who: String, Sendable { case handy = "Handy", jarvis = "Jarvis itself", macAI = "Mac AI", claude = "Claude" }
    public enum State: Sendable { case running, done, failed, cancelled }

    public struct Step: Identifiable, Sendable {
        public let id: Int, who: Who, title: String
        /// Seconds since the run began.
        public let at: Double
        public internal(set) var detail: String, more: String, took: Double?, ok: Bool
    }

    public let id = UUID(), started = Date()
    public var heard = ""
    public private(set) var steps: [Step] = [], result = "", state = State.running, took: Double?

    public init() {}

    /// Something that happens in a moment.
    public mutating func note(_ who: Who, _ title: String, detail: String = "", more: String = "", ok: Bool = true, at time: Double) {
        steps.append(Step(id: steps.count, who: who, title: title, at: time, detail: detail, more: more, took: 0, ok: ok))
    }

    /// Something worth timing. Give the number back to `end`.
    public mutating func begin(_ who: Who, _ title: String, detail: String = "", more: String = "", at time: Double) -> Int {
        steps.append(Step(id: steps.count, who: who, title: title, at: time, detail: detail, more: more, took: nil, ok: true))
        return steps.count - 1
    }

    public mutating func end(_ step: Int, detail: String? = nil, more: String? = nil, ok: Bool = true, at time: Double) {
        guard steps.indices.contains(step), steps[step].took == nil else { return }
        steps[step].took = time - steps[step].at
        steps[step].ok = ok
        if let detail { steps[step].detail = detail }
        if let more { steps[step].more = [steps[step].more, more].filter { !$0.isEmpty }.joined(separator: "\n\n") }
    }

    public mutating func finish(_ result: String, _ state: State, at time: Double) {
        guard self.state == .running else { return }
        for step in steps where step.took == nil { end(step.id, ok: state == .done, at: time) }
        (self.result, self.state, took) = (result, state, time)
    }

    /// Who worked out what to do. Handy only turns speech into words, so it doesn't count.
    public var route: String {
        let minds = [Who.macAI, .claude].filter { who in steps.contains { $0.who == who } }
        return minds.isEmpty ? Who.jarvis.rawValue : minds.map(\.rawValue).joined(separator: " + ")
    }

    /// The whole run as text, for copying.
    public var text: String {
        let lines = steps.map { step in
            "\(String(format: "%6.2fs", step.at))  [\(step.who.rawValue)] \(step.title)" + (step.detail.isEmpty ? "" : ": \(step.detail)")
                + (step.took.map { $0 >= 0.01 ? String(format: " (%.2fs)", $0) : "" } ?? "") + (step.ok ? "" : " (FAILED)")
        }
        return (["Heard: \(heard)", "Handled by: \(route)"] + lines + ["Result: \(result.isEmpty ? "(nothing to say)" : result)" + (took.map { String(format: " (%.2fs in all)", $0) } ?? "")])
            .joined(separator: "\n")
    }
}

/// A command in plain English.
public func explained(_ command: Command) -> String {
    switch command {
    case .play(let what): "Play \(what)"
    case .pause: "Pause the music"
    case .resume: "Carry on playing"
    case .next: "Next song"
    case .previous: "Previous song"
    case .volumeUp: "Turn the volume up"
    case .volumeDown: "Turn the volume down"
    case .volume(let level): "Set the volume to \(level)"
    case .open(let name): "Open \(name)"
    case .quit(let name): "Close \(name)"
    case .search(let query, let youtube): "Search \(youtube ? "YouTube" : "Google") for “\(query)”"
    case .searchSite(let query, let site): "Search \(site) for “\(query)”"
    case .searchHere(let query): "Search this page for “\(query)”"
    case .type: "Type some text"
    case .click(let label): "Click “\(label)”"
    case .email(let name, _): "Write an email to \(name)"
    case .run(let name): "Run the Apple Shortcut “\(name)”"
    case .directions(let place): "Get directions to \(place)"
    case .hide(let name): "Hide \(name)"
    case .unknown(let words): "Didn't recognise “\(words)”"
    case .nothing: "Nothing to do"
    default: String(describing: command).replacing("JarvisCore.", with: "").replacing(#/[A-Za-z]+\./#, with: "")
            .replacing(#/([a-z])([A-Z])/#) { "\($0.1) \($0.2.lowercased())" }.capitalizedFirst
    }
}

/// One of Claude's steps in plain English.
public func explained(_ step: PlanStep) -> String {
    switch step {
    case .url(let url): "Open \(url.absoluteString)"
    case .click(let item, let words): "Click" + (words.isEmpty ? "" : " “\(words)”") + (item.map { " (item \($0))" } ?? "")
    case .type(let text, _): "Type “\(text)”"
    case .command(let command): explained(command)
    case .doubleClick(let item): "Double-click item \(item)"
    case .clickAt(let x, let y): "Click at \(x), \(y) in the picture"
    case .set(let item, let level): "Set item \(item) to \(Int(level))%"
    case .menu(let path): "Choose \(path.joined(separator: " > ")) from the menus"
    case .settings(let page): "Open \(page) settings"
    case .wait: "Wait for the page"
    case .fun(let scene): "Just for fun: “\(scene.name)”, " + scene.acts.map(\.rawValue).joined(separator: ", ")
    case .trick(let trick): "Just for fun: the built-in \(trick.rawValue) one"
    case .replay(let name): "Just for fun: “\(name)” again"
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
