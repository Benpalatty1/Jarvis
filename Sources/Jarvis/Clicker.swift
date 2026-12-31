import AppKit
import ApplicationServices
import JarvisCore

/// What happened, and whether the rest of a task can carry on.
struct Outcome: Sendable {
    var message: String
    var ok: Bool
    /// True when an unknown name was looked up on the web instead of opened.
    var lookedUp = false
    /// The app this opened, if any.
    var app: URL?
    init(_ message: String, ok: Bool = true) {
        self.message = message
        self.ok = ok
    }
}

/// Finds a button, link or field by its label in the front window and clicks it.
enum Clicker {
    private static let clickable: Set<String> = [
        "AXButton", "AXLink", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXMenuItem",
        "AXDisclosureTriangle", "AXTab",
    ]
    private static let typeable: Set<String> = ["AXTextField", "AXTextArea", "AXSearchField", "AXComboBox"]

    /// Jarvis must never click long after being asked, when the screen may have changed.
    /// Later steps of a task get longer, because the page from the step before may still be loading.
    @MainActor
    static func click(_ label: String, waitingForPage: Bool = false, searched: String? = nil) async -> Outcome {
        guard let app = NSWorkspace.shared.frontmostApplication else { return Outcome("No app is in front.", ok: false) }
        let pid = app.processIdentifier, name = app.localizedName ?? "this app"
        let timeLimit = waitingForPage ? 12.0 : 5.0
        let deadline = Date().addingTimeInterval(timeLimit)
        return await withTaskGroup(of: Outcome.self) { group in
            group.addTask { await click(label, searched: searched, pid: pid, appName: name, deadline: deadline, patience: waitingForPage ? timeLimit - 5 : Position(label) == nil ? 1 : 3) }
            group.addTask {
                try? await Task.sleep(for: .seconds(timeLimit))
                return Outcome("That took too long, so I didn't click anything.", ok: false)
            }
            defer { group.cancelAll() }
            return await group.next() ?? Outcome("", ok: false)
        }
    }

    private static func click(_ label: String, searched: String?, pid: pid_t, appName: String, deadline: Date, patience: Double) async -> Outcome {
        let app = accessibleApp(pid)
        let position = Position(label)
        let settle = Date().addingTimeInterval(min(patience, 3))
        let giveUpLooking = Date().addingTimeInterval(patience)
        repeat {
            let window = scan(app)
            let found = position?.kind == .result ? window.result(position!, searched: searched, strict: Date() < settle && !(window.isGoogle && window.results.count > 3)) : window.named(label)
            if let found, !Task.isCancelled, Date() < deadline {
                if typeable.contains(found.role) {
                    AXUIElementSetAttributeValue(found.element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
                    return Outcome("Selected \(found.label).")
                }
                if AXUIElementPerformAction(found.element, kAXPressAction as CFString) == .success {
                    return Outcome("Clicked \(found.label.prefix(80)).")
                }
            }
            if patience > 0 { try? await Task.sleep(for: .milliseconds(400)) }
        } while Date() < giveUpLooking && !Task.isCancelled
        if patience > 0 || position?.kind == .result, scan(app).hasConsentWall { return consentWall(appName) }
        if position?.kind == .result { return Outcome("I couldn't find the \(label) in \(appName).", ok: false) }

        // No button has that name, so look at the window itself.
        guard CGPreflightScreenCaptureAccess() else {
            CGRequestScreenCaptureAccess()
            return Outcome("To click things you describe, allow Jarvis in System Settings > Privacy & Security > Screen & System Audio Recording, then reopen Jarvis.", ok: false)
        }
        guard let screen = try? await ScreenReader.capture(pid: pid),
              let finding = try? await ScreenReader.find(label, position: position, in: screen.image) else {
            return Outcome("I couldn't read \(appName)'s window.", ok: false)
        }
        let item: ScreenItem
        switch finding {
        case .nothing: return Outcome("I couldn't see \"\(label)\" in \(appName).", ok: false)
        case .guess(let guess) where isRiskyButton(guess.text):
            return Outcome("Did you mean the \"\(guess.text)\" button? Say \"click \(guess.text.lowercased())\" and I'll press it.", ok: false)
        case .guess(let guess): item = guess
        case .exact(let exact): item = exact
        }
        guard Date() < deadline, !Task.isCancelled else { return Outcome("That took too long, so I didn't click anything.", ok: false) }
        let scale = screen.frame.width / CGFloat(screen.image.width)
        await pressMouse(at: CGPoint(x: screen.frame.minX + item.box.midX * scale, y: screen.frame.minY + item.box.midY * scale))
        return Outcome("Clicked \"\(item.text)\".", ok: true)
    }

    /// Clicks, then puts the pointer back where it was.
    static func pressMouse(at point: CGPoint, clicks: Int = 1) async {
        await LiveWindow.stepAside(for: point)
        let before = CGEvent(source: nil)?.location
        let presses = (1...clicks).flatMap { [(CGEventType.leftMouseDown, $0), (.leftMouseUp, $0)] }
        for (type, count) in [(.mouseMoved, 0)] + presses {
            let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)
            if count > 0 { event?.setIntegerValueField(.mouseEventClickState, value: Int64(count)) }
            event?.flags = []
            event?.post(tap: .cghidEventTap)
            usleep(30_000)
        }
        if let before { CGWarpMouseCursorPosition(before) }
    }

