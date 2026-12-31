import Foundation

public struct Config: Codable, Equatable, Sendable {
    public var shortcutAllowList: [String] = []
    public var spotifyClientID: String?
    /// Names as you say them, and their email addresses.
    public var contacts: [String: String] = [:]
    /// Things you've taught Jarvis to do when you say a name.
    public var routines: [Routine] = []
    /// Facts you've told Jarvis about yourself.
    public var memories: [String] = []
    /// Whether answers are read aloud, and in which voice. Nil picks the best one on this Mac.
    public var speaks = true
    public var voice: String?
    /// The name of a `SoundSet`, or empty for silence.
    public var sounds = "Wooden taps"
    /// Whether "launch my missiles" and the like play an animation.
    public var tricks = true
    /// Whether the live view opens with Jarvis.
    public var showsLive = true

    public init() {}

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        shortcutAllowList = try values.decodeIfPresent([String].self, forKey: .shortcutAllowList) ?? []
        contacts = try values.decodeIfPresent([String: String].self, forKey: .contacts) ?? [:]
        routines = try values.decodeIfPresent([Routine].self, forKey: .routines) ?? []
        memories = try values.decodeIfPresent([String].self, forKey: .memories) ?? []
        speaks = try values.decodeIfPresent(Bool.self, forKey: .speaks) ?? true
        sounds = try values.decodeIfPresent(String.self, forKey: .sounds) ?? "Wooden taps"
        showsLive = try values.decodeIfPresent(Bool.self, forKey: .showsLive) ?? true
        tricks = try values.decodeIfPresent(Bool.self, forKey: .tricks) ?? true
        voice = try values.decodeIfPresent(String.self, forKey: .voice)
        let id = try values.decodeIfPresent(String.self, forKey: .spotifyClientID)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        spotifyClientID = id?.isEmpty == false ? id : nil
    }

    public static func load(from url: URL) -> Config {
        guard let data = try? Data(contentsOf: url),
              let config = try? JSONDecoder().decode(Config.self, from: data) else { return Config() }
        return config
    }

    /// Readable only by you, since it can hold addresses and facts about you.
    public func save(to url: URL) throws {
        let files = FileManager.default
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // A file with a typing mistake in it reads as empty, so keep it rather than losing what was there.
        if let old = try? Data(contentsOf: url), (try? JSONDecoder().decode(Config.self, from: old)) == nil {
            try old.write(to: url.appendingPathExtension("unreadable"), options: .atomic)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(self).write(to: url, options: .atomic)
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
