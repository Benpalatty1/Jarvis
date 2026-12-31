import AppKit
import AVFoundation
import JarvisCore
import SwiftUI

/// Plays the fun animations over the whole screen. They're only pictures: clicks and typing go straight through.
@MainActor
final class Stage {
    static let shared = Stage()
    private var window: NSPanel?
    private var player: AVAudioPlayer?
    private var last: [Trick: String] = [:]

    /// Returns what Jarvis says at the end. Stops at once if the request is cancelled.
    func play(_ trick: Trick) async -> String {
        Report.answered = true
        var result = TrickResult(trick, seed: .random(in: 0..<1_000_000))
        // Never the same joke twice in a row. The coin, dice and ball are left to chance.
        while [.joke, .roast].contains(trick), result.words == last[trick] { result = TrickResult(trick, seed: .random(in: 0..<1_000_000)) }
        last[trick] = result.words

        if trick == .joke { Bubble.shared.working(result.opening) }
        let isDrawn = ![.joke, .roast, .daddy].contains(trick) && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        await show(isDrawn ? Scene(result: result, heard: Bubble.shared.heard) : nil, for: isDrawn ? trick.length : trick == .joke ? 2 : 0) { Soundtrack.samples(for: trick) }
        return result.words
    }

    /// Plays something made up on the spot.
    func play(_ fresh: Fresh) async -> String {
        Report.answered = true
        let isDrawn = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // The result isn't used, because the made-up scene is drawn instead.
        await show(isDrawn ? Scene(result: TrickResult(.hearts, seed: 0), heard: Bubble.shared.heard, fresh: fresh) : nil, for: isDrawn ? fresh.length : 0) { Soundtrack.samples(for: fresh) }
        return fresh.say
    }

    private func show(_ scene: Scene?, for length: Double, sound samples: @escaping @Sendable () -> [Double]) async {
        let sound = Settings.shared.config.sounds.isEmpty ? nil : await Task.detached { wavFile(samples()) }.value
        if Task.isCancelled { return }
        if let scene {
            Bubble.shared.working(scene.words(at: 0))
            try? await Task.sleep(for: .milliseconds(280))  // Lets the rectangle settle first.
            if Task.isCancelled { return }
            open(scene)
        }
        player = sound.flatMap { try? AVAudioPlayer(data: $0) }
        player?.play()
        if length > 0 { try? await Task.sleep(for: .seconds(length)) }
        if Task.isCancelled { player?.stop() }
        if scene != nil { close() }
    }

    private func open(_ scene: Scene) {
        close()
        guard let screen = Bubble.shared.screen ?? NSScreen.main else { return }
        let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        var scene = scene
        scene.top = screen.frame.maxY - screen.visibleFrame.maxY + 10
        scene.middle = screen.visibleFrame.midX - screen.frame.minX
        scene.window = Self.frontWindow(on: screen)
        let start = Date()
        panel.contentView = NSHostingView(rootView: TimelineView(.animation) { SceneView(scene: scene, time: $0.date.timeIntervalSince(start)) })
        panel.setFrame(screen.frame, display: true)
        panel.orderFrontRegardless()
        window = panel
        Bubble.shared.isOnStage = true
    }

    /// The biggest ordinary window belonging to the app in front. Only its position is looked at.
    private static func frontWindow(on screen: NSScreen) -> CGRect? {
        guard let app = NSWorkspace.shared.frontmostApplication?.processIdentifier, let first = NSScreen.screens.first else { return nil }
        let listed = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] ?? []
        let frames = listed.compactMap { info -> CGRect? in
            guard info[kCGWindowOwnerPID] as? pid_t == app, info[kCGWindowLayer] as? Int == 0, let bounds = info[kCGWindowBounds] as? NSDictionary else { return nil }
            return CGRect(dictionaryRepresentation: bounds)
        }
        // Windows are measured from the top left of the first screen.
        return frames.max { $0.width * $0.height < $1.width * $1.height }?.offsetBy(dx: -screen.frame.minX, dy: screen.frame.maxY - first.frame.maxY)
    }

    private func close() {
        guard let window else { return }
        self.window = nil
        Bubble.shared.isOnStage = false
        // The rectangle reappears underneath, so fading out hides the swap.
        NSAnimationContext.runAnimationGroup { $0.duration = 0.18; window.animator().alphaValue = 0 } completionHandler: { MainActor.assumeIsolated { window.close() } }
    }
}

struct SceneView: View {
    var scene: Scene, time: Double

    var body: some View {
        Canvas { context, size in
            guard let card = context.resolveSymbol(id: "card") else { return }
            Painter(context: context, size: size, t: time, scene: scene, card: card).paint()
        } symbols: {
            BubbleCard(state: .fun, heard: scene.heard, text: scene.words(at: time)).frame(maxWidth: 480).fixedSize().tag("card")
        }
        .ignoresSafeArea()
    }
}

/// Everything needed to draw one animation.
struct Scene {
    var result: TrickResult, heard: String, fresh: Fresh? = nil
    var length: Double { fresh?.length ?? result.trick.length }
    var top = 34.0, middle = 0.0
    /// Where the window in front is, from the top left of the screen.
    var window: CGRect? = nil

    /// What the rectangle says at each moment.
    func words(at t: Double) -> String {
        if let fresh { return t < 1.4 ? ["Oh, brilliant.", "Say no more.", "Hold my charger.", "Oh, it's like that, is it?"][fresh.seed % 4] : fresh.say }
        return switch result.trick {
        case .missiles: t < 0.7 ? "3…" : t < 1.4 ? "2…" : t < 2.1 ? "1…" : t < 4.3 ? "Missiles away!" : result.words
        case .selfDestruct: t < 3 ? "Self-destruct in \(3 - Int(max(t, 0)))…" : result.words
        case .snap: t < 3 ? "If you insist…" : result.words
        case .ducks: t < 5.4 ? "Release the ducks!" : result.words
        case .money: t < 4.6 ? "Making it rain…" : result.words
        case .ufo: t < 0.8 ? "Is that a light in the sky?" : t < 4.5 ? "Heeelp!" : result.words
        case .barrelRoll: t < 1.7 ? "Hold on tight!" : result.words
        case .party: t < 7 ? "Party time!" : result.words
        case .coin: t < 1.75 ? "Flipping…" : result.words
        case .dice: t < 1.5 ? "Rolling…" : result.words
        case .eightBall: t < 2.3 ? "Shaking the ball…" : result.words
        case .podBay: t < 2.1 ? "I'm sorry. I'm afraid I can't do that." : t < 3.9 ? "Oh, go on then." : result.words
        case .zombies: t < 1.4 ? "Did you hear that?" : t < 3.4 ? "Zombies. Why is it always zombies?" : t < 5.6 ? "Act dead!" : result.words
        case .ghosts: t < 1 ? "Argh!" : t < 4.3 ? "Nope. Nope. Nope." : result.words
        case .matrix: t < 2.6 ? "Wake up…" : result.words
        case .snow: t < 4.4 ? "Wrap up warm…" : result.words
        case .storm: t < 1.2 ? "Bit cloudy, isn't it?" : t < 5 ? "Unlimited power!" : result.words
        case .blackHole: t < 1.3 ? "Are you sure about this?" : t < 4.5 ? "I regret everythiiing…" : result.words
        case .mic: t < 1.05 ? "Boom." : result.words
        case .slime: t < 4.4 ? "Eww. Eww. Eww." : result.words
        case .crack: t < 0.5 ? "Hold still…" : t < 3.4 ? "Oops." : result.words
        default: result.words
        }
    }
}
