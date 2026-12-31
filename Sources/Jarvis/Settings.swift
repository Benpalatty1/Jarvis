import Foundation
import JarvisCore
import Observation

/// Jarvis's settings, saved to one file on this Mac whenever they change.
@MainActor @Observable
final class Settings {
    static let shared = Settings()
    static let url = URL.applicationSupportDirectory.appending(path: "Jarvis/config.json")

    var config: Config { didSet { if config != oldValue { save() } } }
    /// Why the last change couldn't be saved, if it couldn't.
    private(set) var problem: String?

    private init() { config = Config.load(from: Self.url) }

    private func save() {
        do { try config.save(to: Self.url); problem = nil }
        catch { problem = "I couldn't save that: \(error.localizedDescription)" }
    }
}
