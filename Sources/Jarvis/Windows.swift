import AppKit
import ApplicationServices
import JarvisCore

/// Tabs, windows and switching between apps.
@MainActor
enum Windows {
    // MARK: Tabs

    static func perform(_ action: TabAction) async -> Outcome {
        guard let app = await browserInFront() else { return Outcome("No browser is open.", ok: false) }
        let pid = app.processIdentifier, name = app.localizedName ?? "the browser"
        let tabs = Self.tabs(in: pid)
        switch action {
        case .closeAll:
            guard !tabs.isEmpty else { return Outcome("\(name) has no tabs open.", ok: false) }
            let before = tabs.map(\.title)
            rememberTabs(app, count: tabs.count, what: "closing those tabs")
            if !pressMenu(["Close Window"], in: pid) { Keyboard.press(.closeWindow) }
            guard await waitUntil({ Self.tabs(in: pid).map(\.title) != before }) else {
                return Outcome("\(name) hasn't closed the window. It may be asking you something.", ok: false)
            }
            return Outcome("Closed \(tabs.count == 1 ? "the tab" : "all \(tabs.count) tabs") in that \(name) window. Say \"reopen tab\" to bring them back.")
        case .closeOthers:
            guard tabs.count > 1 else { return Outcome("There are no other tabs.") }
            rememberTabs(app, count: tabs.count, what: "closing the other tabs")
            if pressMenu(["Close Other Tabs"], in: pid), await waitUntil({ Self.tabs(in: pid).count == 1 }) {
                return Outcome("Closed the other \(tabs.count - 1) tabs.")
            }
            guard let keep = tabs.firstIndex(where: isSelected) else { return Outcome("I couldn't tell which tab you're on.", ok: false) }
            for step in 0..<(tabs.count - 1) {
                // Those before it, then those after it, checking the list again each time.
                let now = Self.tabs(in: pid)
                guard now.count == tabs.count - step, let next = step < keep ? now.first : now.last,
                      await use(next, closing: true, pid: pid).ok else {
                    return Outcome("I closed \(step) tabs, then stopped because something changed.", ok: false)
                }
            }
            return Outcome("Closed the other \(tabs.count - 1) tabs.")
        case .goNumber(let number), .closeNumber(let number):
            guard number == 9 || number <= tabs.count, let tab = number == 9 ? tabs.last : tabs[number - 1] else {
                return Outcome("There are only \(tabs.count) tabs.", ok: false)
            }
            if action == .closeNumber(number) { rememberTabs(app, count: tabs.count, what: "closing that tab") }
            return await use(tab, closing: action == .closeNumber(number), pid: pid)
        case .go(let spoken), .close(let spoken):
            guard let index = matchingTab(spoken, in: tabs.map(\.title)) else { return Outcome("No tab is called \"\(spoken)\".", ok: false) }
            if action == .close(spoken) { rememberTabs(app, count: tabs.count, what: "closing that tab") }
            return await use(tabs[index], closing: action == .close(spoken), pid: pid)
        }
    }

    private typealias Tab = (title: String, element: AXUIElement)

    private static func use(_ tab: Tab, closing: Bool, pid: pid_t) async -> Outcome {
        AXUIElementPerformAction(tab.element, kAXPressAction as CFString)
        guard closing else { return Outcome("Went to \(tab.title.prefix(60)).") }
        // Make sure it's the right tab before closing anything.
        for _ in 1...10 {
            try? await Task.sleep(for: .milliseconds(100))
            if isSelected(tab) {
                return await closeFrontTab(pid) ? Outcome("Closed \(tab.title.prefix(60)).")
                    : Outcome("That tab hasn't closed. It may be asking you something.", ok: false)
            }
        }
        return Outcome("I couldn't get to that tab, so I didn't close anything.", ok: false)
    }

    static func closeTab(_ pid: pid_t) async -> Bool { await closeFrontTab(pid) }

