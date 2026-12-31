import AppKit
import AVFoundation
import JarvisCore
import ServiceManagement
import SwiftUI

struct GeneralPage: View {
    @Bindable var settings: Settings
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginProblem: String?

    var body: some View {
        Form {
            Section("Voice") {
                Toggle("Read answers aloud", isOn: $settings.config.speaks)
                Picker("Voice", selection: $settings.config.voice) {
                    Text("Most natural on this Mac").tag(String?.none)
                    ForEach(Voice.best, id: \.identifier) { Text(name($0)).tag(String?.some($0.identifier)) }
                }
                .disabled(!settings.config.speaks)
                HStack {
                    Text(Voice.chosen(settings.config.voice) == nil
                         ? "Quiet for now: this Mac only has robotic voices. Download a free Premium one and Jarvis will use it."
                         : "Voices marked premium or enhanced sound the most human. More are free to download.")
                        .font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    Button("Get voices…") {
                        if let page = URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent") { NSWorkspace.shared.open(page) }
                    }
                    Button("Try it") { Voice.say("Hello, this is how I'll sound.", voice: settings.config.voice) }
                        .disabled(Voice.chosen(settings.config.voice) == nil)
                }
            }
            Section("Sounds") {
                HStack {
                    Picker("Sounds", selection: $settings.config.sounds) {
                        ForEach(SoundSet.all, id: \.name) { Text("\($0.name): \($0.feel.prefix(1).lowercased() + $0.feel.dropFirst())").tag($0.name) }
                        Divider()
                        Text("Off").tag("")
                    }
                    Button("Hear them") { Sounds.demo() }.disabled(settings.config.sounds.isEmpty)
                }
            }
            Section("Fun") {
                Toggle("Play animations for things like “launch my missiles”", isOn: $settings.config.tricks)
            }
            Section("Live view") {
                HStack {
                    Toggle("Show the live view whenever Jarvis is open", isOn: $settings.config.showsLive)
                    Button("Show it now") { LiveWindow.show() }
                }
            }
            Section("Starting up") {
                Toggle("Open Jarvis when I log in", isOn: $opensAtLogin)
                    .onChange(of: opensAtLogin) { _, on in
                        guard on != (SMAppService.mainApp.status == .enabled) else { return }
                        do { try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister(); loginProblem = nil }
                        catch { loginProblem = error.localizedDescription; opensAtLogin.toggle() }
                    }
                if let loginProblem { Text(loginProblem).foregroundStyle(.red) }
            }
            Section("How to use it") {
                Text("Hold **Control** on its own, wait for the sound, speak, then let go. Press **Esc**, or hold it again, to stop whatever Jarvis is doing. Say **“undo that”** to put back the last thing it changed.")
            }
        }
        .formStyle(.grouped)
    }

    private func name(_ voice: AVSpeechSynthesisVoice) -> String {
        let accent = Locale.current.localizedString(forRegionCode: String(voice.language.suffix(2))) ?? voice.language
        let quality = voice.quality == .premium ? ", premium" : voice.quality == .enhanced ? ", enhanced" : ""
        return "\(voice.name.replacing(#/ \(.+\)/#, with: "")) (\(accent)\(quality))"
    }
}

struct ShortcutsPage: View {
    @Bindable var settings: Settings
    @State private var name = ""
    @State private var actions = ""

    var body: some View {
        Form {
            Section {
                ForEach(settings.config.routines.indices, id: \.self) { index in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("“\(settings.config.routines[index].name)”").bold()
                            Text(settings.config.routines[index].actions).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Change") {
                            let old = settings.config.routines[index]
                            (name, actions) = (old.name, old.actions)
                        }
                        DeleteButton("Delete \(settings.config.routines[index].name)") { settings.config.routines.remove(at: index) }
                    }
                }
                if settings.config.routines.isEmpty { Text("None yet.").foregroundStyle(.secondary) }
            } header: { Text("My shortcuts") } footer: {
                Text("You can also just say “when I say work mode, open Gmail and Spotify and turn the volume to 20”.").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }
            Section("Add or change one") {
                TextField("When I say", text: $name, prompt: Text("work mode"))
                TextField("Do this", text: $actions, prompt: Text("open Gmail and Spotify and turn the volume to 20"), axis: .vertical)
                Button("Save shortcut") {
                    let new = Routine(name: name.trimmed.lowercased(), actions: actions.trimmed)
                    if let index = settings.config.routines.firstIndex(where: { $0.name.lowercased() == new.name }) { settings.config.routines[index] = new }
                    else { settings.config.routines.append(new) }
                    (name, actions) = ("", "")
                }
                .disabled(name.trimmed.count < 3 || actions.trimmed.isEmpty)
            }
        }
        .formStyle(.grouped)
    }
}

