import AppKit
import JarvisCore

/// Handles requests about Jarvis itself and your own shortcuts, then everything else.
@MainActor
func respond(to transcript: String) async -> String {
    (Report.failed, Report.answered) = (false, false)
    if isWrongAlphabet(transcript) { Report.failed = true; return "I heard that in the wrong language, so I did nothing. Please say it again." }
    if let request = parsePersonal(transcript), let result = await Personal.handle(request, saying: transcript) {
        Trace.note(.jarvis, "Something about Jarvis itself", String(describing: request).prefix { $0 != "(" }.description)
        return result
    }
    let config = Settings.shared.config
    let mine = routine(for: transcript, in: config.routines)
    if mine == nil, config.tricks, let trick = parseTrick(transcript) {
        Trace.note(.jarvis, "Just for fun", "Built in, so it's instant and doesn't use Claude")
        return await Stage.shared.play(trick)
    }
    if mine == nil, config.tricks, let scene = Scenes.shared.asked(transcript) {
        Trace.note(.jarvis, "Playing one again", explained(.fun(scene)) + "\nDone here, so it doesn't use Claude")
        Scenes.shared.played(scene, keep: false)
        return await Stage.shared.play(scene)
    }
    if mine == nil, config.tricks, let scene = parseFresh(transcript, seed: .random(in: 0..<1_000_000)) {
        Scenes.shared.played(scene, keep: false)
        Trace.note(.jarvis, "Made something up", explained(.fun(scene)) + "\nDone here, so it doesn't use Claude")
        return await Stage.shared.play(scene)
    }
    Undo.begin()
    guard let mine else { return await carryOut(transcript, config: config) }
    Trace.note(.jarvis, "Your shortcut “\(mine.name)”", mine.actions)

    // Simple steps are done here straight away, each on its own so one app doesn't affect the next.
    let steps = parseSteps(mine.actions)
    guard !steps.isEmpty, steps.allSatisfy({ isPlain([$0]) }) else { return await carryOut(mine.actions, config: config) }
    var problems: [String] = []
    for step in steps {
        if Task.isCancelled { return "Stopped." }
        if let words = progress(.command(step)) { Bubble.shared.working(words) }
        Report.failed = false
        let result = await perform([step], saying: transcript, config: config)
        if Report.failed { problems.append(result) }
    }
    Report.failed = !problems.isEmpty
    return problems.isEmpty ? "\(mine.name.prefix(1).uppercased() + mine.name.dropFirst()) is ready." : problems.joined(separator: " ")
}

/// Does plain commands at once and hands the rest to Claude.
@MainActor
private func carryOut(_ transcript: String, config: Config) async -> String {
    let steps = parseSteps(transcript)
    if steps == [.nothing] || steps.isEmpty { return "" }
    let meaning = steps.map(explained).joined(separator: ", then ")
    if isPlain(steps) {
        Trace.note(.jarvis, "Knew this one straight away", meaning)
        return await perform(steps, saying: transcript, config: config)
    }
    Trace.note(.jarvis, "Not a simple one, so passing it to Claude", "My best guess was: \(meaning)")
    do {
        return try await Assistant.run(transcript, config: config)
    } catch {
        if Task.isCancelled { return "Stopped." }
        Trace.note(.jarvis, "Claude couldn't help, so trying without it", error.localizedDescription, ok: false)
        // Searching the web for an instruction helps nobody.
        Report.failed = true
        if case Brain.Failure.unclear = error { return "I couldn't work out how to do that, so I did nothing." }
        // Without Claude, the older way still handles simple requests.
        let result = await respondWithoutClaude(to: transcript, config: config)
        return "\(error.localizedDescription) \(result)"
    }
}

