import AppKit
import JarvisCore
import SwiftUI

/// Jarvis's own app window. Jarvis has a Dock icon while it's open and none the rest of the time.
@MainActor
enum ControlWindow {
    enum Page: String, CaseIterable, Identifiable {
        case home = "Home", fun = "Fun", shortcuts = "My shortcuts", about = "About me", accounts = "Email & Spotify", general = "Settings", setup = "Check setup"
        var id: Self { self }
        var symbol: String {
            switch self {
            case .home: "waveform"
            case .fun: "party.popper"
            case .shortcuts: "bolt"
            case .about: "person"
            case .accounts: "envelope"
            case .general: "gearshape"
            case .setup: "checkmark.shield"
            }
        }
    }
    @Observable final class Choice { var page: Page? = .home }
    static let choice = Choice()

    private static var window: NSWindow?
    private static let closing = Closing()
    static var view: NSView? { window?.contentView?.superview }

    /// `unseen` is for taking pictures of it without getting in anyone's way.
    static func show(unseen: Bool = false) {
        let window = window ?? {
            let new = NSWindow(contentViewController: NSHostingController(rootView: ControlView(choice: choice)))
            new.title = "Jarvis"
            new.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            new.setContentSize(NSSize(width: 860, height: 620))
            new.isReleasedWhenClosed = false
            new.delegate = closing
            new.center()
            new.setFrameAutosaveName("app")
            return new
        }()
        self.window = window
        if unseen { window.alphaValue = 0; window.ignoresMouseEvents = true; window.orderBack(nil); return }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private final class Closing: NSObject, NSWindowDelegate {
        func windowWillClose(_ notification: Notification) { NSApp.setActivationPolicy(.accessory) }
    }
}

private struct ControlView: View {
    @Bindable var choice: ControlWindow.Choice
    @State private var settings = Settings.shared

    var body: some View {
        NavigationSplitView {
            List(ControlWindow.Page.allCases, selection: $choice.page) { Label($0.rawValue, systemImage: $0.symbol).tag($0) }
                .navigationSplitViewColumnWidth(190)
        } detail: {
            Group {
                switch choice.page ?? .home {
                case .home: HomePage()
                case .fun: FunPage(settings: settings)
                case .shortcuts: ShortcutsPage(settings: settings)
                case .about: AboutPage(settings: settings)
                case .accounts: AccountsPage(settings: settings)
                case .general: GeneralPage(settings: settings)
                case .setup: SetupPage()
                }
            }
            .navigationTitle((choice.page ?? .home).rawValue)
            .safeAreaInset(edge: .bottom) {
                if let problem = settings.problem { Label(problem, systemImage: "exclamationmark.triangle").foregroundStyle(.red).padding(8) }
            }
        }
        .frame(minWidth: 700, minHeight: 480)
    }
}

/// Type an instruction, tap a common one, and see what Jarvis has been doing.
private struct HomePage: View {
    @State private var words = ""
    @FocusState private var typing: Bool
    private let quick = [("Pause music", "playpause", "pause the music"), ("Next song", "forward.end", "next song"), ("Mute", "speaker.slash", "mute"), ("Volume 30", "speaker.wave.2", "volume 30"),
                         ("Dark mode", "moon", "dark mode"), ("Light mode", "sun.max", "light mode"), ("Open email", "envelope", "open email"), ("Undo that", "arrow.uturn.backward", "undo that")]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "waveform").font(.title2).foregroundStyle(.cyan)
                TextField("Type an instruction, or hold Control and speak", text: $words).textFieldStyle(.plain).font(.title3).focused($typing).onSubmit(send)
                Button("Do it", action: send).buttonStyle(.borderedProminent).disabled(words.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(12).background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 14))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 125), spacing: 8)], spacing: 8) {
                ForEach(quick, id: \.0) { name, symbol, said in
                    Button { AppDelegate.shared?.carryOut(said) } label: { Label(name, systemImage: symbol).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 5) }
                }
            }
            HStack {
                Text("What Jarvis has been doing").font(.headline)
                Spacer()
                Button("Older ones") { AppDelegate.shared?.showHistory() }.help("Opens the list of your last 200 instructions")
                Button("Clear") { Trace.clear() }
            }
            RunList(trace: Trace.shared).background(.quaternary.opacity(0.3), in: .rect(cornerRadius: 12))
        }
        .padding(18)
        .onAppear { typing = true }
    }

    private func send() {
        let said = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !said.isEmpty else { return }
        words = ""
        AppDelegate.shared?.carryOut(said)
    }
}