struct AboutPage: View {
    @Bindable var settings: Settings
    @State private var fact = ""

    var body: some View {
        Form {
            Section {
                ForEach(settings.config.memories, id: \.self) { memory in
                    HStack {
                        Text(memory)
                        Spacer()
                        DeleteButton("Forget \(memory)") { settings.config.memories.removeAll { $0 == memory } }
                    }
                }
                if settings.config.memories.isEmpty { Text("Nothing yet.").foregroundStyle(.secondary) }
            } header: { Text("What Jarvis remembers about me") } footer: {
                Text("Kept on this Mac, and sent to Claude with any request that needs Claude. Don't put passwords or bank details here.").foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }
            Section("Add something") {
                TextField("Fact", text: $fact, prompt: Text("my postcode is…"))
                if holdsSecret(fact) { Text("That looks like a password, PIN or bank detail, so it can't be saved here.").foregroundStyle(.red) }
                Button("Remember this") {
                    settings.config.memories = adding(fact.trimmed, to: settings.config.memories)
                    fact = ""
                }
                .disabled(fact.trimmed.isEmpty || holdsSecret(fact))
            }
        }
        .formStyle(.grouped)
    }
}

struct AccountsPage: View {
    @Bindable var settings: Settings
    @State private var name = ""
    @State private var address = ""
    @State private var shortcut = ""
    @State private var spotify = ""