/// Things Jarvis can be sure of by itself: instant commands, apps and sites it knows, and buttons it can see.
@MainActor
func isPlain(_ steps: [Command]) -> Bool {
    // "Close my auto trader tabs" isn't an app that's open, so Claude can work out what was meant.
    if steps.contains(where: { if case .quit(let name) = $0 { runningApp(name) == nil } else if case .hide(let name) = $0 { runningApp(name) == nil } else { false } }) { return false }
    if isInstant(steps) || steps == [.quitAll(confirmed: true)] { return true }
    guard steps.count == 1 else { return false }
    switch steps[0] {
    case .open(let name):
        return settingsURL(name) != nil || siteURL(name) != nil || folder(named: name) != nil || !allMatches(name, in: Array(installedApps().keys)).isEmpty
    case .click(let label):
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        return Clicker.canSee(label, pid: app.processIdentifier)
    case .run: return true
    default: return false
    }
}

/// The older way, using fixed phrases and the Mac's own small AI model.
@MainActor
private func respondWithoutClaude(to transcript: String, config: Config) async -> String {
    if isWrongAlphabet(transcript) { return "I heard that in the wrong language, so I did nothing. Please say it again." }
    let steps = withNamesResolved(parseSteps(transcript))

    // "Tickets on Vue": a search that names a website belongs on that website.
    if steps.count == 1, case .search(let query, false) = steps[0], let split = possiblePlace(in: query),
       await Judge.isWebsite(split.place, lookingFor: split.query) {
        return await perform([.searchSite(split.query, site: split.place)], saying: transcript, config: config)
    }
    let isUnclear = steps.contains { if case .unknown = $0 { true } else { false } }
    if !isUnclear {
        let followUp = await Conversation.followUp(transcript)
        return await perform(followUp ?? steps, saying: transcript, config: config)
    }

    let guess = await Interpreter.interpret(transcript)
    let guessedSearch = if case .run(let guessed) = guess, guessed.count == 1, case .search = guessed[0] { true } else { false }
    if guess == .giveUp || guessedSearch {
        if let followUp = await Conversation.followUp(transcript) { return await perform(followUp, saying: transcript, config: config) }
        // Just a name, such as "Vue Cinemas", means go there.
        if guess == .giveUp, let name = followUpQuery(transcript), await Judge.isWebsite(name) {
            return await perform([.open(name)], saying: transcript, config: config)
        }
    }
    switch guess {
    case .run(let guessed): return await perform(guessed, saying: transcript, config: config)
    case .suggest(let command): return "Did you mean \"\(command)\"? Say exactly that and I'll do it."
    case .giveUp: return "I don't know how to do that, so I did nothing."
    }
}

@MainActor
private func perform(_ steps: [Command], saying transcript: String, config: Config) async -> String {
    let steps = steps.flatMap { step -> [Command] in
        // A site Jarvis can't search by address: go there, then use its own search.
        guard case .searchSite(let query, let site) = step, !isSearchable(site) else { return [step] }
        return [.open(site), .searchHere(query)]
    }
    var app = NSWorkspace.shared.frontmostApplication?.bundleURL
    let result = await perform(steps, config: config, searchedBefore: Conversation.lastSearch, app: &app)
    Conversation.note(transcript, steps: steps, in: app)
    return result
}

/// Turns unknown words that are really an app or site name, like "Discord" or "OpenVPN", into opening it.
func withNamesResolved(_ steps: [Command]) -> [Command] {
    guard steps.contains(where: { if case .unknown = $0 { true } else { false } }) else { return steps }
    let names = Array(installedApps().keys)
    return steps.map { step in
        guard case .unknown(let text) = step, let name = nameToOpen(text, in: names) else { return step }
        return .open(name)
    }
}