private struct FunPage: View {
    @Bindable var settings: Settings
    private let scenes = Scenes.shared
    private let tricks: [(String, String)] = [
        ("🚀", "Launch my missiles"), ("💥", "Self-destruct"), ("🫰", "Snap your fingers"), ("🦆", "Release the ducks"), ("💷", "Make it rain"), ("🛸", "Abduct me"), ("🌀", "Do a barrel roll"),
        ("🪩", "Party mode"), ("🎆", "Happy New Year"), ("🪙", "Flip a coin"), ("🎲", "Roll a dice"), ("🎱", "Magic 8 ball"), ("😂", "Tell me a joke"), ("🔥", "Roast me"),
        ("😎", "Who's your daddy?"), ("🌅", "Good morning"), ("🌙", "Goodnight"), ("❤️", "I love you"), ("🔴", "Open the pod bay doors"),
        ("🧟", "Woah, zombies!"), ("👻", "Boo!"), ("🟩", "Enter the matrix"), ("⛄️", "Let it snow"), ("⚡️", "Unlimited power"), ("🕳️", "Open a black hole"), ("🎉", "We did it!"), ("🎤", "Mic drop"),
        ("🟢", "Slime me"), ("🔨", "Smash my screen"), ("🐉", "Woah, dragons!"), ("🦈", "Shark attack!"), ("🍕", "Wow, pizza!"), ("🎁", "Surprise me"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Toggle("Play these when I say them", isOn: $settings.config.tricks).toggleStyle(.switch)
                Text("Say any of these to Jarvis, or click one to see it. Or just shout something, like “woah, robots!” or “I'm a pickle”, and Jarvis makes one up. Say “do that again” to see it again. Esc stops it.").foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                    ForEach(tricks, id: \.1) { face, said in
                        Button { AppDelegate.shared?.carryOut(said) } label: {
                            VStack(spacing: 8) {
                                Text(face).font(.system(size: 34))
                                Text("“\(said)”").font(.callout.weight(.medium)).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
                            }
                            .frame(maxWidth: .infinity).padding(12).background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 14)).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .disabled(!settings.config.tricks).opacity(settings.config.tricks ? 1 : 0.5)
                if !scenes.book.scenes.isEmpty {
                    Text("Made up for you").font(.title3.weight(.semibold)).padding(.top, 8)
                    Text("Only kept on this Mac. Right-click one to delete it.").foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 10)], spacing: 10) {
                        ForEach(scenes.book.scenes.reversed(), id: \.name) { scene in
                            Button { AppDelegate.shared?.carryOut("Do the \(scene.name) one again") } label: {
                                VStack(spacing: 8) {
                                    Text(scene.star.face ?? scene.props.first ?? "✨").font(.system(size: 34))
                                    Text(scene.name.prefix(1).uppercased() + scene.name.dropFirst()).font(.callout.weight(.medium)).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
                                }
                                .frame(maxWidth: .infinity).padding(12).background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 14)).contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .contextMenu { Button("Delete", role: .destructive) { scenes.remove(scene.name) } }
                        }
                    }
                    .disabled(!settings.config.tricks).opacity(settings.config.tricks ? 1 : 0.5)
                }
            }
            .padding(18)
        }
    }
}
