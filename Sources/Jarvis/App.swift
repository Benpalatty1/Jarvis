import AppKit
import AVFoundation
import JarvisCore
import ServiceManagement
import UserNotifications

@main
@MainActor
enum Main {
    static func main() {
        // For checking the model from a terminal without doing anything: Jarvis --interpret "it's too loud"
        if let flag = CommandLine.arguments.firstIndex(of: "--interpret") {
            Task {
                for said in CommandLine.arguments[(flag + 1)...] { 
                    let steps = withNamesResolved(parseSteps(said))
                    let known = !steps.contains { if case .unknown = $0 { true } else { false } }
                    if known { print(said, "=> known", steps) } else { print(said, "=> model", await Interpreter.interpret(said)) }
                }
                exit(0)
            }
            dispatchMain()
        }
        // Carries out a phrase for real and prints the result: Jarvis --run "brightness 50"
        if let flag = CommandLine.arguments.firstIndex(of: "--run"), CommandLine.arguments.count > flag + 1 {
            Brain.warmUp()
            Task { @MainActor in
                // Several phrases in a row are a conversation: Jarvis --run "vue cinemas" "avengers tickets"
                for said in CommandLine.arguments[(flag + 1)...] {
                    let start = Date()
                    let result = await respond(to: said)
                    Bubble.shared.finish(result, failed: Report.failed, answered: Report.answered)
                    print(CommandLine.arguments.count > flag + 2 ? "\(said) => \(result) (\(String(format: "%.1fs", Date().timeIntervalSince(start))))" : result)
                    if CommandLine.arguments.count > flag + 2 { try? await Task.sleep(for: .seconds(3)) }
                }
                exit(0)
            }
            // A real event loop, because macOS only updates which app is in front for apps that have one.
            NSApplication.shared.setActivationPolicy(.accessory)
            NSApplication.shared.run()
        }
        // Lists what Jarvis sees in a running app: Jarvis --look 1234
        if CommandLine.arguments.contains("--look"), let pid = CommandLine.arguments.last.flatMap(pid_t.init) {
            print(Clicker.look(pid: pid))
            for menu in Windows.menuTitles(in: pid) { print("menu:", menu) }
            Task {
                if let screen = try? await ScreenReader.capture(pid: pid) { print("words:", await ScreenReader.words(in: screen.image)) }
                exit(0)
            }
            dispatchMain()
        }
        // Prints the front window as Claude is shown it: Jarvis --screen
        if CommandLine.arguments.contains("--screen") {
            Task { @MainActor in
                let start = Date(), screen = await Screen.read()
                print(screen.description, String(format: "\n(%.2fs)", Date().timeIntervalSince(start)))
                exit(0)
            }
            NSApplication.shared.setActivationPolicy(.accessory)
            NSApplication.shared.run()
        }
        // Says what it would click in a picture: Jarvis --see chat.png "person saying hi"
        if let flag = CommandLine.arguments.firstIndex(of: "--see"), CommandLine.arguments.count > flag + 2 {
            Task {
                let file = NSImage(contentsOfFile: CommandLine.arguments[flag + 1])
                await ScreenReader.warmUp()
                for said in CommandLine.arguments[(flag + 2)...] {
                    guard let image = file?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { break }
                    let start = Date()
                    let finding = try? await ScreenReader.find(said, in: image)
                    print(said, "=>", finding.map { "\($0)" } ?? "failed", String(format: "%.2fs", Date().timeIntervalSince(start)))
                }
                exit(0)
            }
            dispatchMain()
        }
        // Likewise for drafts: Jarvis --draft Sam "I'll be late"
        if let flag = CommandLine.arguments.firstIndex(of: "--draft"), CommandLine.arguments.count > flag + 2 {
            Task {
                let draft = await EmailWriter.write(to: CommandLine.arguments[flag + 1], message: CommandLine.arguments[flag + 2])
                print("Subject: \(draft.subject)\n\(draft.body)\n---")
                exit(0)
            }
            dispatchMain()
        }
        // Shows the bubble, then says which app a click in the middle of it would reach, and speaks: Jarvis --under-bubble
        if CommandLine.arguments.contains("--under-bubble") {
            Task { @MainActor in
                LiveWindow.show()
                try? await Task.sleep(for: .seconds(0.5))
                if let place = LiveWindow.centre {
                    let there = LiveWindow.catches(at: place)
                    await LiveWindow.stepAside(for: place)
                    print("the live view is there:", there, "| a click of Jarvis's there reaches:", Screen.owner(at: place) ?? "nothing")
                    try? await Task.sleep(for: .seconds(1.5))
                    print("a second later, your own clicks land on it again:", LiveWindow.catches(at: place))
                }
                Bubble.shared.finish("Testing the bubble and my voice.", failed: false, answered: true)
                try? await Task.sleep(for: .seconds(1))
                print("front app:", NSWorkspace.shared.frontmostApplication?.localizedName ?? "none", "| a click there reaches:", Screen.owner(at: Bubble.shared.centre) ?? "nothing")
                Voice.say("Hello, Jarvis can talk now.", voice: Settings.shared.config.voice)
                try? await Task.sleep(for: .seconds(1))
                print("speaking:", Voice.isSpeaking, "| voice:", Voice.chosen(Settings.shared.config.voice)?.name ?? "none, staying quiet")
                try? await Task.sleep(for: .seconds(2.5))
                exit(0)
            }
            NSApplication.shared.setActivationPolicy(.accessory)
            NSApplication.shared.run()
        }
        // Plays the four sounds and says whether each one really started: Jarvis --sounds
        if CommandLine.arguments.contains("--sounds") {
            Task { @MainActor in
                print("set:", Settings.shared.config.sounds)
                for cue in SoundSet.Cue.allCases {
                    Sounds.play(cue)
                    print(cue, Sounds.isPlaying ? "playing" : "SILENT")
                    try? await Task.sleep(for: .milliseconds(850))
                }
                exit(0)
            }
            NSApplication.shared.setActivationPolicy(.accessory)
            NSApplication.shared.run()
        }
        // Saves pictures of the bubble and the settings pages to a folder, to check how they look: Jarvis --draw /tmp/pictures
        if let flag = CommandLine.arguments.firstIndex(of: "--draw"), CommandLine.arguments.count > flag + 1 {
            let folder = URL(fileURLWithPath: CommandLine.arguments[flag + 1])
            Task { @MainActor in await Drawings.save(to: folder); exit(0) }
            NSApplication.shared.setActivationPolicy(.accessory)
            NSApplication.shared.run()
        }
        // Prints what each request would lead to, without doing or showing any of it: Jarvis --imagine "woah, zombies" "I'm a pickle"
        if let flag = CommandLine.arguments.firstIndex(of: "--imagine") {
            let phrases = Array(CommandLine.arguments[(flag + 1)...])
            Task { @MainActor in
                for said in phrases {
                    let start = Date()
                    if let trick = parseTrick(said) { print("BUILT IN  \(said) -> \(trick)"); continue }
                    if let scene = parseFresh(said, seed: .random(in: 0..<1_000_000)) { print("INSTANT   \(said) -> \(explained(.fun(scene))) \(scene.sky) “\(scene.say)”"); continue }
                    if isPlain(parseSteps(said)) { print("REAL      \(said) -> \(parseSteps(said).map(explained))"); continue }
                    do {
                        let claude = try Brain.startTask()
                        let plan = try await claude.ask("The user said: \"\(said)\"\n\nNow: \(Date().formatted())\n\nRecent requests:\nnone\n\nApp in front: Notes. Nothing listed on screen.")
                        claude.stop()
                        let steps = plan.steps.map { if case .fun(let s) = $0 { "FUN \(s.count)x \(s.star.colour) \(s.star.body) \(s.star.face ?? "") \(s.star.extras.map(\.rawValue)) foe:\(s.foe?.face ?? s.foe?.body.rawValue ?? "none") \(s.acts.map(\.rawValue)) \(s.sky) “\(s.say)” (\(s.name))" } else { explained($0) } }
                        print(String(format: "CLAUDE %.1fs", Date().timeIntervalSince(start)), said, "->", steps, plan.say)
                    } catch { print("PROBLEM   \(said): \(error.localizedDescription)") }
                }
                exit(0)
            }
            NSApplication.shared.setActivationPolicy(.accessory)
            NSApplication.shared.run()
        }
        // Saves sheets of moments from the animations: Jarvis --tricks /tmp/pictures
        if let flag = CommandLine.arguments.firstIndex(of: "--tricks"), CommandLine.arguments.count > flag + 1 {
            Drawings.tricks(to: URL(fileURLWithPath: CommandLine.arguments[flag + 1]))
            exit(0)
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let lastResult = NSMenuItem(title: "Hold Control and speak", action: nil, keyEquivalent: "")
    private let recorder = Recorder()
    private var earlyStart: Task<Void, Never>?
    private var current: Task<Void, Never>?
    private var currentRun: UUID?
    /// The app you were using before opening Jarvis's window, so typed instructions act there.
    private var lastApp: NSRunningApplication?
    static weak var shared: AppDelegate?
    private lazy var escape = EscapeKey { [weak self] in self?.cancel() }
    private lazy var keys = KeyMonitor { [weak self] in self?.handle($0) }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        buildMenu()
        buildMainMenu()
        followFrontApp()
        setIcon(listening: false)
        UNUserNotificationCenter.current().delegate = self
        Task {
            _ = await AVCaptureDevice.requestAccess(for: .audio)
            await followAccessibilityPermission()
        }
        // Separate, because an unanswered notification prompt must not hold up the others.
        Task { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) }
        Task { await Transcriber.warmUp() }
        Brain.warmUp()
        Sounds.prepare()
        Task.detached { await ScreenReader.warmUp() }
        if CommandLine.arguments.contains("--settings") { openSettings() }
        if Settings.shared.config.showsLive { LiveWindow.show() }
        // Does one request exactly as if it had been spoken, then quits, to try Esc: Jarvis --say "what time is it in Tokyo"
        if let flag = CommandLine.arguments.firstIndex(of: "--say"), CommandLine.arguments.count > flag + 1 {
            let words = CommandLine.arguments[flag + 1], start = Date()
            work { await self.obey(words) }
            Task {
                print("watching for Esc:", escape.isWatching)
                await current?.value
                print("ended:", (current?.isCancelled == true) ? "CANCELLED" : "finished", String(format: "after %.1fs", Date().timeIntervalSince(start)))
                try? await Task.sleep(for: .seconds(1))
                print("bubble:", Bubble.shared.state, Bubble.shared.text, "| still watching for Esc:", escape.isWatching)
                exit(0)
            }
        }
    }

