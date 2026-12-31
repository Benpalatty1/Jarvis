import AppKit
import JarvisCore

/// Carries out a whole request: Claude plans, Jarvis acts, and Claude only looks again if there's more to do.
@MainActor
enum Assistant {
    private static var recent: [(said: String, did: String, at: Date)] = []
    private static let rounds = 8, timeLimit = 60.0
    /// Typing here could run programs, so Claude never gets to.
    private static let offLimits: Set<String> = ["com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty",
                                                 "com.apple.ScriptEditor2", "com.apple.Passwords", "com.apple.keychainaccess"]

    private struct Stop: Error { var message: String }

    static func note(_ said: String, did: String) { recent = Array((recent + [(said, did, Date())]).suffix(6)) }

    // MARK: Undoing

    private static var before: [String] = [], changes: [String] = [], hasUndo = false

    /// Keeps how the window looked before a change, so Claude can put it back.
    private static func remember(_ screen: Screen, _ change: String) {
        changes.append(change)
        let look = screen.description.prefix(3500).description
        if before.last != look { before = (before + [look]).suffix(3) }
        guard !hasUndo else { return }
        hasUndo = true
        Undo.add("") {
            let (looks, done) = (before, changes)
            let task = """
            The user said "undo that". Put back ONLY what you changed in the last request, to how it was before, and nothing else. You did: \(done.joined(separator: "; ")).
            Before those changes the window showed, oldest first:
            \(looks.joined(separator: "\n---\n"))
            Work out the old value from that (for a wallpaper, the one that was selected or named as the current one) and choose it again. If it can't be put back or you can't tell what it was, do nothing and say so in "say". When it's done, say in a few words what you put back.
            """
            do { let said = try await run("undo that", config: Settings.shared.config, task: task); if Report.failed { return said }; Undo.putBackWords = said.isEmpty ? "I've put it back." : said; return nil }
            catch { return "I couldn't put that back. \(error.localizedDescription)" }
        }
    }

    /// For a plain "click …" that didn't need Claude.
    static func rememberClick(_ label: String) async {
        guard NSWorkspace.shared.frontmostApplication?.bundleURL.map(isBrowser) != true else { return }
        (before, changes, hasUndo) = ([], [], false)
        remember(await Screen.read(), "clicked \(label)")
    }

    static func run(_ said: String, config: Config, task: String? = nil) async throws -> String {
        if task == nil { (before, changes, hasUndo) = ([], [], false) }
        let claude = try Brain.startTask()
        defer { claude.stop(); Brain.warmUp() }
        let start = Date()
        let look = Trace.begin(.jarvis, "Reading the screen for Claude")
        var screen = await Screen.read(withPicture: true)
        Trace.end(look, summary(of: screen))
        let past = recent.filter { Date().timeIntervalSince($0.at) < 600 }.suffix(4).map { "- \"\($0.said)\" -> \($0.did)" }.joined(separator: "\n")
        let facts = config.memories.isEmpty ? "" : "\n\nAbout the user, in their own words:\n" + config.memories.map { "- \($0)" }.joined(separator: "\n")
        let scenes = config.tricks ? Scenes.shared.book.scenes.suffix(25).map(\.name).joined(separator: ", ") : ""
        let now = Date().formatted(.dateTime.weekday(.wide).day().month(.wide).year().hour().minute())
        var message = "\(task ?? "The user said: \"\(said)\"")\n\nNow: \(now)\(facts)\(scenes.isEmpty ? "" : "\n\nScenes you made up before: " + scenes)\n\nRecent requests:\n\(past.isEmpty ? "none" : past)\n\n\(screen.description)\(menus(of: screen, unless: nil))"
        var menusShown = screen.app?.processIdentifier
        var done: [String] = []
        defer { if task == nil { note(said, did: done.isEmpty ? "nothing" : done.joined(separator: "; ").prefix(400).description) } }
        Bubble.shared.working("Thinking…")

