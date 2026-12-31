import AppKit
import JarvisCore
import SwiftUI

/// The window at the side of the screen that shows what Jarvis is doing as it does it.
@MainActor
enum LiveWindow {
    private static var panel: NSPanel?

    static func show(unseen: Bool = false) {
        let panel = panel ?? make()
        self.panel = panel
        if unseen { panel.alphaValue = 0; panel.ignoresMouseEvents = true }
        panel.orderFrontRegardless()
    }

    static var view: NSView? { panel?.contentView }
    /// Its middle, measured from the top left of the main screen as clicks are.
    static var centre: CGPoint? {
        guard let panel, let main = NSScreen.screens.first else { return nil }
        return CGPoint(x: panel.frame.midX, y: main.frame.maxY - panel.frame.midY)
    }
    /// Whether a click at a point would land on this window as things are, for checking `stepAside`.
    static func catches(at point: CGPoint) -> Bool {
        guard let panel, let main = NSScreen.screens.first else { return false }
        return NSWindow.windowNumber(at: CGPoint(x: point.x, y: main.frame.maxY - point.y), belowWindowWithWindowNumber: 0) == panel.windowNumber
    }
    static func toggle() { if panel?.isVisible == true { panel?.orderOut(nil) } else { show() } }

    /// Lets a click of Jarvis's own reach the app underneath, for the next second.
    static func stepAside(for point: CGPoint) async {
        guard let panel, panel.isVisible, let main = NSScreen.screens.first,
              panel.frame.contains(CGPoint(x: point.x, y: main.frame.maxY - point.y)) else { return }
        let already = panel.ignoresMouseEvents
        panel.ignoresMouseEvents = true
        stepBack?.cancel()
        stepBack = Task { try? await Task.sleep(for: .seconds(1)); if !Task.isCancelled { panel.ignoresMouseEvents = false } }
        // The rest of the Mac hears about it only once the main thread is free, about 35 ms later.
        if !already { try? await Task.sleep(for: .milliseconds(100)) }
    }
    private static var stepBack: Task<Void, Never>?

    /// It never takes the keyboard, so clicking in it doesn't take you out of the app you're using.
    private static func make() -> NSPanel {
        let screen = NSScreen.main?.visibleFrame ?? .zero, size = NSSize(width: 330, height: min(620, screen.height * 0.72))
        let panel = NSPanel(contentRect: NSRect(origin: NSPoint(x: screen.maxX - size.width - 12, y: screen.midY - size.height / 2), size: size),
                            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "Jarvis live"
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.minSize = NSSize(width: 270, height: 200)
        panel.contentView = NSHostingView(rootView: LiveView())
        panel.setFrameAutosaveName("live")
        return panel
    }
}

struct LiveView: View {
    var trace = Trace.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Spacer().frame(width: 52)  // Room for the close button.
                Circle().fill(busy ? .cyan : .green).frame(width: 8, height: 8)
                Text(busy ? "Working…" : "Ready").font(.system(size: 13, weight: .semibold))
                Spacer()
                Button { ControlWindow.show() } label: { Image(systemName: "macwindow") }.help("Open the Jarvis app")
                Button { Trace.clear() } label: { Image(systemName: "trash") }.help("Clear the list")
            }
            .buttonStyle(.borderless).padding(.horizontal, 12).frame(height: 38)
            Divider()
            RunList(trace: trace)
        }
        .background(.ultraThickMaterial)
        .ignoresSafeArea()
    }

    private var busy: Bool { trace.runs.last?.state == .running }
}

/// Every instruction since Jarvis opened, newest first. The newest is open; click any other to see it.
struct RunList: View {
    var trace: Trace
    @State private var toggled: Set<UUID> = []

    var body: some View {
        if trace.runs.isEmpty {
            ContentUnavailableView("Nothing yet", systemImage: "waveform", description: Text("Hold Control and speak. Each step shows here as it happens."))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(trace.runs.reversed()) { run in
                        let isOpen = (run.id == trace.runs.last?.id) != toggled.contains(run.id)
                        RunCard(run: run, isOpen: isOpen) { toggled.formSymmetricDifference([run.id]) }
                    }
                }
                .padding(10)
            }
        }
    }
}

