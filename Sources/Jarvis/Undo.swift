import AppKit
import JarvisCore

/// Remembers how to put back whatever the last request changed.
@MainActor
enum Undo {
    /// Returns what went wrong, or nil if it's been put back.
    typealias PutBack = () async -> String?

    private final class OpenedPage {
        let browser: URL, asked: URL, tabsBefore: Int
        /// Where it ended up, if the site sent it on to another address.
        var landed: URL?
        init(_ browser: URL, asked: URL, tabsBefore: Int) { (self.browser, self.asked, self.tabsBefore) = (browser, asked, tabsBefore) }
    }

    private static var entries: [(what: String, putBack: PutBack)] = []
    private static var cannot: String?
    /// Claude's own words for what it put back.
    static var putBackWords = ""
    private static var at = Date.distantPast
    private static var isNewRequest = false, isPuttingBack = false
    private static var page: OpenedPage?
    private static let memory: TimeInterval = 10 * 60

    /// Earlier changes are only forgotten once this request changes something itself.
    static func begin() { (isNewRequest, page) = (true, nil) }

    private static func startAfresh() {
        if isNewRequest { (entries, cannot, isNewRequest) = ([], nil, false) }
        at = Date()
    }

    static func add(_ what: String, _ putBack: @escaping PutBack) {
        guard !isPuttingBack else { return }
        startAfresh()
        entries.append((what, putBack))
    }

    /// For things that can't be taken back, so "undo that" doesn't quietly undo something older.
    static func cannotUndo(_ why: String) {
        guard !isPuttingBack else { return }
        startAfresh()
        cannot = why
    }

    static var hasSomething: Bool { (!entries.isEmpty || cannot != nil) && Date().timeIntervalSince(at) < memory }

    static func run() async -> String {
        if let why = cannot { Report.failed = true; (entries, cannot) = ([], nil); return why }
        (isPuttingBack, putBackWords) = (true, "")
        defer { isPuttingBack = false }
        let todo = entries.reversed()
        entries = []
        var done: [String] = [], problems: [String] = []
        for entry in todo {
            if Task.isCancelled { return "Stopped." }
            if let problem = await entry.putBack() { problems.append(problem) } else if !entry.what.isEmpty { done.append(entry.what) }
        }
        Report.failed = !problems.isEmpty
        let undone = done.isEmpty ? "" : "Undone: \(done.joined(separator: ", "))."
        return [undone, putBackWords, problems.joined(separator: " ")].filter { !$0.isEmpty }.joined(separator: " ")
    }

    // MARK: Pages

    /// A page Jarvis opened gets closed again, but only while it's still the one showing.
    static func openedPage(_ address: URL, in browser: URL, tabsBefore: Int) {
        guard !isPuttingBack else { return }
        let opened = OpenedPage(browser, asked: address, tabsBefore: tabsBefore)
        page = opened
        noteLanding(opened)
        add("opening the page") {
            guard let now = await showing(in: browser) else { return "I couldn't tell which page is showing, so I left it open." }
            guard isSamePage(now, opened.asked) || opened.landed.map({ isSamePage(now, $0) }) == true else {
                return "You've moved on from the page I opened, so I left it."
            }
            guard let app = running(browser), await Windows.bringForward(app) else { return "I couldn't get back to the browser." }
            return await Windows.closeTab(app.processIdentifier) ? nil : "The page hasn't closed."
        }
    }

    /// Notes where a site sent the page on to, such as bbc.com to bbc.co.uk. Only with a new tab open, so it can't be one of the user's own pages.
    private static func noteLanding(_ opened: OpenedPage) {
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard page === opened, tabCount(in: opened.browser) > opened.tabsBefore, let now = await showing(in: opened.browser), page === opened else { return }
            opened.landed = now
        }
    }

    static func tabCount(in browser: URL) -> Int { running(browser).map { Windows.tabCount($0.processIdentifier) } ?? 0 }

    private static func running(_ app: URL) -> NSRunningApplication? {
        NSWorkspace.shared.runningApplications.first { $0.bundleURL?.standardizedFileURL == app.standardizedFileURL }
    }

    private static func showing(in browser: URL) async -> URL? {
        guard let app = running(browser) else { return nil }
        // A page that's still loading may have nothing in the address bar yet.
        for _ in 1...5 {
            if let address = Clicker.pageAddress(pid: app.processIdentifier) ?? Clicker.addressBar(pid: app.processIdentifier) { return address }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return nil
    }

    // MARK: Keyboard actions

    static func pressed(_ shortcut: Shortcut) {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        func again(_ what: String, _ back: Shortcut) {
            add(what) {
                guard await Windows.bringForward(app) else { return "I couldn't get back to \(app.localizedName ?? "that app")." }
                Keyboard.press(back)
                return nil
            }
        }
        switch shortcut {
        case .paste, .cut, .deleteBack: again("that edit", .undo)
        case .undo: again("the undo", .redo)
        case .redo: again("the redo", .undo)
        case .newTab: again("the new tab", .closeTab)
        case .closeTab: again("closing the tab", .reopenTab)
        case .reopenTab: again("reopening the tab", .closeTab)
        case .fullScreen: again("full screen", .fullScreen)
        case .zoomIn: again("zooming in", .zoomOut)
        case .zoomOut: again("zooming out", .zoomIn)
        case .minimise: Windows.rememberMinimised(app)
        case .enter: cannotUndo("Pressing enter can't be undone.")
        default: break
        }
    }

    static func typed(in app: NSRunningApplication?) {
        guard let app else { return }
        add("the typing") {
            guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else {
                return "You've moved to another app, so I left the typing in \(app.localizedName ?? "the last one")."
            }
            Keyboard.press(.undo)
            return nil
        }
    }
}

/// Whether the current request hit a problem, for the bubble and for deciding what to read aloud.
@MainActor
enum Report { static var failed = false, answered = false }
