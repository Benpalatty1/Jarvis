import CoreGraphics
import CoreWLAN
import Foundation
import JarvisCore

/// Brightness and Bluetooth have no public API, so these look up Apple's own functions by name and
/// say so if a future macOS removes them.
@MainActor
enum SystemSwitches {
    static func perform(_ control: SystemControl) async -> String {
        switch control {
        case .brightness(let level): return setBrightness { _ in Float(level) / 100 }
        case .brightnessUp: return setBrightness { $0 + 0.15 }
        case .brightnessDown: return setBrightness { $0 - 0.15 }
        case .bluetooth(let on): return await setBluetooth(on)
        case .wifi(let on): return setWiFi(on)
        case .darkMode(let on):
            let wasOn = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?["AppleInterfaceStyle"] as? String == "Dark"
            if wasOn != on { Undo.add(on ? "dark mode" : "light mode") { _ = await perform(.darkMode(wasOn)); return nil } }
            let script = "tell application \"System Events\" to tell appearance preferences to set dark mode to \(on)"
            return await appleScript(script, app: "System Events").failure ?? (on ? "Dark mode on." : "Light mode on.")
        case .sleep: return await power("sleepnow")
        case .displayOff: return await power("displaysleepnow")
        }
    }

    private static func function<T>(_ name: String, in path: String, as type: T.Type) -> T? {
        guard let library = dlopen(path, RTLD_LAZY), let symbol = dlsym(library, name) else { return nil }
        return unsafeBitCast(symbol, to: type)
    }

    private static func setBrightness(_ change: (Float) -> Float) -> String {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
        typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32
        guard let get = function("DisplayServicesGetBrightness", in: path, as: Get.self),
              let set = function("DisplayServicesSetBrightness", in: path, as: Set.self) else {
            return "This version of macOS won't let me change the brightness."
        }
        var displays = [CGDirectDisplayID](repeating: 0, count: 8), count: UInt32 = 0
        CGGetOnlineDisplayList(8, &displays, &count)
        for display in displays.prefix(Int(count)) {
            var current: Float = 0
            guard get(display, &current) == 0 else { continue }  // Most external monitors can't be dimmed this way.
            let level = min(max(change(current), 0), 1)
            if set(display, level) == 0 {
                Undo.add("the brightness") { set(display, current) == 0 ? nil : "The brightness wouldn't change back." }
                return "Brightness is \(Int((level * 100).rounded()))."
            }
        }
        return "This screen's brightness can't be changed from the Mac."
    }

    private static func setBluetooth(_ on: Bool) async -> String {
        let path = "/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth"
        typealias Get = @convention(c) () -> Int32
        typealias Set = @convention(c) (Int32) -> Void
        guard let get = function("IOBluetoothPreferenceGetControllerPowerState", in: path, as: Get.self),
              let set = function("IOBluetoothPreferenceSetControllerPowerState", in: path, as: Set.self) else {
            return "This version of macOS won't let me switch Bluetooth."
        }
        let wanted: Int32 = on ? 1 : 0
        if get() != wanted {
            set(wanted)
            Undo.add("turning Bluetooth \(on ? "on" : "off")") { _ = await setBluetooth(!on); return nil }
        }
        for _ in 0..<12 where get() != wanted { try? await Task.sleep(for: .milliseconds(250)) }
        return get() == wanted ? "Bluetooth is \(on ? "on" : "off")."
            : "Bluetooth didn't change. Check Jarvis in System Settings > Privacy & Security > Bluetooth."
    }

    private static func setWiFi(_ on: Bool) -> String {
        guard let wifi = CWWiFiClient.shared().interface() else { return "This Mac has no Wi-Fi." }
        do {
            let wasOn = wifi.powerOn()
            try wifi.setPower(on)
            if wasOn != on { Undo.add("turning Wi-Fi \(on ? "on" : "off")") { _ = setWiFi(wasOn); return nil } }
            return "Wi-Fi is \(on ? "on" : "off")."
        } catch {
            return "Couldn't switch Wi-Fi: \(error.localizedDescription)"
        }
    }

    private static func power(_ action: String) async -> String {
        let result = try? await runProcess("/usr/bin/pmset", [action], timeout: 5)
        return result?.status == 0 ? "Going to sleep." : "The Mac wouldn't go to sleep."
    }
}