/// Carries out each step in order and returns the text to show the user. Stops at the first step that fails.
@MainActor
func perform(_ steps: [Command], config: Config, searchedBefore: String?, app: inout URL?) async -> String {
    var browser: URL?
    defer { app = browser ?? app }
    var messages: [String] = []
    var pageBefore: URL?      // The page that was showing before the last step changed it.
    var expectsNewPage = false
    var insideSite = false
    var searched = searchedBefore  // What the last step looked for, so "the first link" can skip unrelated adverts.
    for (index, original) in steps.enumerated() {
        var step = original
        // After going into a site, "search for" means searching that site.
        if insideSite, case .search(let query, false) = step { step = .searchHere(query) }
        let isLater = index > 0
        var outcome = Outcome("")
        switch step {
        case .open, .search, .searchSite, .email, .click, .searchHere, .press, .type, .scroll, .repeated, .tab:
            if isLater { await waitForPage(after: pageBefore, in: browser, expected: expectsNewPage) }
            if isLater, needsFront(step), let browser, NSWorkspace.shared.frontmostApplication?.bundleURL?.standardizedFileURL != browser.standardizedFileURL {
                return (messages + ["Then \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "another app") came to the front, so I stopped."]).joined(separator: " ")
            }
            pageBefore = frontPage()
        default: break
        }
        expectsNewPage = false
        let timer = Trace.begin(.jarvis, explained(step))
        switch step {
        case .open(let name):
            outcome = await open(name, browser: &browser)
            expectsNewPage = siteURL(name) != nil
            // "Open Spotify and search for Drake" means inside that app.
            if outcome.ok, browser == nil { insideSite = true }
            var goIn = index < steps.count - 1
            if outcome.ok, outcome.lookedUp, !goIn { goIn = await Judge.isWebsite(name) }
            if outcome.ok, outcome.lookedUp, goIn {
                // A website, or there's more to do there, so go into the top result.
                await waitForPage(after: pageBefore, in: browser, expected: true)
                pageBefore = frontPage()
                let entered = await Clicker.click("first result", waitingForPage: true, searched: name)
                outcome = Outcome("Looked up \(name). \(entered.message)", ok: entered.ok)
                expectsNewPage = true
                insideSite = true
            }
        case .search(let query, let youtube):
            outcome = await openPage(webSearchURL(query, youtube: youtube), called: "a search for \(query)" + (youtube ? " on YouTube" : ""), in: &browser)
            expectsNewPage = true
        case .searchSite(let query, let site):
            guard let page = siteSearchURL(query, site: site) else { outcome = Outcome("I can't search \(site).", ok: false); break }
            outcome = await openPage(page, called: "\(query) on \(site)", in: &browser)
            expectsNewPage = true
        case .searchHere(let query):
            outcome = await searchHere(query, browser: &browser)
            expectsNewPage = frontPage() == pageBefore
        case .press(.back): outcome = await Windows.goBack()
        case .repeated(let shortcut, let count):
            if shortcut == .closeTab, let front = NSWorkspace.shared.frontmostApplication { Windows.rememberTabs(front, count: Windows.tabCountInFront(), what: "closing those tabs") }
            for _ in 1...count {
                Keyboard.press(shortcut)
                try? await Task.sleep(for: .milliseconds(250))
            }
        case .press(.top): outcome = await Windows.scroll(-100)
        case .press(.bottom): outcome = await Windows.scroll(100)
        case .scroll(let screens): outcome = await Windows.scroll(screens)
        case .tab(let action): outcome = await Windows.perform(action)
        case .previousApp: outcome = await Windows.previousApp()
        case .hideAll: outcome = Windows.hideAll()
        case .quitAll(let confirmed): outcome = Windows.quitAll(confirmed: confirmed)
        case .arrange(let arrangement): outcome = await Windows.arrange(arrangement)
        case .quit(let name): outcome = await quit(name)
        case .directions(let place):
            outcome = await openPage(directionsURL(to: place), called: "directions to \(place)", in: &browser)
            expectsNewPage = true
        case .press(let shortcut):
            Undo.pressed(shortcut)
            Keyboard.press(shortcut)
            expectsNewPage = shortcut == .enter
        case .type(let text):
            let target = NSWorkspace.shared.frontmostApplication?.processIdentifier
            Undo.typed(in: NSWorkspace.shared.frontmostApplication)
            let finished = await Keyboard.type(text) { NSWorkspace.shared.frontmostApplication?.processIdentifier == target }
            outcome = finished ? Outcome("Typed it.") : Outcome("Another app came to the front, so I stopped typing.", ok: false)
        case .email(let name, let message):
            let address = emailAddress(for: name, in: config.contacts)
            let draft = await EmailWriter.write(to: name, message: message)
            let page = gmailDraftURL(to: address ?? "", subject: draft.subject, body: draft.body)
            outcome = await openPage(page, called: "an email to \(name)", in: &browser)
            if outcome.ok {
                outcome.message += address == nil ? " I don't have an address for \(name), so add it before sending."
                                                  : " Check it, then say \"click send\"."
            }
        case .click(let label):
            await Assistant.rememberClick(label)
            outcome = await Clicker.click(label, waitingForPage: isLater, searched: searched)
            expectsNewPage = true
        case .hide(let name):
            outcome = hide(name)
        default:
            outcome = Outcome(await perform(step, config: config))
        }
        switch step {
        case .search(let query, _), .searchHere(let query), .searchSite(let query, _): searched = query
        default: searched = nil
        }
        Trace.end(timer, outcome.message, ok: outcome.ok && !Report.failed)
        app = outcome.app ?? app
        messages.append(outcome.message)
        if !outcome.ok {
            Report.failed = true
            if index < steps.count - 1 { messages.append("I stopped there.") }
            break
        }
    }
    return messages.filter { !$0.isEmpty }.joined(separator: " ")
}

