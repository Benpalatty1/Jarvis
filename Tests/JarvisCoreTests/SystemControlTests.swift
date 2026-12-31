import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Reduce brightness.", Command.system(.brightnessDown)),
    ("Turn the brightness down", .system(.brightnessDown)),
    ("Turn down the brightness", .system(.brightnessDown)),
    ("Dim the screen.", .system(.brightnessDown)),
    ("Increase the brightness", .system(.brightnessUp)),
    ("Brighter", .system(.brightnessUp)),
    ("Brightness 50%.", .system(.brightness(50))),
    ("Set the brightness to 30 percent", .system(.brightness(30))),
    ("Reduce the brightness to 20%.", .system(.brightness(20))),
    ("Full brightness", .system(.brightness(100))),
    ("Turn the volume down.", .volumeDown),
    ("Reduce the volume to 10%.", .volume(10)),
    ("Full screen", .press(.fullScreen)),
    ("Turn off Bluetooth.", .system(.bluetooth(false))),
    ("Turn Bluetooth on", .system(.bluetooth(true))),
    ("Disable the Wi-Fi.", .system(.wifi(false))),
    ("Wi-Fi on", .system(.wifi(true))),
    ("Dark mode.", .system(.darkMode(true))),
    ("Turn off dark mode", .system(.darkMode(false))),
    ("Switch to light mode", .system(.darkMode(false))),
    ("Go to sleep.", .system(.sleep)),
    ("Put my laptop to sleep", .system(.sleep)),
    ("Turn off the screen", .system(.displayOff)),
    ("Open Bluetooth settings", .open("bluetooth settings")),
    ("Bluetooth", .unknown("bluetooth")),
    ("Turn off everything", .unknown("turn off everything")),
    ("Play Dim the Lights", .play("dim the lights")),
])
func parsesSystemControls(transcript: String, expected: Command) {
    #expect(parse(transcript) == expected)
}

@Test func systemStepsCombine() {
    #expect(parseSteps("Reduce brightness and turn off Bluetooth, then play Drake")
        == [.system(.brightnessDown), .system(.bluetooth(false)), .play("drake")])
}

@Test func guessesNeverDisconnectOrSleep() {
    #expect(checkGuess(["brightness down"]) == .run([.system(.brightnessDown)]))
    #expect(checkGuess(["turn off bluetooth"]) == .suggest("turn off bluetooth"))
    #expect(checkGuess(["go to sleep"]) == .suggest("go to sleep"))
}

@Test func findsSettingsPages() {
    #expect(settingsURL("bluetooth settings")?.absoluteString == "x-apple.systempreferences:com.apple.BluetoothSettings")
    #expect(settingsURL("wi-fi settings")?.absoluteString == "x-apple.systempreferences:com.apple.wifi-settings-extension")
    #expect(settingsURL("youtube") == nil)
}
