import Foundation

public enum SystemControl: Equatable, Sendable {
    case brightness(Int), brightnessUp, brightnessDown
    case bluetooth(Bool), wifi(Bool), darkMode(Bool)
    case sleep, displayOff
}

/// Understands volume, brightness and on/off requests in any word order. Every word must be one it
/// knows, so ordinary sentences that happen to mention "volume" or "off" are left alone.
func parseSystemControl(_ text: String) -> Command? {
    let joined = digits(in: text)
        .replacingOccurrences(of: "wi-fi", with: "wifi").replacingOccurrences(of: "wi fi", with: "wifi")
        .replacingOccurrences(of: "dark mode", with: "darkmode").replacingOccurrences(of: "light mode", with: "lightmode")
        .replacingOccurrences(of: "%", with: "")
    let filler: Set<Substring> = ["the", "my", "a", "set", "turn", "switch", "put", "make", "to", "percent", "it",
                                 "your", "speaker", "speakers", "level", "change", "at", "back"]
    let words = joined.split(separator: " ").filter { !filler.contains($0) }

    switch words.joined(separator: " ") {
    case "sleep", "go sleep", "laptop sleep", "computer sleep", "mac sleep": return .system(.sleep)
    case "off screen", "screen off", "off display", "display off": return .system(.displayOff)
    case "darkmode": return .system(.darkMode(true))
    case "lightmode": return .system(.darkMode(false))
    // "speakers" is filler above, so "mute the speakers" is just "mute".
    case "mute", "silence", "mute sound", "mute volume", "mute music", "sound off", "off sound", "off sounds",
         "quiet", "be quiet", "silence volume": return .mute
    case "unmute", "sound on", "on sound", "unmute sound": return .unmute
    default: return parseSwitch(words) ?? parseLevel(words.filter { $0 != "music" })
    }
}

private func parseSwitch(_ words: [Substring]) -> Command? {
    let states: [Substring: Bool] = ["on": true, "enable": true, "off": false, "disable": false]
    guard words.count == 2, let state = words.compactMap({ states[$0] }).first,
          let thing = words.first(where: { states[$0] == nil }) else { return nil }
    switch thing {
    case "bluetooth": return .system(.bluetooth(state))
    case "wifi": return .system(.wifi(state))
    case "darkmode": return .system(.darkMode(state))
    case "lightmode": return .system(.darkMode(!state))
    default: return nil
    }
}

private func parseLevel(_ words: [Substring]) -> Command? {
    let brightness: Set<Substring> = ["brightness", "screen", "display", "brighter", "brighten", "dim", "dimmer"]
    let volume: Set<Substring> = ["volume", "sound", "louder", "quieter"]
    let up: Set<Substring> = ["up", "increase", "raise", "higher", "louder", "brighter", "brighten"]
    let down: Set<Substring> = ["down", "reduce", "lower", "decrease", "quieter", "dim", "dimmer"]
    let named: [Substring: Int] = ["full": 100, "max": 100, "maximum": 100, "minimum": 0, "half": 50]

    var level: Int?, change = 0, isBrightness = false, isVolume = false
    for word in words {
        let number = Int(word) ?? named[word]
        let known = brightness.union(volume).union(up).union(down).contains(word)
        guard number != nil || known, number == nil || level == nil else { return nil }
        level = number ?? level
        if up.contains(word) { change = 1 } else if down.contains(word) { change = -1 }
        isBrightness = isBrightness || brightness.contains(word)
        isVolume = isVolume || volume.contains(word)
    }
    guard isBrightness != isVolume, level != nil || change != 0 else { return nil }
    if let level {
        let level = min(max(level, 0), 100)
        return isBrightness ? .system(.brightness(level)) : .volume(level)
    }
    if isBrightness { return .system(change > 0 ? .brightnessUp : .brightnessDown) }
    return change > 0 ? .volumeUp : .volumeDown
}

/// "Bluetooth settings" and so on.
public func settingsURL(_ spoken: String) -> URL? {
    let pages = [
        "bluetooth": "com.apple.BluetoothSettings", "wifi": "com.apple.wifi-settings-extension",
        "display": "com.apple.Displays-Settings.extension", "brightness": "com.apple.Displays-Settings.extension",
        "sound": "com.apple.Sound-Settings.extension", "battery": "com.apple.Battery-Settings.extension",
        "keyboard": "com.apple.Keyboard-Settings.extension", "notification": "com.apple.Notifications-Settings.extension",
        "notifications": "com.apple.Notifications-Settings.extension",
        "wallpaper": "com.apple.Wallpaper-Settings.extension", "background": "com.apple.Wallpaper-Settings.extension",
        "screensaver": "com.apple.Wallpaper-Settings.extension", "appearance": "com.apple.Appearance-Settings.extension",
        "dock": "com.apple.Desktop-Settings.extension", "desktop": "com.apple.Desktop-Settings.extension",
        "desktopanddock": "com.apple.Desktop-Settings.extension", "desktopdock": "com.apple.Desktop-Settings.extension",
        "displays": "com.apple.Displays-Settings.extension", "network": "com.apple.Network-Settings.extension",
        "trackpad": "com.apple.Trackpad-Settings.extension", "mouse": "com.apple.Mouse-Settings.extension",
        "accessibility": "com.apple.Accessibility-Settings.extension", "menubar": "com.apple.ControlCenter-Settings.extension",
        "controlcentre": "com.apple.ControlCenter-Settings.extension", "siri": "com.apple.Siri-Settings.extension",
        "spotlight": "com.apple.Spotlight-Settings.extension", "focus": "com.apple.Focus-Settings.extension",
        "screentime": "com.apple.Screen-Time-Settings.extension", "lockscreen": "com.apple.Lock-Screen-Settings.extension",
        "privacy": "com.apple.settings.PrivacySecurity.extension", "privacyandsecurity": "com.apple.settings.PrivacySecurity.extension",
        "privacysecurity": "com.apple.settings.PrivacySecurity.extension", "touchid": "com.apple.Touch-ID-Settings.extension",
        "printers": "com.apple.Print-Scan-Settings.extension", "storage": "com.apple.settings.Storage",
        "general": "com.apple.systempreferences.GeneralSettings", "softwareupdate": "com.apple.Software-Update-Settings.extension",
        "loginitems": "com.apple.LoginItems-Settings.extension", "dateandtime": "com.apple.Date-Time-Settings.extension",
    ]
    guard spoken.hasSuffix(" settings") else { return nil }
    let page = spoken.dropLast(" settings".count).filter(\.isLetter)
    return pages[String(page)].flatMap { URL(string: "x-apple.systempreferences:" + $0) }
}

/// "thirty five percent" becomes "35 percent".
func digits(in text: String) -> String {
    let units = ["zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
                 "nine": 9, "ten": 10, "fifteen": 15]
    let tens = ["twenty": 20, "thirty": 30, "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90]
    var result: [String] = [], pendingTens: Int?
    for word in text.replacingOccurrences(of: "ty-", with: "ty ").split(separator: " ").map(String.init) {
        if let value = tens[word] {
            pendingTens = value
            result.append(String(value))
        } else if let value = units[word] {
            if let base = pendingTens, value < 10 { result[result.count - 1] = String(base + value) } else { result.append(String(value)) }
            pendingTens = nil
        } else {
            result.append(word == "hundred" ? "100" : word)
            pendingTens = nil
        }
    }
    return result.joined(separator: " ")
}