    /// Reopens tabs one at a time until there are as many as before.
    static func rememberTabs(_ app: NSRunningApplication, count: Int, what: String) {
        Undo.add(what) {
            guard await bringForward(app) else { return "I couldn't get back to \(app.localizedName ?? "the browser")." }
            for _ in 0..<min(count, 40) {
                let now = tabs(in: app.processIdentifier).count
                if now >= count { return nil }
                Keyboard.press(.reopenTab)
                guard await waitUntil({ tabs(in: app.processIdentifier).count > now }) else { break }
            }
            return tabs(in: app.processIdentifier).count >= count ? nil : "I couldn't bring back every tab."
        }
    }

    static func tabCount(_ pid: pid_t) -> Int { tabs(in: pid).count }
    static func tabCountInFront() -> Int { NSWorkspace.shared.frontmostApplication.map { tabs(in: $0.processIdentifier).count } ?? 0 }

    static func rememberMinimised(_ app: NSRunningApplication) {
        guard let window: AXUIElement = attribute(kAXFocusedWindowAttribute, of: AXUIElementCreateApplication(app.processIdentifier)) else { return }
        Undo.add("minimising the window") {
            AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse) == .success ? nil : "The window wouldn't come back."
        }
    }

    private static func closeFrontTab(_ pid: pid_t) async -> Bool {
        let count = tabs(in: pid).count
        Keyboard.press(.closeTab)
        return await waitUntil { tabs(in: pid).count != count }
    }

    private static func waitUntil(_ done: () -> Bool) async -> Bool {
        for _ in 1...15 {
            if done() { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    private static func isSelected(_ tab: Tab) -> Bool { attribute(kAXValueAttribute, of: tab.element) == 1 }

    private static func tabs(in pid: pid_t) -> [Tab] {
        controls(in: pid).filter { $0.subrole == "AXTabButton" }.map { ($0.title, $0.element) }
    }

    /// The browser in front, or the one used last, brought to the front.
    private static func browserInFront() async -> NSRunningApplication? {
        if let front = NSWorkspace.shared.frontmostApplication, front.bundleURL.map(isBrowser) == true { return front }
        guard let app = appsFrontToBack().first(where: { $0.bundleURL.map(isBrowser) == true }) else { return nil }
        return await bringForward(app) ? app : nil
    }

    // MARK: Going back

    /// Pages Jarvis opens get their own tab, with nothing to go back to. Closing it returns to where the user was.
    static func goBack() async -> Outcome {
        guard let app = NSWorkspace.shared.frontmostApplication else { return Outcome("No app is in front.", ok: false) }
        if app.bundleURL.map(isBrowser) == true, tabs(in: app.processIdentifier).count > 1,
           let back = controls(in: app.processIdentifier).first(where: { $0.title == "Back" }),
           attribute(kAXEnabledAttribute, of: back.element) == false {
            return await closeFrontTab(app.processIdentifier)
                ? Outcome("This tab had nothing to go back to, so I closed it. Say \"reopen tab\" to bring it back.")
                : Outcome("There's nothing to go back to in this tab.", ok: false)
        }
        Keyboard.press(.back)
        return Outcome("Went back.")
    }

    // MARK: Apps and windows

    static func previousApp() async -> Outcome {
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        guard let app = appsFrontToBack().first(where: { $0.processIdentifier != front }) else { return Outcome("No other app is open.", ok: false) }
        let old = NSWorkspace.shared.frontmostApplication
        if let old { Undo.add("switching app") { await bringForward(old) ? nil : "I couldn't switch back." } }
        return await bringForward(app) ? Outcome("Switched to \(app.localizedName ?? "the last app").") : Outcome("Couldn't switch apps.", ok: false)
    }

    static func hideAll() -> Outcome {
        let front = NSWorkspace.shared.frontmostApplication, hidden = openApps().filter { !$0.isHidden }
        for app in hidden { app.hide() }
        Undo.add("hiding everything") {
            for app in hidden { app.unhide() }
            if let front { _ = await bringForward(front) }
            return nil
        }
        return Outcome("Hid everything.")
    }

    static func quitAll(confirmed: Bool) -> Outcome {
        // Handy stays, because dictation needs it.
        let apps = openApps().filter { $0.bundleIdentifier != "com.apple.finder" && $0.bundleIdentifier != "com.pais.handy" }
        let names = apps.compactMap(\.localizedName).joined(separator: ", ")
        if apps.isEmpty { return Outcome("Nothing is open.") }
        guard confirmed else { return Outcome("That would close \(names). Say \"yes, close everything\" to go ahead.", ok: false) }
        for app in apps { app.terminate() }
        let places = apps.compactMap(\.bundleURL)
        Undo.add("closing everything") {
            for place in places { _ = try? await NSWorkspace.shared.openApplication(at: place, configuration: .init()) }
            return nil
        }
        return Outcome("Asked \(names) to close.")
    }

    static func arrange(_ arrangement: Arrangement) async -> Outcome {
        guard let app = NSWorkspace.shared.frontmostApplication, let frame = windowFrame(of: app.processIdentifier),
              let window: AXUIElement = attribute(kAXFocusedWindowAttribute, of: AXUIElementCreateApplication(app.processIdentifier)),
              let main = NSScreen.screens.first else { return Outcome("No window is in front.", ok: false) }
        // macOS measures screens from the bottom left, and windows from the top left.
        func fromTop(_ rect: CGRect) -> CGRect { CGRect(x: rect.minX, y: main.frame.maxY - rect.maxY, width: rect.width, height: rect.height) }
        let screen = NSScreen.screens.first { fromTop($0.frame).contains(CGPoint(x: frame.midX, y: frame.midY)) } ?? main
        let area = fromTop(screen.visibleFrame)
        let half = CGSize(width: area.width / 2, height: area.height)
        let target = switch arrangement {
        case .fill: area
        case .left: CGRect(origin: area.origin, size: half)
        case .right: CGRect(origin: CGPoint(x: area.midX, y: area.minY), size: half)
        case .centre: CGRect(x: area.midX - frame.width / 2, y: area.midY - frame.height / 2, width: frame.width, height: frame.height)
        }
        var origin = target.origin, size = target.size
        guard let position = AXValueCreate(.cgPoint, &origin), let extent = AXValueCreate(.cgSize, &size) else { return Outcome("", ok: false) }
        func isThere() -> Bool {
            guard let place: AXValue = attribute(kAXPositionAttribute, of: window), let extent: AXValue = attribute(kAXSizeAttribute, of: window) else { return false }
            var corner = CGPoint.zero, size = CGSize.zero
            AXValueGetValue(place, .cgPoint, &corner)
            AXValueGetValue(extent, .cgSize, &size)
            return abs(corner.x - target.minX) < 5 && abs(corner.y - target.minY) < 5 && abs(size.width - target.width) < 40
        }
        let oldPlace: AXValue? = attribute(kAXPositionAttribute, of: window), oldSize: AXValue? = attribute(kAXSizeAttribute, of: window)
        if let oldPlace, let oldSize {
            Undo.add("moving the window") {
                for _ in 1...2 {
                    AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, oldSize)
                    AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, oldPlace)
                    try? await Task.sleep(for: .milliseconds(200))
                }
                return nil
            }
        }
        var moved = isThere()
        // Twice, because macOS won't let a window grow past the edge of the screen until it has moved.
        for _ in 1...2 where !moved {
            AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, position)
            AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, extent)
            moved = await waitUntil(isThere)
        }
        return moved ? Outcome("Moved the window.") : Outcome("\(app.localizedName ?? "This app") won't let its window move there.", ok: false)
    }

    /// Scrolls the front window with the wheel, which works whatever has the cursor.
    static func scroll(_ screens: Double) async -> Outcome {
        guard let app = NSWorkspace.shared.frontmostApplication, let frame = windowFrame(of: app.processIdentifier) else {
            return Outcome("No window is in front.", ok: false)
        }
        // A very long way, for "go to the top".
        let step = abs(screens) > 50 ? 20_000.0 : 60
        let screens = abs(screens) > 50 ? screens / abs(screens) * 1_000 : screens
        for _ in 0..<max(1, Int(abs(screens) * frame.height * 0.8 / step)) {
            let event = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(screens > 0 ? -step : step), wheel2: 0, wheel3: 0)
            event?.location = CGPoint(x: frame.midX, y: frame.midY)
            event?.flags = []
            event?.post(tap: .cghidEventTap)
            try? await Task.sleep(for: .milliseconds(12))
        }
        return Outcome("")
    }

    static func bringForward(_ app: NSRunningApplication) async -> Bool {
        guard let url = app.bundleURL else { return false }
        _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: .init())
        for _ in 1...20 {
            if NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }

    private static func openApps() -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && $0 != .current }
    }

    private static func windowList() -> [(pid: pid_t, frame: CGRect)] {
        let listed = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] ?? []
        return listed.compactMap { window in
            guard window[kCGWindowLayer] as? Int == 0, let pid = window[kCGWindowOwnerPID] as? pid_t,
                  let frame = (window[kCGWindowBounds] as? NSDictionary).flatMap({ CGRect(dictionaryRepresentation: $0) }),
                  frame.width > 150, frame.height > 100 else { return nil }
            return (pid, frame)
        }
    }

    private static func windowFrame(of pid: pid_t) -> CGRect? { windowList().first { $0.pid == pid }?.frame }

    /// Apps with a window showing, most recently used first, then any others.
    private static func appsFrontToBack() -> [NSRunningApplication] {
        var seen: Set<pid_t> = []
        let showing = windowList().map(\.pid).filter { seen.insert($0).inserted }
        let apps = openApps()
        return showing.compactMap { pid in apps.first { $0.processIdentifier == pid } } + apps.filter { !seen.contains($0.processIdentifier) }
    }

    // MARK: Reading windows and menus

    private typealias Control = (title: String, subrole: String, element: AXUIElement)

    /// Everything in the front window's frame, leaving out the web page itself.
    private static func controls(in pid: pid_t) -> [Control] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard let window: AXUIElement = attribute(kAXFocusedWindowAttribute, of: app) else { return [] }
        var stack = [window], result: [Control] = [], seen = 0
        while let element = stack.popLast(), seen < 3000 {
            seen += 1
            if attribute(kAXRoleAttribute, of: element) == "AXWebArea" { continue }
            let title: String? = attribute(kAXTitleAttribute, of: element), description: String? = attribute(kAXDescriptionAttribute, of: element)
            result.append(([title, description].compactMap { $0 }.first { !$0.isEmpty } ?? "", attribute(kAXSubroleAttribute, of: element) ?? "", element))
            let children: [AXUIElement] = attribute(kAXChildrenAttribute, of: element) ?? []
            stack += children.reversed()
        }
        return result
    }

    /// Every menu item in an app, for working out what it calls things.
    static func menuTitles(in pid: pid_t) -> [String] {
        guard let bar: AXUIElement = attribute(kAXMenuBarAttribute, of: AXUIElementCreateApplication(pid)) else { return [] }
        return (attribute(kAXChildrenAttribute, of: bar) ?? [AXUIElement]()).map { menu in
            var queue = [menu], names: [String] = []
            while !queue.isEmpty, names.count < 60 {
                let item = queue.removeFirst()
                if let title: String = attribute(kAXTitleAttribute, of: item), !title.isEmpty { names.append(title) }
                queue += attribute(kAXChildrenAttribute, of: item) ?? [AXUIElement]()
            }
            return names.joined(separator: " | ")
        }
    }

    private static func pressMenu(_ titles: [String], in pid: pid_t, under menu: String? = nil) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        guard let bar: AXUIElement = attribute(kAXMenuBarAttribute, of: app) else { return false }
        var queue: [AXUIElement] = attribute(kAXChildrenAttribute, of: bar) ?? []
        if let menu { queue = queue.filter { attribute(kAXTitleAttribute, of: $0) == menu } }
        var next = 0
        while next < queue.count, next < 4000 {
            let item = queue[next]
            next += 1
            if attribute(kAXRoleAttribute, of: item) == "AXMenuItem", let title: String = attribute(kAXTitleAttribute, of: item),
               titles.contains(where: { $0.caseInsensitiveCompare(title) == .orderedSame }),
               attribute(kAXEnabledAttribute, of: item) != false {
                return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success
            }
            queue += attribute(kAXChildrenAttribute, of: item) ?? [AXUIElement]()
        }
        return false
    }

    private static func attribute<T>(_ name: String, of element: AXUIElement) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }
}
