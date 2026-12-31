/// Keyboard actions sent to whichever app is in front.
public enum Shortcut: String, Equatable, Sendable, CaseIterable {
    case newTab, closeTab, reopenTab, nextTab, previousTab, back, forward, refresh
    case newWindow, closeWindow, minimise, fullScreen
    case copy, paste, cut, undo, redo, selectAll, save, find
    case enter, escape, nextField, deleteBack, up, down, left, right, space
    case zoomIn, zoomOut, actualSize, nextWindow, nextDesktop, previousDesktop
    case top, bottom
    case screenshot, lock

    private static let phrases: [Shortcut: [String]] = [
        .newTab: ["new tab", "open new tab"], .closeTab: ["close tab", "close", "close it", "close that"], .reopenTab: ["reopen tab", "reopen closed tab"],
        .up: ["press up", "up arrow"], .down: ["press down", "down arrow"], .left: ["press left", "left arrow", "go left"],
        .right: ["press right", "right arrow", "go right"], .space: ["press space", "space bar", "press space bar"],
        .zoomIn: ["zoom in", "make it larger", "make text bigger"], .zoomOut: ["zoom out", "make text smaller"], .actualSize: ["reset zoom", "normal size"],
        .nextWindow: ["next window", "switch window", "switch windows", "other window"],
        .nextDesktop: ["next desktop", "next space", "go right desktop"], .previousDesktop: ["previous desktop", "last desktop", "previous space"],
        .nextTab: ["next tab"], .previousTab: ["previous tab", "last tab"],
        .back: ["go back", "back"], .forward: ["go forward", "forward"], .refresh: ["refresh", "refresh page", "reload", "reload page"],
        .newWindow: ["new window", "open new window"], .closeWindow: ["close window"],
        .minimise: ["minimise", "minimize", "minimise window", "minimize window"],
        .fullScreen: ["full screen", "fullscreen", "exit full screen", "make full screen"],
        .copy: ["copy", "copy that"], .paste: ["paste", "paste that", "paste it"], .cut: ["cut", "cut that"],
        .undo: ["undo", "undo that"], .redo: ["redo", "redo that"], .selectAll: ["select all", "select everything"],
        .save: ["save", "save it", "save that", "save file"], .find: ["find", "find on page"],
        .enter: ["enter", "press enter", "hit enter", "press return", "new line"],
        .escape: ["escape", "press escape"], .nextField: ["press tab", "next field"],
        .deleteBack: ["backspace", "press backspace"],
        .top: ["scroll to top", "go to top"], .bottom: ["scroll to bottom", "go to bottom"],
        .screenshot: ["screenshot", "take screenshot"],
        .lock: ["lock", "lock screen", "lock laptop", "lock computer", "lock mac"],
    ]
    private static let byPhrase = Dictionary(uniqueKeysWithValues: phrases.flatMap { key, names in names.map { ($0, key) } })

    /// Matches the whole phrase only, ignoring words like "the" and "this".
    init?(spoken: String) {
        let filler: Set<Substring> = ["the", "this", "a", "my"]
        let phrase = spoken.split(separator: " ").filter { !filler.contains($0) }.joined(separator: " ")
        guard let match = Self.byPhrase[phrase] else { return nil }
        self = match
    }
}