        for round in 1...rounds {
            let step = Trace.begin(.claude, round == 1 ? "Working out what to do" : "Looking again (turn \(round))", more: "WHAT CLAUDE WAS SENT\n" + message)
            let plan: Plan
            do { plan = try await claude.ask(message, picture: screen.picture?.jpeg) }
            catch { Trace.end(step, Task.isCancelled ? "Stopped" : error.localizedDescription, ok: false); throw error }
            Trace.end(step, ([plan.steps.map(explained).joined(separator: "\n"), plan.say.isEmpty ? "" : "Says: “\(plan.say)”"].filter { !$0.isEmpty } + (plan.more ? ["Wants to look again afterwards"] : [])).joined(separator: "\n"))
            if ProcessInfo.processInfo.environment["JARVIS_DEBUG"] != nil {
                print(String(format: "  %.1fs", Date().timeIntervalSince(start)), "screen \(screen.text.count)", plan.steps, plan.more ? "more" : "", plan.say)
            }
            // Playing about is all it does: a scene never comes with real steps.
            for step in plan.steps {
                switch step {
                case .fun(let scene):
                    guard config.tricks else { return "" }
                    done.append("played a silly animation called \(scene.name)")
                    Scenes.shared.played(scene, keep: true)
                    return await Stage.shared.play(scene)
                case .trick(let trick):
                    guard config.tricks else { return "" }
                    done.append("played the \(trick.rawValue) animation")
                    return await Stage.shared.play(trick)
                case .replay(let name):
                    guard config.tricks, let scene = Scenes.shared.book.named(name) else { return "" }
                    done.append("played \(name) again")
                    Scenes.shared.played(scene, keep: false)
                    return await Stage.shared.play(scene)
                default: continue
                }
            }
            var problem: String?
            do {
                problem = try await carryOut(plan.steps, on: &screen, said: said, config: config, done: &done)
            } catch let stop as Stop { Trace.note(.jarvis, "Stopped for safety", stop.message, ok: false); Report.failed = true; return stop.message }
            if let problem { Trace.note(.jarvis, "That didn't work", problem, ok: false) }
            if Task.isCancelled { return "Stopped." }
            if problem == nil, !plan.more { (Report.failed, Report.answered) = (!plan.ok, done.isEmpty && !plan.say.isEmpty); return plan.say }
            if !plan.say.isEmpty { Bubble.shared.working(plan.say) }
            if round == rounds || Date().timeIntervalSince(start) > timeLimit { Report.failed = true; return "I ran out of time. " + (problem ?? "I got part of the way there.") }
            screen = await settled(from: screen.address, expectingChange: false, withPicture: true)
            message = "\(problem.map { "Problem: \($0)" } ?? "Those steps are done.") Carry on with: \"\(said)\". If it's finished, reply with no steps.\n\n\(screen.description)\(menus(of: screen, unless: menusShown))"
            menusShown = screen.app?.processIdentifier
        }
        return ""
    }

    private static func summary(of screen: Screen) -> String {
        "\(screen.app?.localizedName ?? "No app"): \(screen.items.count) things to click" + (screen.picture == nil ? "" : ", plus a picture")
    }

    /// A Mac app's menus, told to Claude once per app.
    private static func menus(of screen: Screen, unless shown: pid_t?) -> String {
        guard screen.address == nil, let app = screen.app, app.processIdentifier != shown, app.bundleURL.map(isBrowser) != true else { return "" }
        return "\n\nMenus:\n" + Screen.menus(app.processIdentifier)
    }

    /// Whether anything Jarvis can read in a Mac app changed after a click. Websites are left to `settled`.
    private static func changed(since before: Screen) async -> Bool {
        for _ in 1...8 {
            try? await Task.sleep(for: .milliseconds(180))
            let now = await Screen.read()
            if now.text != before.text || now.title != before.title || now.app?.processIdentifier != before.app?.processIdentifier { return true }
        }
        return false
    }

    /// Returns what went wrong, if anything, so Claude can try another way.
    private static func carryOut(_ steps: [PlanStep], on screen: inout Screen, said: String, config: Config, done: inout [String]) async throws -> String? {
        var box: Screen.Item?
        var movedOn = false     // The page may have changed, so the numbers can't be trusted.
        var expected = screen.app?.processIdentifier
        for (index, step) in steps.enumerated() {
            if Task.isCancelled { throw Stop(message: "Stopped.") }
            if let words = progress(step) { Bubble.shared.working(words) }
            let timer = Trace.begin(.jarvis, explained(step))
            defer { Trace.end(timer) }
            let touchesScreen = switch step {
            case .click, .type, .doubleClick, .clickAt, .set, .menu: true
            case .command(.press), .command(.scroll): true
            default: false
            }
            if touchesScreen {
                let front = NSWorkspace.shared.frontmostApplication
                if let expected, front?.processIdentifier != expected { throw Stop(message: "Another app came to the front, so I stopped.") }
                if let id = front?.bundleIdentifier, offLimits.contains(id) { throw Stop(message: "I don't type or click in \(front?.localizedName ?? "that app").") }
            }
            switch step {
            case .fun, .trick, .replay: break  // Played in `run`.
            case .wait:
                screen = await settled(from: screen.address, expectingChange: movedOn)
                expected = screen.app?.processIdentifier
            case .url(let url):
                let front = NSWorkspace.shared.frontmostApplication?.bundleURL
                var browser = front.flatMap { isBrowser($0) ? $0 : nil }
                let opened = await openPage(url, called: "the page", in: &browser)
                guard opened.ok else { return opened.message }
                done.append("opened \(url.absoluteString.prefix(200))")
                (movedOn, expected) = (true, nil)
                if index < steps.count - 1, steps[index + 1] != .wait { screen = await settled(from: screen.address, expectingChange: true) }
            case .click(let number, let label):
                var target: Screen.Item?
                if let number {
                    if movedOn { return "The page changed, so item \(number) is out of date." }
                    guard screen.items.indices.contains(number - 1) else { return "There is no item \(number)." }
                    target = screen.items[number - 1]
                } else {
                    // Kept apart from `screen`, so later numbers still mean what Claude was shown.
                    for _ in 1...6 where target == nil {
                        let now = await Screen.read()
                        target = bestMatch(label, in: now.items.map(\.label)).flatMap { name in now.items.first { $0.label == name } }
                        if target == nil { try? await Task.sleep(for: .milliseconds(400)) }
                    }
                }
                guard let target else { return "Nothing on screen is called \"\(label)\"." }
                guard mayPress(target.label, said: said) else { throw Stop(message: "I stopped before \"\(target.label.prefix(60))\". Say \"click \(target.label.lowercased().prefix(60))\" if you want it pressed.") }
                let before = target.inPage || target.isBox ? nil : await Screen.read()
                if let before, NSWorkspace.shared.frontmostApplication?.bundleURL.map(isBrowser) != true { remember(before, "clicked \(target.label.prefix(60))") }
                if isRiskyButton(target.label) { Undo.cannotUndo("I can't take back \"\(target.label.prefix(40))\" once it's pressed.") }
                guard await Screen.press(target) else { return "\"\(target.label.prefix(60))\" couldn't be clicked." }
                if target.isBox { box = target }
                if let before, await !changed(since: before) { return unconfirmed("clicking \"\(target.label.prefix(60))\"") }
                done.append("clicked \(target.label.prefix(60))")
                try? await Task.sleep(for: .milliseconds(150))
                if !target.isBox, index < steps.count - 1 { movedOn = Clicker.pageAddress(pid: expected ?? 0) != screen.address }
            case .type(let text, let number):
                if let number {
                    if movedOn { return "The page changed, so box \(number) is out of date." }
                    guard screen.items.indices.contains(number - 1), screen.items[number - 1].isBox else { return "Item \(number) isn't a box to type in." }
                    box = screen.items[number - 1]
                    guard await Screen.press(box!) else { return "The cursor wouldn't go in that box." }
                    try? await Task.sleep(for: .milliseconds(120))
                    Keyboard.press(.selectAll)
                    try? await Task.sleep(for: .milliseconds(60))
                }
                let target = NSWorkspace.shared.frontmostApplication?.processIdentifier
                guard let target, !Screen.cursorIsInPasswordBox(target) else { throw Stop(message: "That's a password box, so I left it for you.") }
                guard await Keyboard.type(text, while: { NSWorkspace.shared.frontmostApplication?.processIdentifier == target }) else {
                    throw Stop(message: "Another app came to the front, so I stopped typing.")
                }
                if screen.address == nil { Undo.typed(in: NSWorkspace.shared.frontmostApplication) }
                done.append("typed \"\(text.prefix(60))\"")
                try? await Task.sleep(for: .milliseconds(150))
            case .doubleClick(let number):
                guard !movedOn, screen.items.indices.contains(number - 1) else { return "There is no item \(number) now." }
                let target = screen.items[number - 1], before = await Screen.read()
                guard mayPress(target.label, said: said) else { throw Stop(message: "I stopped before \"\(target.label.prefix(60))\".") }
                guard await Screen.press(target, clicks: 2) else { return "\"\(target.label.prefix(60))\" couldn't be opened." }
                guard await changed(since: before) else { return unconfirmed("opening \"\(target.label.prefix(60))\"") }
                done.append("opened \(target.label.prefix(60))")
            case .clickAt(let x, let y):
                guard !movedOn, let picture = screen.picture else { return "There is no up-to-date picture to click in." }
                let point = CGPoint(x: picture.frame.minX + CGFloat(x) * picture.scale, y: picture.frame.minY + CGFloat(y) * picture.scale)
                guard picture.frame.contains(point) else { return "That place is outside the window." }
                await LiveWindow.stepAside(for: point)
                let name = Screen.name(at: point), before = await Screen.read()
                guard mayPress(name, said: said), !Screen.isPasswordBox(at: point) else { throw Stop(message: "I stopped before \"\(name.prefix(60))\". That one's yours to press.") }
                remember(before, "clicked \(name.isEmpty ? "at \(x), \(y)" : name.prefix(60).description)")
                if isRiskyButton(name) { Undo.cannotUndo("I can't take back \"\(name.prefix(40))\" once it's pressed.") }
                guard await Screen.click(at: point) else { return "Something else is covering that place." }
                guard await changed(since: before) else { return unconfirmed("clicking at \(x), \(y)") }
                done.append("clicked \(name.isEmpty ? "in the window" : name.prefix(60).description)")
            case .set(let number, let level):
                guard !movedOn, screen.items.indices.contains(number - 1) else { return "There is no item \(number) now." }
                remember(screen, "moved the slider \(screen.items[number - 1].label.prefix(40)) to \(Int(level))%")
                guard await Screen.set(screen.items[number - 1], to: level) else { return "That slider didn't move to \(Int(level))%." }
                done.append("set \(screen.items[number - 1].label.prefix(40)) to \(Int(level))%")
            case .menu(let path):
                guard mayPress(path.last ?? "", said: said) else { throw Stop(message: "I stopped before \"\(path.last ?? "")\". That one's yours to choose.") }
                remember(screen, "chose the menu item \(path.joined(separator: " > "))")
                guard let front = NSWorkspace.shared.frontmostApplication, Screen.chooseMenu(path, pid: front.processIdentifier) else {
                    return "There's no menu item \(path.joined(separator: " > ")) that can be used now."
                }
                done.append("chose \(path.joined(separator: " > "))")
                try? await Task.sleep(for: .milliseconds(300))
            case .settings(let page):
                let address = settingsURL(page + " settings") ?? URL(string: "x-apple.systempreferences:")!
                guard NSWorkspace.shared.open(address) else { return "System Settings wouldn't open." }
                done.append("opened \(page) settings")
                (movedOn, expected) = (true, nil)
                // It can open behind whatever is in front.
                for _ in 1...15 {
                    if let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").first,
                       await Windows.bringForward(app) { break }
                    try? await Task.sleep(for: .milliseconds(200))
                }
                try? await Task.sleep(for: .milliseconds(400))
            case .command(.press(.enter)):
                let inCalculator = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.calculator"
                guard mayPressReturn(in: box?.label, isSearchBox: box?.isSearchBox ?? inCalculator, said: said) else {
                    throw Stop(message: "It's typed and ready. Say \"press enter\" to send it.")
                }
                if said.lowercased().contains(#/\b(send|post|submit|reply)\b/#) { Undo.cannotUndo("That's been sent, so I can't take it back.") }
                Keyboard.press(.enter)
                movedOn = true
            case .command(.quit(let name)) where !said.lowercased().contains(#/\b(close|quit|exit|shut|kill|stop)\b/#):
                return "The user didn't ask to close \(name)."
            case .command(let command):
                var used: URL?
                let result = await perform([command], config: config, searchedBefore: nil, app: &used)
                done.append(result.isEmpty ? "\(command)" : result)
                if case .open = command { (movedOn, expected) = (true, nil); try? await Task.sleep(for: .milliseconds(300)) }
            }
        }
        return nil
    }

    private static func unconfirmed(_ action: String) -> String {
        "After \(action), nothing in the list changed. It may not have worked, or may already have been that way. Check the picture, and try another way if needed."
    }

    /// Waits for a page to arrive and stop changing, then returns what's on it.
    private static func settled(from old: URL?, expectingChange: Bool, withPicture: Bool = false) async -> Screen {
        let start = Date()
        var before = await Screen.read()
        while Date().timeIntervalSince(start) < 6, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(300))
            let now = await Screen.read()
            let arrived = !expectingChange || now.address != old || Date().timeIntervalSince(start) > 3
            if arrived, now.address == before.address, now.items.count > 3, abs(now.text.count - before.text.count) < 200 { return withPicture && now.address == nil ? await Screen.read(withPicture: true) : now }
            before = now
        }
        return withPicture ? await Screen.read(withPicture: true) : before
    }
}
