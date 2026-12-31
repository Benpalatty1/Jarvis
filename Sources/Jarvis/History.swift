import Foundation

/// The last commands heard and what came of them, kept only on this Mac to show what went wrong.
enum History {
    static let url = URL.applicationSupportDirectory.appending(path: "Jarvis/history.txt")

    static func add(heard: String, result: String) {
        let old = ((try? String(contentsOf: url, encoding: .utf8)) ?? "").split(separator: "\n").suffix(199)
        let time = Date().formatted(date: .abbreviated, time: .standard)
        let lines = old + ["\(time) | heard: \(heard) | \(result)".replacing("\n", with: " ")[...]]
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? Data((lines.joined(separator: "\n") + "\n").utf8).write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
