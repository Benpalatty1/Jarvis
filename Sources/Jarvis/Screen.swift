import AppKit
import ApplicationServices
import JarvisCore

/// What's in the front window: a numbered list Claude can choose from and, in Mac apps, a picture too.
@MainActor
struct Screen {
    struct Item {
        var label: String, role: String
        var element: AXUIElement?
        var point: CGPoint?
        var inPage = false
        var isBox: Bool { ["AXTextField", "AXTextArea", "AXSearchField", "AXComboBox"].contains(role) }
        var isSearchBox: Bool { role == "AXSearchField" || label.lowercased().contains("search") }
    }

    var app: NSRunningApplication?
    var address: URL?
    var title = ""
    var items: [Item] = []
    var text = ""
    var picture: (jpeg: Data, frame: CGRect, scale: CGFloat)?

    private static let kinds = ["AXButton": "button", "AXLink": "link", "AXCheckBox": "tick box", "AXRadioButton": "option", "AXPopUpButton": "menu",
                                "AXMenuButton": "menu", "AXMenuItem": "menu item", "AXTab": "tab", "AXDisclosureTriangle": "expander", "AXTextField": "box",
                                "AXTextArea": "box", "AXSearchField": "box", "AXComboBox": "box", "AXSwitch": "switch", "AXSlider": "slider",
                                "AXIncrementor": "stepper", "AXColorWell": "colour"]
    /// Controls worth listing in a Mac app even with no name, since the words beside them say what they are.
    private static let worthListing: Set<String> = ["tick box", "option", "menu", "switch", "slider", "stepper", "colour", "expander"]

