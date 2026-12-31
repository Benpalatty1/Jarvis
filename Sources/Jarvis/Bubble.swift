import AppKit
import Observation
import SwiftUI

/// The small bubble at the top of the screen that shows what Jarvis heard and what it's doing.
@MainActor @Observable
final class Bubble {
    static let shared = Bubble()
    enum State { case hidden, listening, working, done, problem, answer, fun }

    private(set) var state = State.hidden
    private(set) var heard = ""
    private(set) var text = ""
    @ObservationIgnored private var panel: NSPanel?
    @ObservationIgnored private var hiding: Task<Void, Never>?

    func listening() { show(.listening, "Listening…", heard: "") }
    func working(_ words: String, heard: String? = nil) {
        if Task.isCancelled { return }  // Something stopping mustn't cover up "Cancelled" or a newer request.
        show(.working, words, heard: heard)
    }

    /// The result stays up long enough to read. With nothing to say, it's just a quick tick.
    func finish(_ result: String, failed: Bool, answered: Bool) {
        show(failed ? .problem : answered ? .answer : .done, result.isEmpty ? "Done" : result)
        let words = Double(result.split(separator: " ").count)
        hide(after: result.isEmpty ? 1.2 : min(max(2.5, 1.2 + words * 0.32), 12))
    }

    func hide(after seconds: Double = 0) {
        hiding?.cancel()
        hiding = Task {
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) { state = .hidden }
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled { panel?.orderOut(nil) }
        }
    }

    private func show(_ new: State, _ words: String, heard: String? = nil) {
        hiding?.cancel()
        let panel = panel ?? makePanel()
        self.panel = panel
        // On whichever screen the pointer is on, just under the menu bar.
        if state == .hidden || !panel.isVisible, let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main {
            panel.setFrameOrigin(NSPoint(x: screen.visibleFrame.midX - panel.frame.width / 2, y: screen.visibleFrame.maxY - panel.frame.height - 6))
        }
        panel.orderFrontRegardless()
        withAnimation(.spring(duration: 0.28)) {
            state = new
            text = words
            if let heard { self.heard = heard }
        }
    }

    var view: NSView? { panel?.contentView }

    /// Steps out of sight while an animation draws the rectangle instead.
    var isOnStage = false { didSet { panel?.alphaValue = isOnStage ? 0 : 1 } }
    var screen: NSScreen? { panel?.screen }

    /// The middle of the visible part, measured from the top left as clicks are.
    var centre: CGPoint {
        guard let frame = panel?.frame, let main = NSScreen.screens.first else { return .zero }
        return CGPoint(x: frame.midX, y: main.frame.maxY - frame.maxY + 28)
    }

    /// It never takes clicks or the keyboard, so it can't get in the way of the app underneath.
    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 520, height: 190), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: BubbleView(bubble: self))
        return panel
    }
}

private struct BubbleView: View {
    var bubble: Bubble

    var body: some View {
        VStack {
            if bubble.state != .hidden {
                BubbleCard(state: bubble.state, heard: bubble.heard, text: bubble.text)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20).padding(.top, 4)
        .frame(width: 520, height: 190)
    }
}

/// The rectangle itself.
struct BubbleCard: View {
    var state: Bubble.State, heard: String, text: String

    var body: some View {
        HStack(alignment: heard.isEmpty ? .center : .top, spacing: 12) {
            icon.font(.system(size: 20, weight: .semibold)).frame(width: 26, height: 24)
            VStack(alignment: .leading, spacing: 3) {
                if !heard.isEmpty {
                    Text("“\(heard)”").font(.system(size: 12)).foregroundStyle(.white.opacity(0.65)).lineLimit(2)
                }
                Text(text).font(.system(size: 14, weight: .medium)).foregroundStyle(.white).lineLimit(5)
                    .contentTransition(.opacity)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 18).padding(.vertical, 12)
        .background(.black.opacity(0.86), in: .rect(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.14)))
        .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
    }

    @ViewBuilder private var icon: some View {
        switch state {
        case .listening: Image(systemName: "waveform").foregroundStyle(.cyan).symbolEffect(.variableColor.iterative, options: .repeating)
        case .working: Image(systemName: "ellipsis").foregroundStyle(.cyan).symbolEffect(.variableColor.iterative, options: .repeating)
        case .problem: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
        case .answer: Image(systemName: "text.bubble.fill").foregroundStyle(.cyan)
        case .fun: Image(systemName: "sparkles").foregroundStyle(.yellow)
        case .done, .hidden: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        }
    }
}