private func needsFront(_ step: Command) -> Bool {
    switch step {
    case .click, .searchHere, .press, .type, .scroll, .repeated: true
    default: false
    }
}

@MainActor
private func frontPage() -> URL? {
    NSWorkspace.shared.frontmostApplication.flatMap { Clicker.pageAddress(pid: $0.processIdentifier) }
}

/// Waits for the browser to come forward and, if the last step should have led somewhere, for the new page.
@MainActor
private func waitForPage(after old: URL?, in browser: URL?, expected: Bool) async {
    let start = Date()
    func inFront() -> Bool {
        browser == nil || NSWorkspace.shared.frontmostApplication?.bundleURL?.standardizedFileURL == browser?.standardizedFileURL
    }
    while !inFront(), Date().timeIntervalSince(start) < 5 { try? await Task.sleep(for: .milliseconds(200)) }
    if expected {
        while Date().timeIntervalSince(start) < 6 {
            if let page = frontPage(), page != old { break }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }
    try? await Task.sleep(for: .milliseconds(700))
}

/// Searches inside the page in front: by address on sites Jarvis knows, otherwise with the page's own search box.
@MainActor
private func searchHere(_ query: String, browser: inout URL?) async -> Outcome {
    guard let app = NSWorkspace.shared.frontmostApplication else { return Outcome("No app is in front.", ok: false) }
    let page = frontPage()
    // "Avengers Doomsday tickets" on a cinema's site: go straight to the film if it's on the page.
    if page != nil, let subject = subject(ofTicketSearch: query), let film = Clicker.clickLink(about: subject, pid: app.processIdentifier) {
        return film
    }
    let query = subject(ofTicketSearch: query) ?? query
    // Websites installed as apps, like YouTube, can't be sent an address, so those use the search box.
    if app.bundleURL.map(isBrowser) == true, let page, let site = searchableSite(at: page), let results = siteSearchURL(query, site: site) {
        browser = browser ?? app.bundleURL
        return await openPage(results, called: "\(query) on \(site)", in: &browser)
    }
    let place = page?.host() ?? app.localizedName ?? "this app"
    guard await Clicker.focusSearchBox(pid: app.processIdentifier, patience: 6) else {
        return await searchThroughGoogle(query, page: page, place: place, browser: &browser)
    }
    func stillInFront() -> Bool { NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier }
    let moved = Outcome("Another app came to the front while I was searching, so I stopped.", ok: false)
    guard stillInFront() else { return moved }
    // A page that's still loading can lose the first letters, so read them back and try again.
    for _ in 1...3 {
        Keyboard.press(.selectAll)
        try? await Task.sleep(for: .milliseconds(100))
        guard await Keyboard.type(query, while: stillInFront) else { return moved }
        try? await Task.sleep(for: .milliseconds(300))
        guard stillInFront() else { return moved }
        guard let typed = Clicker.typedText(pid: app.processIdentifier), typed.lowercased() != query.lowercased() else { break }
    }
    Keyboard.press(.enter)

    // Only say it worked if the page moved on. Some sites ignore Return, or were still loading.
    if let page {
        let start = Date()
        while frontPage() == page || frontPage() == nil {
            guard stillInFront() else { return moved }
            if Date().timeIntervalSince(start) > 3 {
                return await searchThroughGoogle(query, page: page, place: place, browser: &browser)
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }
    return Outcome("Searched \(place) for \(query).")
}

/// For when a site's search is hidden, ignores Return, or sits behind a cookie pop-up.
@MainActor
private func searchThroughGoogle(_ query: String, page: URL?, place: String, browser: inout URL?) async -> Outcome {
    guard let host = page?.host(), !host.contains("google.") else {
        return Outcome("I couldn't find a search box in \(place).", ok: false)
    }
    browser = browser ?? NSWorkspace.shared.frontmostApplication?.bundleURL
    let results = await openPage(webSearchURL(throughGoogle(query, host: host), youtube: false), called: "", in: &browser)
    return Outcome("I couldn't use the search on \(place), so I searched it through Google.", ok: results.ok)
}

@MainActor
private func hide(_ name: String) -> Outcome {
    guard let app = runningApp(name) else { return Outcome("\"\(name)\" isn't open.", ok: false) }
    app.hide()
    Undo.add("hiding \(app.localizedName ?? name)") { await Windows.bringForward(app) ? nil : "It wouldn't come back." }
    return Outcome("Hid \(app.localizedName ?? name).")
}

@MainActor
private func runningApp(_ name: String) -> NSRunningApplication? {
    let running = NSWorkspace.shared.runningApplications
        .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != "com.apple.finder" && $0 != .current }
    let names = running.compactMap(\.localizedName)
    guard let match = bestMatch(name, in: names) ?? closestMatch(name, in: names) else { return nil }
    return running.first { $0.localizedName == match }
}

@MainActor
private func perform(_ command: Command, config: Config) async -> String {
    switch command {
    case .nothing, .open, .search, .searchSite, .searchHere, .hide, .press, .type, .click, .email,
         .repeated, .scroll, .tab, .previousApp, .hideAll, .quitAll, .arrange, .quit, .directions: return ""  // The rest are handled above.
    case .system(let control): return await SystemSwitches.perform(control)
    case .mute: return await setMuted(true)
    case .unmute: return await setMuted(false)
    case .unknown: return "I don't know that command, so I did nothing."
    case .play(let name): return await play(name, clientID: config.spotifyClientID)
    case .pause:
        Undo.add("pausing") { _ = await startPlaying(uri: nil, describedAs: "Spotify"); return nil }
        return await spotify("pause", done: "Paused Spotify.")
    case .resume:
        Undo.add("playing music") { _ = await spotify("pause", done: ""); return nil }
        return await startPlaying(uri: nil, describedAs: "Spotify")
    case .next: return await spotify("next track", done: "Skipped to the next track.")
    case .previous: return await spotify("previous track", done: "Went to the previous track.")
    case .volumeUp: return await changeVolume("((output volume of (get volume settings)) + 10)")
    case .volumeDown: return await changeVolume("((output volume of (get volume settings)) - 10)")
    case .volume(let level): return await changeVolume(String(level))
    case .run(let name): return await runShortcut(name, allowed: config.shortcutAllowList)
    }
}

/// `script` must be fixed text. Anything that came from speech goes in `arguments`.
func appleScript(_ script: String, arguments: [String] = [], app: String) async -> (output: String, failure: String?) {
    do {
        // Long timeout: the first run waits while macOS asks for permission.
        let result = try await runProcess("/usr/bin/osascript", ["-e", script] + arguments, timeout: 60)
        if result.status == 0 {
            return (result.output.trimmingCharacters(in: .whitespacesAndNewlines), nil)
        }
        if result.errors.contains("-1743") {
            return ("", "Allow Jarvis to control \(app) in System Settings > Privacy & Security > Automation.")
        }
        return ("", "\(app) didn't respond.")
    } catch {
        return ("", "Couldn't control \(app): \(error.localizedDescription)")
    }
}

@MainActor
private func spotify(_ action: String, done: String) async -> String {
    guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") != nil else {
        Report.failed = true
        return "Spotify isn't installed."
    }
    let running = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty
    if !running { Report.failed = true; return "Spotify isn't running." }
    let result = await appleScript("tell application id \"com.spotify.client\" to \(action)", app: "Spotify")
    return result.failure ?? done
}

/// Opens Spotify if needed, waits for it to be ready, and only claims success once music is playing.
@MainActor
private func startPlaying(uri: String?, describedAs name: String) async -> String {
    guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") != nil else {
        return "Spotify isn't installed."
    }
    let script = """
    on run argv
      tell application id "com.spotify.client"
        if not running then
          launch
          repeat 20 times
            delay 0.5
            try
              get player state
              exit repeat
            end try
          end repeat
          delay 1
        end if
        if (count of argv) > 0 then
          play track (item 1 of argv)
        else
          play
        end if
        repeat 10 times
          if player state is playing then return "playing"
          delay 0.3
        end repeat
        return "stopped"
      end tell
    end run
    """
    let result = await appleScript(script, arguments: uri.map { [$0] } ?? [], app: "Spotify")
    if let failure = result.failure { return failure }
    return result.output == "playing" ? "Playing \(name)." : "I asked Spotify to play \(name), but it hasn't started."
}

