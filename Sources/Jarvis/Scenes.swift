import Foundation
import JarvisCore
import Observation

/// The scenes made up for you, kept on this Mac.
@MainActor @Observable
final class Scenes {
    static let shared = Scenes()
    private static let url = URL.applicationSupportDirectory.appending(path: "Jarvis/scenes.json")
    private(set) var book = SceneBook.load(from: url)
    /// The last one played, and when, for "do that again".
    @ObservationIgnored private var last: (scene: Fresh, at: Date)?

    func played(_ scene: Fresh, keep: Bool) {
        last = (scene, Date())
        if keep { book.keep(scene); try? book.save(to: Self.url) }
    }
    func remove(_ name: String) { book.remove(name); try? book.save(to: Self.url) }
    func asked(_ words: String) -> Fresh? { book.asked(words, last: last.flatMap { Date().timeIntervalSince($0.at) < 120 ? $0.scene : nil }) }
}