    static func read(limit: Int = 9000, withPicture: Bool = false) async -> Screen {
        var screen = Screen()
        guard let app = NSWorkspace.shared.frontmostApplication else { return screen }
        screen.app = app
        let root = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.5)
        AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        var inPage: [String] = [], around: [String] = []
        var pageSize = 0, aroundSize = 0
        let isWeb = app.bundleURL.map(isBrowser) == true
        if let window: AXUIElement = attribute(kAXFocusedWindowAttribute, of: root) ?? (attribute(kAXWindowsAttribute, of: root) as [AXUIElement]?)?.first {
            screen.title = attribute(kAXTitleAttribute, of: window) ?? ""
            let deadline = Date().addingTimeInterval(1.2)
            var stack: [(AXUIElement, Bool)] = [(window, false)], seen = 0, last = "", heading = ""
            while let (element, insidePage) = stack.popLast(), seen < 9000, Date() < deadline, pageSize < limit {
                seen += 1
                var nowInside = insidePage
                let role: String = attribute(kAXRoleAttribute, of: element) ?? ""
                if role == "AXWebArea" {
                    nowInside = true
                    if screen.address == nil { screen.address = attribute("AXURL", of: element) }
                }
                let subrole: String = attribute(kAXSubroleAttribute, of: element) ?? ""
                var line: String?, goDeeper = true
                func add(_ label: String, _ role: String) { screen.items.append(Item(label: label, role: role, element: element, inPage: nowInside)) }
                if subrole == "AXSecureTextField" {
                    add("password", subrole)
                    line = "[\(screen.items.count)] password box (never fill in)"
                } else if role == "AXRow", !nowInside, let words = rowText(element) {
                    if !words.isEmpty {
                        add(words, role)
                        line = "[\(screen.items.count)] row \(tidy(words, 140))" + (attribute(kAXSelectedAttribute, of: element) == true ? " (selected)" : "")
                    }
                    goDeeper = false
                } else if let kind = kinds[role] {
                    let names = [kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute].compactMap { attribute($0, of: element) as String? }
                    var label = names.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? ""
                    let isBox = kind == "box"
                    let borrowed = label.isEmpty && !nowInside && worthListing.contains(kind)
                    if borrowed {
                        let titled: AXUIElement? = attribute(kAXTitleUIElementAttribute, of: element)
                        label = titled.flatMap { attribute(kAXValueAttribute, of: $0) } ?? heading
                    }
                    if !label.isEmpty || isBox || borrowed {
                        add(label, subrole == "AXSearchField" ? subrole : role)
                        line = "[\(screen.items.count)] \(subrole == "AXSwitch" ? "switch" : kind) \(tidy(label, 110))"
                        if isBox || kind == "menu", let value: String = attribute(kAXValueAttribute, of: element), !value.isEmpty, value != label { line! += " = \"\(tidy(value, 80))\"" }
                        if isBox, attribute(kAXFocusedAttribute, of: element) == true { line! += " (cursor here)" }
                        if ["tick box", "option", "switch"].contains(kind), let on: Int = attribute(kAXValueAttribute, of: element) { line! += on == 1 ? " (on)" : " (off)" }
                        if kind == "slider", let level = percent(element) { line! += " at \(Int(level.rounded()))%" }
                        if !nowInside, attribute(kAXSelectedAttribute, of: element) == true { line! += " (selected)" }
                        last = label
                        goDeeper = ["tab", "menu"].contains(kind) || label.isEmpty || isBox == false && kind == "link" && label.count < 3
                    }
                } else if role == "AXStaticText", nowInside || seen < 1500 {
                    let value: String = attribute(kAXValueAttribute, of: element) ?? ""
                    let words = tidy(value, 160)
                    // A button's own words are often listed again inside it.
                    if words.count > 1, !last.contains(words) { line = words; last = words }
                    if words.count > 1 { heading = words }
                }
                if let line {
                    if nowInside { inPage.append(line); pageSize += line.count + 1 }
                    else if aroundSize < (isWeb ? 2500 : 8000) { around.append(line); aroundSize += line.count + 1 }
                }
                if goDeeper {
                    let children: [AXUIElement] = attribute(kAXChildrenAttribute, of: element) ?? []
                    stack += children.reversed().map { ($0, nowInside) }
                }
            }
        }
        if screen.items.count < 4 { await screen.readWords(app.processIdentifier, into: &around) }
        screen.text = (inPage.isEmpty ? around : ["Browser:"] + around.prefix(40) + ["Page:"] + inPage).joined(separator: "\n")
        if withPicture, !isWeb { await screen.takePicture(app.processIdentifier) }
        return screen
    }

    /// The words in a list row, or nil if it holds buttons that should be listed one by one.
    private static func rowText(_ row: AXUIElement) -> String? {
        var stack = [row], words: [String] = [], seen = 0
        while let element = stack.popLast(), seen < 40 {
            seen += 1
            let role: String = attribute(kAXRoleAttribute, of: element) ?? ""
            if ["AXButton", "AXCheckBox", "AXPopUpButton", "AXRadioButton", "AXSlider"].contains(role) { return nil }
            if role == "AXStaticText" || role == "AXTextField", let text: String = attribute(kAXValueAttribute, of: element), !text.isEmpty { words.append(text) }
            stack += ((attribute(kAXChildrenAttribute, of: element) ?? []) as [AXUIElement]).reversed()
        }
        return words.joined(separator: ", ")
    }

    /// For apps that don't describe themselves, read the words in the window instead.
    private mutating func readWords(_ pid: pid_t, into lines: inout [String]) async {
        guard CGPreflightScreenCaptureAccess(), let picture = try? await ScreenReader.capture(pid: pid),
              let found = try? await ScreenReader.items(in: picture.image) else { return }
        let scale = picture.frame.width / CGFloat(picture.image.width)
        for item in found.prefix(120) {
            let point = CGPoint(x: picture.frame.minX + item.box.midX * scale, y: picture.frame.minY + item.box.midY * scale)
            items.append(Item(label: item.text, role: "words", element: nil, point: point))
            lines.append("[\(items.count)] words \(Self.tidy(item.text, 110))")
        }
    }

    private mutating func takePicture(_ pid: pid_t) async {
        guard CGPreflightScreenCaptureAccess(), let shot = try? await ScreenReader.capture(pid: pid) else { return }
        let width = min(1100, shot.frame.width), height = shot.frame.height * width / shot.frame.width
        guard let canvas = CGContext(data: nil, width: Int(width), height: Int(height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                     bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
        canvas.interpolationQuality = .high
        canvas.draw(shot.image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let small = canvas.makeImage(),
              let jpeg = NSBitmapImageRep(cgImage: small).representation(using: .jpeg, properties: [.compressionFactor: 0.7]) else { return }
        picture = (jpeg, shot.frame, shot.frame.width / width)
    }

    var description: String {
        var lines = ["In front: \(app?.localizedName ?? "nothing"), window \"\(Self.tidy(title, 100))\""]
        if let address { lines.append("Address: \(address.absoluteString.prefix(300))") }
        if let picture { lines.append("The picture shows this window, \(Int(picture.frame.width / picture.scale)) by \(Int(picture.frame.height / picture.scale)).") }
        return (lines + ["On screen:", text]).joined(separator: "\n")
    }

    // MARK: Acting

    /// Some apps ignore a pretend press yet say it worked, so anything that doesn't list it as something it can do gets a real click.
    static func press(_ item: Item, clicks: Int = 1) async -> Bool {
        guard let element = item.element else {
            guard let point = item.point else { return false }
            await Clicker.pressMouse(at: point, clicks: clicks)
            return true
        }
        if item.isBox, AXUIElementSetAttributeValue(element, kAXFocusedAttribute as CFString, kCFBooleanTrue) == .success { return true }
        if clicks == 1, item.inPage || canPress(element) { return AXUIElementPerformAction(element, kAXPressAction as CFString) == .success }
        AXUIElementPerformAction(element, "AXScrollToVisible" as CFString)
        try? await Task.sleep(for: .milliseconds(250))
        guard let frame = frame(of: element), frame.width > 0 else { return false }
        return await click(at: CGPoint(x: frame.midX, y: frame.midY), clicks: clicks)
    }

    /// A real click, but only if the app in front is what's actually at that point.
    static func click(at point: CGPoint, clicks: Int = 1) async -> Bool {
        await LiveWindow.stepAside(for: point)
        guard let front = NSWorkspace.shared.frontmostApplication?.processIdentifier, let there = element(at: point) else { return false }
        var owner: pid_t = 0
        guard AXUIElementGetPid(there, &owner) == .success, owner == front else { return false }
        await Clicker.pressMouse(at: point, clicks: clicks)
        return true
    }

    /// The app that a click at a point would reach.
    static func owner(at point: CGPoint) -> String? {
        var pid: pid_t = 0
        guard let there = element(at: point), AXUIElementGetPid(there, &pid) == .success else { return nil }
        return NSRunningApplication(processIdentifier: pid)?.localizedName
    }

    /// What the thing at a point is called, looking a little further out if it has no name.
    static func name(at point: CGPoint) -> String {
        var current = element(at: point)
        for _ in 0..<3 {
            guard let element = current else { break }
            for key in [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute] {
                if let text: String = attribute(key, of: element), !text.isEmpty { return text }
            }
            current = attribute(kAXParentAttribute, of: element)
        }
        return ""
    }

    static func isPasswordBox(at point: CGPoint) -> Bool {
        element(at: point).flatMap { attribute(kAXSubroleAttribute, of: $0) } == "AXSecureTextField"
    }

    private static func element(at point: CGPoint) -> AXUIElement? {
        var found: AXUIElement?
        return AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(point.x), Float(point.y), &found) == .success ? found : nil
    }

    private static func canPress(_ element: AXUIElement) -> Bool {
        var actions: CFArray?
        return AXUIElementCopyActionNames(element, &actions) == .success && (actions as? [String])?.contains(kAXPressAction) == true
    }

    private static func frame(of element: AXUIElement) -> CGRect? {
        guard let place: AXValue = attribute(kAXPositionAttribute, of: element), let extent: AXValue = attribute(kAXSizeAttribute, of: element) else { return nil }
        var origin = CGPoint.zero, size = CGSize.zero
        AXValueGetValue(place, .cgPoint, &origin)
        AXValueGetValue(extent, .cgSize, &size)
        return CGRect(origin: origin, size: size)
    }

    private static func percent(_ slider: AXUIElement) -> Double? {
        guard let value: Double = attribute(kAXValueAttribute, of: slider), let low: Double = attribute(kAXMinValueAttribute, of: slider),
              let high: Double = attribute(kAXMaxValueAttribute, of: slider), high > low else { return nil }
        return (value - low) / (high - low) * 100
    }

    /// Moves a slider and checks it got there, clicking along it if it won't be set directly.
    static func set(_ item: Item, to level: Double) async -> Bool {
        guard let slider = item.element, item.role == "AXSlider", let low: Double = attribute(kAXMinValueAttribute, of: slider),
              let high: Double = attribute(kAXMaxValueAttribute, of: slider) else { return false }
        func isThere() -> Bool { percent(slider).map { abs($0 - level) < 8 } ?? false }
        AXUIElementSetAttributeValue(slider, kAXValueAttribute as CFString, (low + (high - low) * level / 100) as CFNumber)
        try? await Task.sleep(for: .milliseconds(250))
        if isThere() { return true }
        guard let frame = frame(of: slider) else { return false }
        _ = await click(at: CGPoint(x: frame.minX + 8 + (frame.width - 16) * level / 100, y: frame.midY))
        try? await Task.sleep(for: .milliseconds(300))
        return isThere()
    }

    static func cursorIsInPasswordBox(_ pid: pid_t) -> Bool {
        guard let box: AXUIElement = attribute(kAXFocusedUIElementAttribute, of: AXUIElementCreateApplication(pid)) else { return false }
        return attribute(kAXSubroleAttribute, of: box) == "AXSecureTextField"
    }

    // MARK: Menus

    /// The front app's menus, leaving out the Apple menu.
    static func menus(_ pid: pid_t) -> String {
        guard let bar: AXUIElement = attribute(kAXMenuBarAttribute, of: AXUIElementCreateApplication(pid)) else { return "" }
        return menuItems(bar).dropFirst().map { menu in
            "\(menu.title): " + menuItems(menu.element).filter { $0.title != "Services" }.prefix(30).map(\.title).joined(separator: ", ")
        }.joined(separator: "\n").prefix(3500).description
    }

    private static func menuItems(_ parent: AXUIElement) -> [(title: String, element: AXUIElement)] {
        ((attribute(kAXChildrenAttribute, of: parent) ?? []) as [AXUIElement]).flatMap { child -> [(String, AXUIElement)] in
            if attribute(kAXRoleAttribute, of: child) == "AXMenu" { return menuItems(child) }
            guard let title: String = attribute(kAXTitleAttribute, of: child), !title.isEmpty else { return [] }
            return [(title, child)]
        }
    }

    static func chooseMenu(_ path: [String], pid: pid_t) -> Bool {
        func plain(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }
        guard var place: AXUIElement = attribute(kAXMenuBarAttribute, of: AXUIElementCreateApplication(pid)) else { return false }
        for name in path {
            guard let next = menuItems(place).first(where: { plain($0.title) == plain(name) }) else { return false }
            place = next.element
        }
        return attribute(kAXEnabledAttribute, of: place) != false && AXUIElementPerformAction(place, kAXPressAction as CFString) == .success
    }

    private static func tidy(_ text: String, _ limit: Int) -> String {
        String(text.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(limit))
    }

    private static func attribute<T>(_ name: String, of element: AXUIElement) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value as? T
    }
}