private struct RunCard: View {
    var run: RunLog, isOpen: Bool, toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: toggle) {
                HStack(alignment: .top, spacing: 8) {
                    icon.frame(width: 16, height: 17)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(run.heard.isEmpty ? "Listening to you…" : "“\(run.heard)”").font(.system(size: 13, weight: .semibold)).lineLimit(isOpen ? 6 : 2)
                            .multilineTextAlignment(.leading)
                        HStack(spacing: 5) {
                            ForEach(minds, id: \.self) { Chip(who: $0) }
                            Spacer(minLength: 0)
                            Text(run.took.map(seconds) ?? "").font(.system(size: 11).monospacedDigit()).foregroundStyle(.secondary)
                        }
                    }
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isOpen ? 90 : 0)).padding(.top, 3)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            if isOpen {
                VStack(alignment: .leading, spacing: 9) { ForEach(run.steps) { StepRow(step: $0) } }
                if run.state != .running {
                    Divider()
                    HStack(alignment: .top) {
                        Text(run.result.isEmpty ? "Done" : run.result).font(.system(size: 12)).foregroundStyle(run.state == .done ? .primary : Color.orange).textSelection(.enabled)
                        Spacer()
                        Button { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(run.text, forType: .string) } label: { Image(systemName: "doc.on.doc") }
                            .buttonStyle(.borderless).help("Copy these details")
                    }
                }
            }
        }
        .padding(11)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 12))
        .animation(.easeOut(duration: 0.18), value: isOpen)
    }

    private var minds: [RunLog.Who] {
        let used = [RunLog.Who.macAI, .claude].filter { who in run.steps.contains { $0.who == who } }
        return used.isEmpty ? [.jarvis] : used
    }

    @ViewBuilder private var icon: some View {
        switch run.state {
        case .running: ProgressView().controlSize(.small)
        case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed: Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.orange)
        case .cancelled: Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
        }
    }
}

private struct StepRow: View {
    var step: RunLog.Step
    @State private var showsMore = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            RoundedRectangle(cornerRadius: 2).fill(step.who.colour).frame(width: 3)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(step.who.rawValue).font(.system(size: 10, weight: .bold)).foregroundStyle(step.who.colour)
                    Spacer()
                    if let took = step.took { if took >= 0.01 { Text(seconds(took)).font(.system(size: 10).monospacedDigit()).foregroundStyle(.secondary) } }
                    else { ProgressView().controlSize(.mini) }
                }
                Text(step.title).font(.system(size: 12, weight: .medium))
                if !step.detail.isEmpty {
                    Text(step.detail).font(.system(size: 11)).foregroundStyle(step.ok ? Color.secondary : .orange).textSelection(.enabled).lineLimit(8)
                }
                if !step.more.isEmpty {
                    Button(showsMore ? "Hide the full text" : "Show the full text") { showsMore.toggle() }.buttonStyle(.link).font(.system(size: 11))
                    if showsMore {
                        ScrollView { Text(step.more).font(.system(size: 10, design: .monospaced)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding(6) }
                            .frame(maxHeight: 220).background(.black.opacity(0.25), in: .rect(cornerRadius: 6))
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct Chip: View {
    var who: RunLog.Who
    var body: some View {
        Text(who.rawValue).font(.system(size: 10, weight: .bold)).foregroundStyle(who.colour)
            .padding(.horizontal, 7).padding(.vertical, 2).background(who.colour.opacity(0.18), in: .capsule)
    }
}

private func seconds(_ time: Double) -> String { String(format: "%.1fs", time) }

extension RunLog.Who {
    var colour: Color {
        switch self {
        case .handy: .pink
        case .jarvis: .cyan
        case .macAI: .green
        case .claude: .orange
        }
    }
}