    private func buildMenu() {
        let menu = NSMenu()
        menu.addItem(lastResult)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Open Jarvis…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Show or hide the live view", action: #selector(toggleLive), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Show recent commands", action: #selector(showHistory), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Jarvis", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        statusItem.menu = menu

        // On by default, but never re-enabled after the user turns it off.
        if !UserDefaults.standard.bool(forKey: "loginItemOffered") {
            UserDefaults.standard.set(true, forKey: "loginItemOffered")
            try? SMAppService.mainApp.register()
        }
    }

    private func followFrontApp() {
        lastApp = NSWorkspace.shared.frontmostApplication
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication, app != .current else { return }
            let pid = app.processIdentifier
            MainActor.assumeIsolated { AppDelegate.shared?.lastApp = NSRunningApplication(processIdentifier: pid) }
        }
    }

    /// Opening Jarvis again from Applications or the Dock shows its window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { openSettings(); return false }

    /// Does something typed or clicked in Jarvis's window, in the app you were using before.
    func carryOut(_ words: String) {
        current?.cancel()
        work { [self] in
            Trace.heard(words)
            Trace.note(.jarvis, "Typed or clicked in the Jarvis window")
            let mine = routine(for: words, in: Settings.shared.config.routines) != nil
            let justForFun = !mine && Settings.shared.config.tricks && (parseTrick(words) != nil || parseFresh(words, seed: 0) != nil || Scenes.shared.asked(words) != nil)
            if !justForFun, NSApp.isActive, let lastApp, !lastApp.isTerminated { _ = await Windows.bringForward(lastApp) }
            await obey(words)
        }
    }

    /// Without these menus, copy and paste don't work in Jarvis's window.
    private func buildMainMenu() {
        let bar = NSMenu(), first = NSMenuItem(), appMenu = NSMenu(title: "Jarvis")
        appMenu.addItem(withTitle: "Hide Jarvis", action: #selector(NSApplication.hide), keyEquivalent: "h")
        appMenu.addItem(withTitle: "Quit Jarvis", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        first.submenu = appMenu
        bar.addItem(first)
        let edit = NSMenuItem(), menu = NSMenu(title: "Edit")
        for (title, action, key) in [("Undo", Selector(("undo:")), "z"), ("Cut", #selector(NSText.cut), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
                                     ("Paste", #selector(NSText.paste), "v"), ("Select All", #selector(NSText.selectAll), "a"),
                                     ("Close", #selector(NSWindow.performClose), "w")] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        }
        edit.submenu = menu
        bar.addItem(edit)
        NSApp.mainMenu = bar
    }

    private func setIcon(listening: Bool) {
        statusItem.button?.image = NSImage(systemSymbolName: listening ? "waveform.circle.fill" : "waveform",
                                           accessibilityDescription: listening ? "Jarvis is listening" : "Jarvis")
    }

    /// Runs for the life of the app, so turning the permission off or on later is noticed.
    private func followAccessibilityPermission() async {
        // The literal value of kAXTrustedCheckOptionPrompt, which Swift 6 can't use directly.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        var trusted: Bool?
        while !Task.isCancelled {
            let now = AXIsProcessTrusted()
            if now != trusted {
                trusted = now
                if now {
                    keys.start()
                    lastResult.title = "Hold Control and speak"
                } else {
                    keys.stop()
                    show("Allow Jarvis in System Settings > Privacy & Security > Accessibility.", heard: nil)
                }
            }
            try? await Task.sleep(for: .seconds(2))
        }
    }

    private func handle(_ action: HoldDetector.Action) {
        switch action {
        case .none: break
        case .armTimer:
            Voice.stop()  // So the microphone doesn't hear Jarvis.
            // Start before the beep so the first word isn't lost, but not for a quick Control+C.
            earlyStart = Task {
                try? await Task.sleep(for: .milliseconds(150))
                if !Task.isCancelled, microphoneAllowed { _ = recorder.start() }
            }
        case .startListening:
            current?.cancel()  // Holding Control again stops whatever Jarvis is doing.
            escape.busy = false
            if let currentRun { Trace.finish(currentRun, "Stopped for something new", .cancelled) }
            startListening()
        case .cancel:
            earlyStart?.cancel()
            recorder.discard()
            Bubble.shared.hide()
            setIcon(listening: false)
        case .stopAndRun:
            setIcon(listening: false)
            Sounds.play(.heard)
            work { [self] in
                // People let go as they finish the last word.
                try? await Task.sleep(for: .milliseconds(250))
                if let wav = recorder.stop() { await run(wav) }
            }
        }
    }

    /// Does something that Esc can cancel, including reading the answer out.
    private func work(_ job: @escaping @MainActor () async -> Void) {
        if let currentRun { Trace.finish(currentRun, "Stopped for something new", .cancelled) }
        escape.busy = true
        let run = Trace.start()
        currentRun = run
        current = Task {
            await TraceContext.$run.withValue(run) { await job() }
            Trace.finish(run, "", Task.isCancelled ? .cancelled : .done)  // Only if nothing has ended it yet.
            while Voice.isSpeaking, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
            // If it was cancelled, something newer may be running.
            if !Task.isCancelled { escape.busy = false }
        }
    }

    private func cancel() {
        guard escape.busy else { return }
        escape.busy = false
        current?.cancel()
        Voice.stop()
        if let currentRun { Trace.finish(currentRun, "You pressed Esc", .cancelled) }
        lastResult.title = "Cancelled"
        Bubble.shared.finish("Cancelled", failed: true, answered: false)
    }

    private var microphoneAllowed: Bool { AVCaptureDevice.authorizationStatus(for: .audio) == .authorized }

    private func startListening() {
        guard microphoneAllowed else {
            show("Allow Jarvis in System Settings > Privacy & Security > Microphone.", heard: nil)
            return
        }
        guard recorder.isRecording || recorder.start() else {
            show("Couldn't start the microphone.", heard: nil)
            return
        }
        setIcon(listening: true)
        Bubble.shared.listening()
        Sounds.play(.listening)
    }

    private func run(_ wav: URL) async {
        do {
            Bubble.shared.working("Working out what you said…")
            let step = Trace.begin(.handy, "Turning your voice into words")
            let transcript = try await Transcriber.transcribe(wav)
            Trace.end(step, isBlank(transcript) ? "Heard no words" : "“\(transcript)”", ok: !isBlank(transcript))
            await obey(transcript)
        } catch {
            if !Task.isCancelled { Trace.finish(error.localizedDescription, .failed); show(error.localizedDescription, heard: nil) }
        }
    }

    private func obey(_ transcript: String) async {
        if Task.isCancelled { return }
        Trace.heard(isBlank(transcript) ? "(no words)" : transcript)
        Bubble.shared.working("Working on it…", heard: transcript)
        let result = await respond(to: transcript)
        History.add(heard: transcript, result: Task.isCancelled ? "Cancelled." : result)
        // A new request may have started while this one was stopping.
        if Task.isCancelled { return }
        Trace.finish(result, Report.failed ? .failed : .done)
        lastResult.title = result.isEmpty ? "Hold Control and speak" : String(result.prefix(90))
        if isBlank(transcript) { Bubble.shared.hide(); return }
        Bubble.shared.finish(result, failed: Report.failed, answered: Report.answered)
        Sounds.play(Report.failed ? .problem : .done)
        // Quick commands speak for themselves, unless something went wrong.
        let settings = Settings.shared.config
        if settings.speaks, Report.failed || Report.answered || !isInstant(parseSteps(transcript)) { Voice.say(result, voice: settings.voice) }
    }

    private func isBlank(_ transcript: String) -> Bool { !transcript.contains(where: \.isLetter) && !transcript.contains(where: \.isNumber) }

    /// For things that need sorting out. A notification too, so it's still there later.
    private func show(_ result: String, heard: String?) {
        Sounds.play(.problem)
        Bubble.shared.finish(result, failed: true, answered: false)
        lastResult.title = result
        let content = UNMutableNotificationContent()
        content.title = heard.map { "Heard: \($0)" } ?? "Jarvis"
        content.body = result
        // A fixed identifier replaces the previous notification rather than piling up.
        UNUserNotificationCenter.current().add(.init(identifier: "result", content: content, trigger: nil))
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner]
    }

    @objc func showHistory() {
        NSWorkspace.shared.open([History.url], withApplicationAt: URL(fileURLWithPath: "/System/Applications/TextEdit.app"),
                                configuration: NSWorkspace.OpenConfiguration())
    }

    @objc private func openSettings() { ControlWindow.show() }
    @objc private func toggleLive() { LiveWindow.toggle() }
}