    var body: some View {
        Form {
            Section("People I email") {
                ForEach(settings.config.contacts.keys.sorted(), id: \.self) { person in
                    HStack {
                        Text(person).bold()
                        Text(settings.config.contacts[person] ?? "").foregroundStyle(.secondary)
                        Spacer()
                        DeleteButton("Delete \(person)") { settings.config.contacts[person] = nil }
                    }
                }
                TextField("Name, as you say it", text: $name)
                TextField("Email address", text: $address)
                Button("Add person") {
                    settings.config.contacts[name.trimmed.lowercased()] = address.trimmed
                    (name, address) = ("", "")
                }
                .disabled(name.trimmed.isEmpty || !address.trimmed.contains(#/^\S+@\S+\.\S+$/#))
            }
            Section("Spotify") {
                TextField("Client ID", text: $settings.config.spotifyClientID.orEmpty)
                HStack {
                    Text(spotify.isEmpty ? "Needed to play songs by name." : spotify).foregroundStyle(.secondary)
                    Spacer()
                    Button("Sign in to Spotify") {
                        guard let id = settings.config.spotifyClientID else { return }
                        spotify = "Waiting for you in the browser…"
                        Task {
                            do { try await SpotifyAuth.shared.signIn(clientID: id); spotify = "Signed in." }
                            catch { spotify = error.localizedDescription }
                        }
                    }
                    .disabled(settings.config.spotifyClientID == nil)
                }
            }
            Section("Apple Shortcuts that “run …” may start") {
                ForEach(settings.config.shortcutAllowList, id: \.self) { allowed in
                    HStack { Text(allowed); Spacer(); DeleteButton("Remove \(allowed)") { settings.config.shortcutAllowList.removeAll { $0 == allowed } } }
                }
                HStack {
                    TextField("Shortcut's name", text: $shortcut)
                    Button("Allow") { settings.config.shortcutAllowList.append(shortcut.trimmed); shortcut = "" }.disabled(shortcut.trimmed.isEmpty)
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct SetupPage: View {
    @State private var checks: [Check] = []

    struct Check: Identifiable { var id: String { name }; var name: String, ok: Bool, help: String, link: String }

    var body: some View {
        Form {
            Section {
                ForEach(checks) { check in
                    HStack {
                        Image(systemName: check.ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill").foregroundStyle(check.ok ? .green : .orange)
                        VStack(alignment: .leading) {
                            Text(check.name)
                            if !check.ok { Text(check.help).font(.callout).foregroundStyle(.secondary) }
                        }
                        Spacer()
                        if !check.ok, let url = URL(string: check.link) { Button("Open") { NSWorkspace.shared.open(url) } }
                    }
                }
                if checks.isEmpty { ProgressView() }
                Button("Check again") { checks = []; Task { checks = await Self.run() } }
            } header: { Text("What Jarvis needs") }
        }
        .formStyle(.grouped)
        .task { checks = await Self.run() }
    }

    static func run() async -> [Check] {
        let privacy = "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_"
        async let speech = Transcriber.isReady()
        async let claude = Brain.isSignedIn()
        return [
            Check(name: "Microphone", ok: AVCaptureDevice.authorizationStatus(for: .audio) == .authorized, help: "Needed to hear you.", link: privacy + "Microphone"),
            Check(name: "Accessibility", ok: AXIsProcessTrusted(), help: "Needed to notice Control, and to click and type.", link: privacy + "Accessibility"),
            Check(name: "Screen Recording", ok: CGPreflightScreenCaptureAccess(), help: "Needed to see Mac apps' windows.", link: privacy + "ScreenCapture"),
            Check(name: "Speech (Handy)", ok: await speech, help: "Get Handy and download Parakeet Unified English in it.", link: "https://handy.computer"),
            Check(name: "Claude Code, signed in", ok: await claude, help: "Install it from Anthropic and sign in with your own account. Simple commands work without it.", link: "https://code.claude.com/docs/en/setup"),
        ]
    }
}

private struct DeleteButton: View {
    var label: String, action: () -> Void
    init(_ label: String, action: @escaping () -> Void) { (self.label, self.action) = (label, action) }
    var body: some View { Button(role: .destructive, action: action) { Image(systemName: "trash") }.buttonStyle(.borderless).accessibilityLabel(label) }
}

private extension String { var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) } }

private extension Binding where Value == String? {
    var orEmpty: Binding<String> {
        Binding<String>(get: { wrappedValue ?? "" }, set: { let text = $0.trimmingCharacters(in: .whitespacesAndNewlines); wrappedValue = text.isEmpty ? nil : text })
    }
}

/// Pictures of what Jarvis shows, for checking without a screenshot.
@MainActor
enum Drawings {
    static func save(to folder: URL) async {
        func draw(_ view: NSView?, _ name: String) {
            guard let view, let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: picture)
            try? picture.representation(using: .png, properties: [:])?.write(to: folder.appending(path: name + ".png"))
        }
        let bubble = Bubble.shared
        let states: [(String, () -> Void)] = [
            ("bubble-1", { bubble.listening() }), ("bubble-2", { bubble.working("Opening autotrader.co.uk…", heard: "Find me a red BMW 3 Series under ten grand near Birmingham") }),
            ("bubble-3", { bubble.finish("Volume is 30.", failed: false, answered: false) }),
            ("bubble-4", { bubble.finish("I stopped before \"Pay now\". That one's yours to press.", failed: true, answered: false) }),
            ("bubble-5", { bubble.finish("You've got two things today: the dentist at 10, and lunch with Sam at 1.", failed: false, answered: true) }),
        ]
        for (name, show) in states { show(); bubble.view?.window?.alphaValue = 0; try? await Task.sleep(for: .milliseconds(500)); draw(bubble.view, name) }
        bubble.hide()
        ControlWindow.show(unseen: true)
        for page in ControlWindow.Page.allCases {
            ControlWindow.choice.page = page
            try? await Task.sleep(for: .seconds(page == .setup ? 5 : 0.7))
            draw(ControlWindow.view, "app-\(page.rawValue)")
        }
        let id = Trace.start()
        TraceContext.$run.withValue(id) {
            Trace.heard("Find me a red BMW 3 Series under ten grand")
            Trace.note(.handy, "Turned your voice into words", "“Find me a red BMW 3 Series under ten grand.”")
            Trace.note(.jarvis, "Not a simple one, so passing it to Claude", "My best guess was: Search Google for “red bmw 3 series under ten grand”")
            Trace.note(.claude, "Working out what to do", "Open https://www.autotrader.co.uk/car-search\nSays: “Here are the red ones.”", more: "The full message")
            Trace.note(.macAI, "Picking what “first car” means on screen", "Nothing fits", ok: false)
            _ = Trace.begin(.jarvis, "Open www.autotrader.co.uk")
        }
        LiveWindow.show(unseen: true)
        try? await Task.sleep(for: .seconds(1))
        draw(LiveWindow.view, "live")
    }

    /// A sheet of moments from each animation, for checking them by eye.
    static func tricks(to folder: URL) {
        let size = CGSize(width: 1512, height: 982)
        var scenes = Trick.allCases.filter { ![.joke, .roast, .daddy].contains($0) }.map { ($0.rawValue, Scene(result: TrickResult($0, seed: 7), heard: "Do the \($0.rawValue) one")) }
        // Every body, then every act, so nothing goes unchecked.
        let casts: [(String, String, Int, String?, String)] = [("person", "blue cape,mask", 1, nil, "💥"), ("person", "red pirate hat,beard,sword", 3, "person", "🪙"), ("person", "white", 3, nil, "🦴"), ("person", "purple wizard hat,beard,wand", 1, nil, "✨"),
            ("person", "grey antenna", 3, nil, "⚙️"), ("person", "white helmet", 2, nil, "⭐️"), ("beast", "orange stripes", 2, nil, "🐾"), ("beast", "grey trunk", 1, nil, "🥜"), ("beast", "white unicorn horn,mane", 1, nil, "🌈"), ("beast", "brown spots", 3, "beast", "🦴"),
            ("beast", "purple horns,fangs,spots", 1, nil, "👾"), ("beast", "pink wings", 3, nil, "🐽"), ("dino", "green horns,wings,spikes", 1, nil, "🔥"), ("dino", "orange stripes", 1, "person", "🦴"), ("bird", "black", 5, nil, "❄️"), ("bird", "white", 4, nil, "🥚"),
            ("fish", "grey fangs", 1, nil, "🐟"), ("fish", "orange stripes", 5, nil, "🫧"), ("octopus", "purple spots", 1, nil, "🌊"), ("snake", "green stripes", 2, nil, "🥚"), ("bug", "black spots", 3, nil, "🕸️"), ("bug", "yellow wings,stripes", 5, nil, "🌼"), ("bug", "red", 2, nil, "🐚"),
            ("🥒", "green sunglasses", 3, nil, "🥒"), ("🍔", "yellow", 1, "🍟", "🍟"), ("🏎️", "red wheels", 1, "🚓", "💨")]
        let middles = Act.allCases.filter { $0.part == .middle }, entrances = Act.allCases.filter { $0.part == .entrance }, exits = Act.allCases.filter { $0.part == .exit }
        for (i, cast) in casts.enumerated() {
            let extras = cast.1.split(separator: " ", maxSplits: 1), isThing = Player.Body(rawValue: cast.0) == nil, look = extras.count > 1 ? extras[1].components(separatedBy: ",") : []
            guard let star = Player(body: isThing ? "thing" : cast.0, colour: String(extras[0]), extras: look, face: isThing ? cast.0 : "") else { continue }
            let foe = cast.3.flatMap { $0 == "person" ? Player(body: "person", colour: "orange") : $0 == "beast" ? Player(body: "beast", colour: "orange", extras: ["stripes"]) : Player(body: "thing", colour: "blue", extras: $0 == "🚓" ? ["wheels"] : [], face: $0) }
            let fire: [Act] = star.has(.wings) && star.body == .dino ? [.breatheFire, .eat] : [middles[(i * 2 + 7) % middles.count], middles[(i * 2 + 8) % middles.count]]
            let acts: [Act] = foe != nil ? [i % 2 == 0 ? .fight : .chase, .fight] : fire, natural = star.body == .fish || star.has(.wings)
            let fresh = Fresh(star: star, count: cast.2, foe: foe, props: cast.4, acts: (natural ? [] : [entrances[i % entrances.count] == .swimIn ? .walkIn : entrances[i % entrances.count]]) + acts + (natural ? [] : [exits[i % exits.count] == .swimOff ? .walkOff : exits[i % exits.count]]),
                              sky: Fresh.Sky.allCases[i % 10].rawValue, say: "Something made up.", seed: 40 + i)
            var scene = Scene(result: TrickResult(.hearts, seed: 0), heard: "Woah!", fresh: fresh); scene.window = CGRect(x: 260, y: 60, width: 900, height: 700)
            scenes.append((String(format: "fresh-%02d-", i) + cast.0, scene))
        }
        for (name, scene) in scenes {
            let sheet = VStack(spacing: 6) {
                ForEach(0..<4) { row in
                    HStack(spacing: 6) {
                        ForEach(0..<3) { column in
                            let time = scene.length * (Double(row * 3 + column) + 0.4) / 12
                            SceneView(scene: scene, time: time).frame(width: size.width, height: size.height)
                                .background(LinearGradient(colors: [Color(red: 0.2, green: 0.35, blue: 0.6), Color(red: 0.55, green: 0.45, blue: 0.65)], startPoint: .top, endPoint: .bottom)).clipped()
                                .scaleEffect(1 / 2.6).frame(width: size.width / 2.6, height: size.height / 2.6)
                        }
                    }
                }
            }
            guard let image = ImageRenderer(content: sheet).cgImage else { continue }
            try? NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.8])?.write(to: folder.appending(path: name + ".jpg"))
        }
    }
}