    // MARK: Web pages

    /// Lists what Jarvis can see in an app's front window, for working out why a click failed.
    static func look(pid: pid_t) -> String {
        let start = Date(), window = scan(accessibleApp(pid))
        let page = window.matches.filter(\.inPage)
        return (["\(page.count) things, \(window.results.count) results, \(String(format: "%.2fs", Date().timeIntervalSince(start)))"]
            + window.results.prefix(15).map { match in
                let url = window.links.first { CFEqual($0.match.element, match.element) }?.url.absoluteString ?? ""
                return "result: \(match.label.prefix(60)) <\(url.prefix(140))>"
            }
            + page.filter { typeable.contains($0.role) || $0.label.lowercased().contains("search") }.prefix(15).map { "\($0.role): \($0.label.prefix(80))" }
            + page.prefix(25).map { "  \($0.role) \($0.label.prefix(60))" }).joined(separator: "\n")
    }

    /// What the browser's address bar says, for when it isn't sharing what's on the page.
    static func addressBar(pid: pid_t) -> URL? {
        let bar = scan(accessibleApp(pid)).matches.first {
            !$0.inPage && typeable.contains($0.role) && $0.label.lowercased().contains(#/address|search or enter|smart search/#)
        }
        return bar.flatMap { attribute(kAXValueAttribute, of: $0.element) as String? }.flatMap(addressBarURL)
    }

    /// The address of the page in the app's front window.
    static func pageAddress(pid: pid_t) -> URL? {
        guard let page = scan(accessibleApp(pid), stopAtPage: true).page else { return nil }
        let url: URL? = attribute("AXURL", of: page)
        return url?.host() == nil ? nil : url
    }

    /// What the box with the cursor in it says, or nil if the app won't tell.
    static func typedText(pid: pid_t) -> String? {
        guard let box: AXUIElement = attribute(kAXFocusedUIElementAttribute, of: accessibleApp(pid)) else { return nil }
        return attribute(kAXValueAttribute, of: box)
    }

    static func consentWall(_ place: String) -> Outcome {
        Outcome("I couldn't find that in \(place). A cookie or privacy pop-up may be in the way. That choice is yours: say \"click\" and the button you want, then ask me again.", ok: false)
    }

    /// Whether something in the window has exactly this name, so it can be clicked without help.
    static func canSee(_ label: String, pid: pid_t) -> Bool { Position(label) == nil && scan(accessibleApp(pid)).named(label) != nil }

    static func hasConsentWall(pid: pid_t) -> Bool { scan(accessibleApp(pid)).hasConsentWall }

    static func pageTitle(pid: pid_t) -> String? {
        guard let page = scan(accessibleApp(pid), stopAtPage: true).page else { return nil }
        return attribute(kAXTitleAttribute, of: page) ?? attribute(kAXDescriptionAttribute, of: page)
    }

    /// Follows a link in the page that names everything in `subject`, if there is one.
    static func clickLink(about subject: String, pid: pid_t) -> Outcome? {
        let links = scan(accessibleApp(pid)).links.map(\.match)
        let named = links.map { PageLink($0.label, "") }
        guard let index = resultIndex(0, for: subject, in: named, strict: true),
              AXUIElementPerformAction(links[index].element, kAXPressAction as CFString) == .success else { return nil }
        return Outcome("Clicked \(links[index].label.prefix(80)).")
    }

    /// Puts the cursor in the page's own search box, pressing its search button first if the box is hidden.
    static func focusSearchBox(pid: pid_t, patience: Double) async -> Bool {
        let app = accessibleApp(pid)
        let deadline = Date().addingTimeInterval(patience)
        var openedSearch = false
        while Date() < deadline {
            let window = scan(app)
            if window.hasConsentWall, window.searchBox == nil, window.matches.filter(\.inPage).count < 60 { return false }
            if let box = window.searchBox {
                AXUIElementSetAttributeValue(box.element, kAXFocusedAttribute as CFString, kCFBooleanTrue)
                try? await Task.sleep(for: .milliseconds(200))
                if attribute(kAXFocusedAttribute, of: box.element) == true { return true }
            } else if !openedSearch, Date() > deadline.addingTimeInterval(-patience + 2), let button = window.searchButton {
                openedSearch = AXUIElementPerformAction(button.element, kAXPressAction as CFString) == .success
            }
            try? await Task.sleep(for: .milliseconds(400))
        }
        return false
    }

    /// Chromium browsers only describe their pages once something asks for it.
    private static func accessibleApp(_ pid: pid_t) -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        return app
    }