@MainActor
private func play(_ name: String, clientID: String?) async -> String {
    guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") != nil else {
        return "Spotify isn't installed."
    }
    Undo.add("playing music") { _ = await spotify("pause", done: ""); return nil }
    let problem: String
    if let clientID {
        do {
            guard let uri = try await searchSigningInIfNeeded(name, clientID: clientID) else {
                return "Spotify has nothing called \"\(name)\"."
            }
            return await startPlaying(uri: uri, describedAs: name)
        } catch {
            problem = error.localizedDescription
        }
    } else {
        problem = "To play by name, set up Spotify from the Jarvis menu."
    }
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "-_.~")
    if let query = name.addingPercentEncoding(withAllowedCharacters: allowed),
       let url = URL(string: "spotify:search:\(query)"), NSWorkspace.shared.open(url) {
        return "Opened the Spotify search. \(problem)"
    }
    return problem
}

/// Opens the browser sign-in when there's no valid one, then carries on with the search.
@MainActor
private func searchSigningInIfNeeded(_ name: String, clientID: String) async throws -> String? {
    do {
        return try await SpotifyAuth.shared.search(name, clientID: clientID)
    } catch SpotifyError.notSignedIn {
        try await SpotifyAuth.shared.signIn(clientID: clientID)
        return try await SpotifyAuth.shared.search(name, clientID: clientID)
    }
}

