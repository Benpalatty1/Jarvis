import AppKit
import JarvisCore
import Network
import Security

enum SpotifyError: LocalizedError {
    case notSignedIn, signInFailed, unavailable(Int)

    var errorDescription: String? {
        switch self {
        case .notSignedIn: "Sign in to Spotify from the Jarvis menu."
        case .signInFailed: "Spotify sign-in didn't finish. Try again from the Jarvis menu."
        case .unavailable(403): "Spotify refused the search. Its developer apps may need a Premium account."
        case .unavailable(let status): "Spotify search failed (error \(status))."
        }
    }
}

/// Signs in with PKCE, so there is no client secret, and asks for no access to the account.
@MainActor
final class SpotifyAuth {
    static let shared = SpotifyAuth()
    private static let redirect = "http://127.0.0.1:8899/callback"

    private struct Tokens: Codable { var access: String; var refresh: String; var expires: Date }
    private var listener: NWListener?

    func signIn(clientID: String) async throws {
        let verifier = Self.randomString(), state = Self.randomString()
        let url = URL(string: "https://accounts.spotify.com/authorize?" + formEncoded([
            "client_id": clientID, "response_type": "code", "redirect_uri": Self.redirect,
            "state": state, "code_challenge_method": "S256", "code_challenge": pkceChallenge(for: verifier),
        ]))!
        let code = try await waitForCode(state: state) { NSWorkspace.shared.open(url) }
        try await requestTokens(["grant_type": "authorization_code", "code": code, "redirect_uri": Self.redirect,
                                 "client_id": clientID, "code_verifier": verifier], oldRefresh: nil)
    }

    func search(_ query: String, clientID: String) async throws -> String? {
        guard var tokens = Self.load() else { throw SpotifyError.notSignedIn }
        if tokens.expires < Date().addingTimeInterval(60) {
            try await requestTokens(["grant_type": "refresh_token", "refresh_token": tokens.refresh,
                                     "client_id": clientID], oldRefresh: tokens.refresh)
            guard let fresh = Self.load() else { throw SpotifyError.notSignedIn }
            tokens = fresh
        }
        var request = URLRequest(url: searchURL(query), timeoutInterval: 10)
        request.setValue("Bearer \(tokens.access)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw SpotifyError.notSignedIn }
        guard status == 200 else { throw SpotifyError.unavailable(status) }
        return pickURI(fromSearch: data, query: query)
    }

    private func requestTokens(_ fields: KeyValuePairs<String, String>, oldRefresh: String?) async throws {
        struct Reply: Decodable { let access_token: String; let refresh_token: String?; let expires_in: Double }
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!, timeoutInterval: 10)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(formEncoded(fields).utf8)
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        // A server problem doesn't mean the sign-in has expired.
        if oldRefresh != nil, status == 429 || status >= 500 { throw SpotifyError.unavailable(status) }
        guard status == 200,
              let reply = try? JSONDecoder().decode(Reply.self, from: data),
              let refresh = reply.refresh_token ?? oldRefresh else {
            throw oldRefresh == nil ? SpotifyError.signInFailed : SpotifyError.notSignedIn
        }
        try Self.save(Tokens(access: reply.access_token, refresh: refresh,
                             expires: Date().addingTimeInterval(reply.expires_in)))
    }

    // MARK: Browser redirect

    /// Listens on this Mac only, for up to three minutes, until the browser returns with our `state`.
    private func waitForCode(state: String, whenReady openBrowser: @escaping @MainActor () -> Void) async throws -> String {
        listener?.cancel()
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 8899)
        parameters.allowLocalEndpointReuse = true
        let listener = try NWListener(using: parameters)
        self.listener = listener
        defer { listener.cancel() }

        let codes = AsyncStream<String> { stream in
            listener.stateUpdateHandler = { status in
                switch status {
                case .ready: Task { @MainActor in openBrowser() }
                case .failed, .cancelled: stream.finish()
                default: break
                }
            }
            listener.newConnectionHandler = { connection in
                connection.start(queue: .main)
                connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { data, _, _, _ in
                    let code = authorizationCode(fromRequest: String(decoding: data ?? Data(), as: UTF8.self), state: state)
                    let text = code == nil ? "Jarvis didn't get a Spotify sign-in." : "Jarvis is signed in to Spotify. You can close this tab."
                    let reply = "HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nConnection: close\r\nContent-Length: \(text.utf8.count)\r\n\r\n\(text)"
                    connection.send(content: Data(reply.utf8), completion: .contentProcessed { _ in
                        connection.cancel()
                        if let code { stream.yield(code) }
                    })
                }
            }
            listener.start(queue: .main)
        }
        let timeout = Task {
            try await Task.sleep(for: .seconds(180))
            listener.cancel()
        }
        defer { timeout.cancel() }
        for await code in codes { return code }
        throw SpotifyError.signInFailed
    }

    private static func randomString() -> String {
        var generator = SystemRandomNumberGenerator()
        return base64URL(Data((0..<48).map { _ in UInt8.random(in: .min ... .max, using: &generator) }))
    }

    // MARK: Keychain

    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: "com.local.jarvis", kSecAttrAccount: "spotify",
    ]

    private static func save(_ tokens: Tokens) throws {
        SecItemDelete(item as CFDictionary)
        let added = item.merging([kSecValueData: try JSONEncoder().encode(tokens)]) { $1 }
        guard SecItemAdd(added as CFDictionary, nil) == errSecSuccess else { throw SpotifyError.signInFailed }
    }

    private static func load() -> Tokens? {
        var found: CFTypeRef?
        let query = item.merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return try? JSONDecoder().decode(Tokens.self, from: data)
    }
}