    private struct Match { var label: String, role: String, element: AXUIElement, inPage: Bool }

    private struct Scan {
        var page: AXUIElement?
        var address: URL?
        var matches: [Match] = []
        /// Links with a heading in them, in reading order: search results, videos, adverts.
        var results: [Match] = []

        func named(_ label: String) -> Match? {
            // The page itself comes before the browser's own tabs and buttons.
            for group in [matches.filter(\.inPage), matches.filter { !$0.inPage }] {
                if let best = bestMatch(label, in: group.map(\.label)) { return group.first { $0.label == best } }
            }
            return nil
        }
        /// Every named link in the page, with its address.
        var links: [(match: Match, url: URL)] = []

        private func pageLink(_ match: Match) -> PageLink {
            let url = links.first { CFEqual($0.match.element, match.element) }?.url
            let host = url?.host() ?? ""
            return host == address?.host() ? PageLink(match.label, "")
                : PageLink(match.label, host, isHome: ["", "/"].contains(url?.path() ?? "?"))
        }

        func result(_ position: Position, searched: String?, strict: Bool) -> Match? {
            // A site's logo is often a heading that links to its front page, and isn't a result.
            let ownPages = links.filter { $0.url.host() == address?.host() && ["", "/", address?.path()].contains($0.url.path()) || isGoogle && isGooglesOwn($0.url) }
            let results = results.filter { result in !ownPages.contains { CFEqual($0.match.element, result.element) } }
            let listings = listingIndexes(links.map(\.url)).map { links[$0].match }
            if position.wantsVideo {
                let videos = links.filter { link in isVideo(link.url) && results.contains { CFEqual($0.element, link.match.element) } }
                return videos.indices.contains(position.index) ? videos[position.index].match : nil
            }
            if position.wantsListing, listings.indices.contains(position.index) { return listings[position.index] }
            let headings = results.map(pageLink)
            let searched = isGoogle ? self.results.lazy.compactMap { correctedSpelling($0.label) }.first ?? searched : searched
            if let index = resultIndex(position.index, for: searched, in: headings, strict: true) { return results[index] }
            if strict { return nil }
            if listings.indices.contains(position.index) { return listings[position.index] }
            let elsewhere = links.filter { $0.url.path() != address?.path() }
            let related = searched.map { matchingLinks($0, in: elsewhere.map { pageLink($0.match) }) } ?? []
            if related.indices.contains(position.index) { return elsewhere[related[position.index]].match }
            return resultIndex(position.index, for: searched, in: headings).map { results[$0] }
        }
        /// Google's results arrive all at once, so there's no need to wait for better ones.
        var isGoogle: Bool { address?.host()?.hasPrefix("www.google.") == true }
        var hasConsentWall: Bool { isConsentWall(matches.filter(\.inPage).map(\.label)) }
        var searchBox: Match? {
            // Apps without web pages have their search box in the window itself.
            let boxes = matches.filter { ($0.inPage || page == nil) && typeable.contains($0.role) }
            // A box can be listed twice, by its title and its hint.
            var distinct: [Match] = []
            for box in boxes where isSiteSearchBox(box.label) || !distinct.contains(where: { CFEqual($0.element, box.element) }) { distinct.append(box) }
            return searchBoxIndex(distinct.map(\.label), hasSearchButton: searchButton != nil).map { distinct[$0] }
        }
        var searchButton: Match? {
            matches.first { ($0.inPage || page == nil) && !typeable.contains($0.role) && opensSearch($0.label) }
        }
    }