private func setMuted(_ muted: Bool) async -> String {
    let before = await appleScript("output muted of (get volume settings)", app: "the volume").output
    if before != "\(muted)" {
        await Undo.add(muted ? "muting" : "unmuting") { await appleScript("set volume output muted \(!muted)", app: "the volume").failure }
    }
    let result = await appleScript("set volume output muted \(muted)", app: "the volume")
    return result.failure ?? (muted ? "Muted." : "Unmuted.")
}

private func changeVolume(_ expression: String) async -> String {
    let script = """
    set old to output volume of (get volume settings)
    set volume output volume \(expression)
    return (old as text) & "/" & (output volume of (get volume settings))
    """
    let result = await appleScript(script, app: "the volume")
    if let failure = result.failure { return failure }
    let levels = result.output.split(separator: "/").compactMap { Int($0) }
    guard levels.count == 2 else { return "This audio output doesn't allow volume changes." }
    await Undo.add("the volume") { await appleScript("set volume output volume \(levels[0])", app: "the volume").failure }
    return "Volume is \(levels[1])."
}

/// Opens an app or a website, noting any browser it used so later steps can use it too.
@MainActor
private func open(_ spoken: String, browser: inout URL?) async -> Outcome {
    func opened(_ url: URL, _ name: String) -> Outcome {
        NSWorkspace.shared.open(url) ? Outcome("Opened \(name).") : Outcome("Couldn't open \(name).", ok: false)
    }
    if let page = settingsURL(spoken) { return opened(page, spoken) }
    let apps = installedApps()
    let browsers = apps.filter { isBrowser($0.value) }

    // "YouTube in Brave", or "YouTube" right after opening Brave, means the website rather than an app.
    let split = splitBrowser(spoken, browsers: Array(browsers.keys))
    let name = split?.target ?? spoken
    if let chosen = split.flatMap({ browsers[$0.browser] }) { browser = chosen }
    if browser != nil, let url = siteURL(name) { return await openPage(url, called: name, in: &browser) }

    let withoutSuffix = name.hasSuffix(" app") ? String(name.dropLast(" app".count)) : name
    let names = Array(apps.keys)
    if let folder = folder(named: name) { return opened(folder, folder.lastPathComponent) }
    let site = siteURL(name)
    let match = lastUsed(allMatches(name, in: names), apps) ?? lastUsed(allMatches(withoutSuffix, in: names), apps)
        ?? (site == nil ? closestMatch(withoutSuffix, in: names) : nil)
    if let match, let url = apps[match] {
        do {
            let front = NSWorkspace.shared.frontmostApplication
            let wasOpen = NSWorkspace.shared.runningApplications.contains { $0.bundleURL?.standardizedFileURL == url.standardizedFileURL }
            let app = try await NSWorkspace.shared.openApplication(at: url, configuration: .init())
            Undo.add("opening \(match)") {
                if !wasOpen { return app.terminate() ? nil : "\(match) wouldn't close." }
                guard let front else { return nil }
                return await Windows.bringForward(front) ? nil : "I couldn't go back to \(front.localizedName ?? "the last app")."
            }
            if isBrowser(url) { browser = url }
            var outcome = Outcome("Opened \(match).")
            outcome.app = url
            return outcome
        } catch {
            return Outcome("Couldn't open \(match): \(error.localizedDescription)", ok: false)
        }
    }
    if let site { return await openPage(site, called: name, in: &browser) }
    let search = await openPage(webSearchURL(name, youtube: false), called: "a search", in: &browser)
    var outcome = Outcome("I don't know an app or site called \"\(name)\", so I searched for it. Say \"click the first link\" to go in.", ok: search.ok)
    outcome.lookedUp = true
    return outcome
}

