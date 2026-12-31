/// What to do with commands the Mac's AI model guessed from loose phrasing.
public enum GuessOutcome: Equatable, Sendable {
    case run([Command])
    case suggest(String)
    case giveUp
}

/// A guess may only do things that are easy to undo. Anything that could send, close or change
/// something is suggested instead, so it happens only when the user says it outright.
public func checkGuess(_ guesses: [String]) -> GuessOutcome {
    let steps = guesses.flatMap(parseSteps)
    let useless = steps.contains { if case .unknown = $0 { true } else { false } }
    if steps.isEmpty || useless { return .giveUp }
    return steps.allSatisfy(isHarmless) ? .run(steps) : .suggest(guesses.joined(separator: ", then "))
}

private func isHarmless(_ command: Command) -> Bool {
    switch command {
    case .play, .pause, .resume, .next, .previous, .volumeUp, .volumeDown, .volume, .mute, .unmute, .open, .search, .searchSite,
         .scroll, .directions, .previousApp, .arrange, .tab(.go), .tab(.goNumber):
        true
    case .system(.brightness), .system(.brightnessUp), .system(.brightnessDown), .system(.darkMode),
         .system(.bluetooth(true)), .system(.wifi(true)):
        true
    case .system: false
    case .press(let shortcut):
        [.newTab, .nextTab, .previousTab, .back, .forward, .refresh, .top, .bottom, .zoomIn, .zoomOut, .nextWindow,
         .minimise, .fullScreen, .copy, .screenshot, .lock].contains(shortcut)
    case .tab, .repeated, .hideAll, .quitAll, .email, .quit, .hide, .searchHere, .type, .click, .run, .unknown, .nothing:
        false
    }
}
