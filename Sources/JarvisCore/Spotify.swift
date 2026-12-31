import CryptoKit
import Foundation

public func base64URL(_ data: Data) -> String {
    data.base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
}

public func pkceChallenge(for verifier: String) -> String {
    base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
}

/// Percent-encodes everything except unreserved characters, for queries and form bodies.
public func formEncoded(_ fields: KeyValuePairs<String, String>) -> String {
    let safe = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
    return fields.map { "\($0)=\($1.addingPercentEncoding(withAllowedCharacters: safe) ?? "")" }.joined(separator: "&")
}

public func searchURL(_ query: String) -> URL {
    URL(string: "https://api.spotify.com/v1/search?"
        + formEncoded(["q": query, "type": "track,artist,playlist", "limit": "5"]))!
}

/// A song, artist or playlist whose name is exactly what was said wins, in that order; otherwise the top song.
public func pickURI(fromSearch data: Data, query: String) -> String? {
    struct Item: Decodable { let name: String; let uri: String }
    struct Page: Decodable { let items: [Item?] }
    struct Results: Decodable { let tracks: Page?; let artists: Page?; let playlists: Page? }

    guard let results = try? JSONDecoder().decode(Results.self, from: data) else { return nil }
    func valid(_ page: Page?) -> [Item] {
        (page?.items ?? []).compactMap { $0 }
            .filter { $0.uri.wholeMatch(of: #/spotify:(track|artist|playlist):[A-Za-z0-9]+/#) != nil }
    }
    func key(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }

    let tracks = valid(results.tracks)
    let candidates = tracks + valid(results.artists) + valid(results.playlists)
    return (candidates.first { key($0.name) == key(query) } ?? tracks.first)?.uri
}

/// Reads the sign-in code from the browser's redirect, ignoring anything we didn't start.
public func authorizationCode(fromRequest request: String, state: String) -> String? {
    let parts = request.prefix { !$0.isNewline }.split(separator: " ")
    guard parts.count >= 2, let url = URLComponents(string: String(parts[1])), url.path == "/callback" else { return nil }
    func value(_ name: String) -> String? { url.queryItems?.first { $0.name == name }?.value }
    return value("state") == state ? value("code") : nil
}