/// When several apps fit, such as two VPNs, the one used most recently is the likeliest.
private func lastUsed(_ names: [String], _ apps: [String: URL]) -> String? {
    guard names.count > 1 else { return names.first }
    func date(_ name: String) -> Date {
        guard let url = apps[name], let item = MDItemCreateWithURL(nil, url as CFURL) else { return .distantPast }
        return MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date ?? .distantPast
    }
    return names.sorted().max { date($0) < date($1) }
}

private func folder(named name: String) -> URL? {
    let kind: FileManager.SearchPathDirectory
    switch name {
    case "downloads", "downloads folder": kind = .downloadsDirectory
    case "documents", "documents folder": kind = .documentDirectory
    case "desktop", "desktop folder": kind = .desktopDirectory
    case "files", "file explorer", "home folder": return FileManager.default.homeDirectoryForCurrentUser
    default: return nil
    }
    return FileManager.default.urls(for: kind, in: .userDomainMask).first
}

@MainActor
func openPage(_ url: URL, called name: String, in browser: inout URL?) async -> Outcome {
    guard let app = browser ?? NSWorkspace.shared.urlForApplication(toOpen: url) else {
        return Outcome("No web browser is set up.", ok: false)
    }
    browser = app
    do {
        let tabsBefore = Undo.tabCount(in: app)
        _ = try await NSWorkspace.shared.open([url], withApplicationAt: app, configuration: .init())
        Undo.openedPage(url, in: app, tabsBefore: tabsBefore)
        return Outcome("Opened \(name) in \(app.deletingPathExtension().lastPathComponent).")
    } catch {
        return Outcome("Couldn't open \(name): \(error.localizedDescription)", ok: false)
    }
}