    /// Reads the front window from top to bottom.
    private static func scan(_ app: AXUIElement, stopAtPage: Bool = false) -> Scan {
        var result = Scan()
        guard let window: AXUIElement = attribute(kAXFocusedWindowAttribute, of: app) else { return result }
        let deadline = Date().addingTimeInterval(1.5)
        var stack: [(element: AXUIElement, inPage: Bool, link: AXUIElement?, heading: String?)] = [(window, false, nil, nil)]
        var seen = 0
        var used: [AXUIElement] = []
        while var item = stack.popLast(), seen < 12000, Date() < deadline {
            seen += 1
            let element = item.element
            let role: String = attribute(kAXRoleAttribute, of: element) ?? ""
            if role == "AXWebArea" {
                item.inPage = true
                if result.page == nil {
                    result.page = element
                    result.address = attribute("AXURL", of: element)
                }
                if stopAtPage { return result }
            }
            let isSearch = (attribute(kAXSubroleAttribute, of: element) as String?) == "AXSearchField"
            if clickable.contains(role) || typeable.contains(role) {
                var named = false
                for name in [kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute] {
                    if let text: String = attribute(name, of: element), !text.isEmpty {
                        named = true
                        result.matches.append(Match(label: text, role: isSearch ? "AXSearchField" : role, element: element, inPage: item.inPage))
                    }
                }
                if isSearch, !named {
                    result.matches.append(Match(label: "search", role: "AXSearchField", element: element, inPage: item.inPage))
                }
            }
            if role == "AXLink" {
                item.link = element
                if item.inPage, let url: URL = attribute("AXURL", of: element) {
                    let title: String? = attribute(kAXTitleAttribute, of: element) ?? attribute(kAXDescriptionAttribute, of: element)
                    result.links.append((Match(label: title.flatMap { $0.isEmpty ? nil : $0 } ?? "it", role: role, element: element, inPage: true), url))
                }
            }
            if role == "AXHeading" { item.heading = attribute(kAXTitleAttribute, of: element) ?? "" }
            if item.inPage, role == "AXLink" || role == "AXHeading", let link = item.link, let heading = item.heading,
               !used.contains(where: { CFEqual($0, link) }) {
                used.append(link)
                let title: String? = attribute(kAXTitleAttribute, of: link)
                result.results.append(Match(label: heading.isEmpty ? title ?? "it" : heading, role: "AXLink", element: link, inPage: true))
            }
            let children: [AXUIElement] = attribute(kAXChildrenAttribute, of: element) ?? []
            stack += children.reversed().map { ($0, item.inPage, item.link, item.heading) }
        }
        return result
    }

    private static func attribute<T>(_ name: String, of element: AXUIElement) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }
}
