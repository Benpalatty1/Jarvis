import Foundation
import Testing
@testable import JarvisCore

private func results(tracks: [String] = [], artists: [String] = [], playlists: [String] = []) -> Data {
    func items(_ names: [String], _ kind: String) -> String {
        names.enumerated().map { #"{"name":"\#($1)","uri":"spotify:\#(kind):\#(kind)\#($0)"}"# }.joined(separator: ",")
    }
    // Spotify really does put nulls in playlist results.
    let lists = (["null"] + (playlists.isEmpty ? [] : [items(playlists, "playlist")])).joined(separator: ",")
    return Data("""
    {"tracks":{"items":[\(items(tracks, "track"))]},"artists":{"items":[\(items(artists, "artist"))]},
     "playlists":{"items":[\(lists)]}}
    """.utf8)
}

@Test func challengeMatchesOpenSSL() {
    #expect(pkceChallenge(for: "dBjftJeZ4CVP-mB92K27uhbOUJ1wXkBfy8EnADW8Bnl")
        == "jOY6xGbWsJZknjbfHqP4aiU9IrRYzDgI1ol2hvtuC1c")
}
@Test func searchURLEncodesQuery() {
    let text = searchURL("rock & roll+").absoluteString
    #expect(text.hasPrefix("https://api.spotify.com/v1/search?"))
    #expect(text.contains("q=rock%20%26%20roll%2B"))
}
@Test func artistNamePlaysArtist() {
    let data = results(tracks: ["NOKIA"], artists: ["Drake"])
    #expect(pickURI(fromSearch: data, query: "drake") == "spotify:artist:artist0")
}
@Test func songTitleBeatsArtistAndPlaylistOfSameName() {
    let data = results(tracks: ["Headlines"], artists: ["Headlines"], playlists: ["Headlines"])
    #expect(pickURI(fromSearch: data, query: "headlines") == "spotify:track:track0")
}
@Test func playlistNamePlaysPlaylist() {
    let data = results(tracks: ["Something"], playlists: ["Rap Caviar"])
    #expect(pickURI(fromSearch: data, query: "rapcaviar") == "spotify:playlist:playlist0")
}
@Test func otherwisePlaysFirstTrack() {
    let data = results(tracks: ["Headlines", "Other"], artists: ["Drake"])
    #expect(pickURI(fromSearch: data, query: "headlines by drake") == "spotify:track:track0")
}
@Test func noResultsGivesNil() {
    #expect(pickURI(fromSearch: results(), query: "zzz") == nil)
    #expect(pickURI(fromSearch: Data("oops".utf8), query: "zzz") == nil)
}
@Test func rejectsMalformedURI() {
    let data = Data(#"{"tracks":{"items":[{"name":"x","uri":"spotify:track:a\" & quit"}]}}"#.utf8)
    #expect(pickURI(fromSearch: data, query: "x") == nil)
}
@Test func callbackNeedsMatchingState() {
    #expect(authorizationCode(fromRequest: "GET /callback?code=abc&state=s1 HTTP/1.1\r\n", state: "s1") == "abc")
    #expect(authorizationCode(fromRequest: "GET /callback?code=abc&state=bad HTTP/1.1\r\n", state: "s1") == nil)
    #expect(authorizationCode(fromRequest: "GET /favicon.ico HTTP/1.1\r\n", state: "s1") == nil)
}
