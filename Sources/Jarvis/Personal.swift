import AppKit
import JarvisCore

/// Requests about Jarvis itself: undoing, teaching it shortcuts, and what it remembers.
@MainActor
enum Personal {
    /// Nil if it turns out to be an ordinary request after all.
    static func handle(_ request: PersonalRequest, saying transcript: String) async -> String? {
        let settings = Settings.shared
        Report.answered = true
        switch request {
        case .undo:
            if Undo.hasSomething {
                Report.answered = false
                let result = await Undo.run()
                Assistant.note(transcript, did: result)
                return result
            }
            Report.answered = false
            guard transcript.lowercased().contains("undo") else { return nil }
            Keyboard.press(.undo)
            return "I hadn't changed anything lately, so I pressed undo in \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "this app")."
        case .teach(let name, let actions):
            settings.config.routines.removeAll { $0.name.lowercased() == name }
            settings.config.routines.append(Routine(name: name, actions: actions))
            return saved("Got it. When you say \"\(name)\", I'll \(actions.prefix(1).lowercased() + actions.dropFirst()).")
        case .remember(let fact):
            settings.config.memories = adding(fact, to: settings.config.memories)
            return saved("I'll remember that \(yours(fact)).")
        case .secret:
            Report.failed = true
            return "I don't keep passwords, PINs or bank details, because what I remember is sent to Claude. The Passwords app is the place for those."
        case .forget(let what):
            if let index = settings.config.routines.firstIndex(where: { routine(for: what, in: [$0]) != nil }) {
                let name = settings.config.routines.remove(at: index).name
                return saved("I've forgotten the \(name) shortcut.")
            }
            if let index = factIndex(about: what, in: settings.config.memories) {
                return saved("I've forgotten that \(yours(settings.config.memories.remove(at: index))).")
            }
            Report.failed = true
            return "I don't have anything about \(yours(what)). Jarvis's settings show everything I remember."
        case .recall:
            let facts = settings.config.memories
            return facts.isEmpty ? "Nothing yet. Say something like \"remember my postcode is\", and then your postcode."
                : "I know that \(facts.map(yours).joined(separator: ", and "))."
        case .listRoutines:
            let names = settings.config.routines.map(\.name)
            return names.isEmpty ? "You haven't made any yet. Say something like \"when I say work mode, open Gmail and Spotify\"."
                : "You've got \(names.joined(separator: ", "))."
        case .voice(let on):
            settings.config.speaks = on
            return saved(on ? "OK, I'll talk." : "OK, I'll stay quiet. Say \"talk to me\" to change that.")
        }
    }

    private static func saved(_ message: String) -> String {
        guard let problem = Settings.shared.problem else { return message }
        Report.failed = true
        return problem
    }

    /// "my postcode is…" said back is "your postcode is…".
    private static func yours(_ fact: String) -> String {
        fact.replacing(#/\bmy\b/#.ignoresCase(), with: "your").replacing(#/\bI['’]m\b/#.ignoresCase(), with: "you're")
            .replacing(#/\bI am\b/#.ignoresCase(), with: "you are").replacing(#/\bI\b/#, with: "you").replacing(#/\bme\b/#, with: "you")
    }
}