@MainActor
func isBrowser(_ app: URL) -> Bool {
    NSWorkspace.shared.urlsForApplications(toOpen: URL(string: "https://example.com")!)
        .contains { $0.standardizedFileURL == app.standardizedFileURL }
}

/// Asks the app to quit normally, so it can still offer to save your work.
@MainActor
private func quit(_ name: String) async -> Outcome {
    guard let app = runningApp(name) else { return Outcome("\"\(name)\" isn't open.", ok: false) }
    let match = app.localizedName ?? name
    if let place = app.bundleURL {
        Undo.add("closing \(match)") {
            do { _ = try await NSWorkspace.shared.openApplication(at: place, configuration: .init()); return nil }
            catch { return "\(match) wouldn't open again." }
        }
    }
    guard app.terminate() else { return Outcome("\(match) wouldn't close.", ok: false) }
    for _ in 1...30 {
        if app.isTerminated { return Outcome("Closed \(match).") }
        try? await Task.sleep(for: .milliseconds(100))
    }
    return Outcome("\(match) hasn't closed yet. It may be asking you something, like whether to save.", ok: false)
}

private func installedApps() -> [String: URL] {
    let files = FileManager.default
    let folders = ["/System/Applications", "/System/Applications/Utilities", "/Applications",
                   "/Applications/Utilities", files.homeDirectoryForCurrentUser.path + "/Applications"]
    var apps = ["Finder": URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app")]
    for folder in folders.map({ URL(fileURLWithPath: $0) }) {
        // Look one level down too, for suites such as "Adobe Acrobat DC".
        let items = (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for item in items {
            let nested = item.pathExtension == "app" ? [item]
                : (try? files.contentsOfDirectory(at: item, includingPropertiesForKeys: nil)) ?? []
            for app in nested where app.pathExtension == "app" {
                apps[app.deletingPathExtension().lastPathComponent] = app
            }
        }
    }
    return apps
}

private func runShortcut(_ name: String, allowed: [String]) async -> String {
    guard let match = bestMatch(name, in: allowed) else {
        return "\"\(name)\" isn't on your allowed Shortcuts list. Add it in Jarvis's settings."
    }
    do {
        let result = try await runProcess("/usr/bin/shortcuts", ["run", match], timeout: 10, killOnTimeout: false)
        if result.timedOut { return "\(match) is still running." }
        return result.status == 0 ? "Ran \(match)." : "\(match) failed."
    } catch {
        return "Couldn't run \(match)."
    }
}
