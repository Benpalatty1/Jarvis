import AppKit
import FoundationModels
import JarvisCore

/// Remembers what Jarvis last did on a page, so "Avengers tickets" straight after going to Vue means on Vue.
@MainActor
enum Conversation {
    private static var last: (request: String, search: String?, app: URL, at: Date)?
    private static let memory: TimeInterval = 5 * 60

    /// Notes a finished request. Only requests that led to a web page can be followed up.
    static func note(_ request: String, steps: [Command], in app: URL?) {
        var search: String?, reachedPage = false
        for step in steps {
            switch step {
            case .search(let query, _), .searchSite(let query, _), .searchHere(let query): (search, reachedPage) = (query, true)
            case .open(let name): (search, reachedPage) = (name, true)
            case .click: reachedPage = true
            default: break
            }
        }
        if reachedPage, let app { last = (request, search ?? last?.search, app.standardizedFileURL, Date()) }
    }

    /// The steps for a request that carries on from the last one, or nil if it stands alone.
    static func followUp(_ transcript: String) async -> [Command]? {
        guard let query = followUpQuery(transcript), let last, Date().timeIntervalSince(last.at) < memory,
              // Only in the app Jarvis was using. The user may have moved on to something else.
              let app = NSWorkspace.shared.frontmostApplication, app.bundleURL?.standardizedFileURL == last.app,
              let page = Clicker.pageAddress(pid: app.processIdentifier), let host = page.host(),
              mayFollowUp(on: host, after: last.request) else { return nil }
        let onGoogle = host.hasPrefix("www.google.") && page.path() == "/search"
        let title = Clicker.pageTitle(pid: app.processIdentifier) ?? ""
        let place = onGoogle ? "Google results for \"\(last.search ?? last.request)\"" : "\(title.prefix(80)) (\(host))"
        let isCar = searchableSite(at: page) == "autotrader" && namesCarMake(query)
        if !isCar {
            guard await Judge.belongs(transcript, to: place, after: last.request) else { return nil }
        }
        // From Google's results, go into the site that was looked up first.
        return onGoogle ? [.click("first result"), .searchHere(query)] : [.searchHere(query)]
    }

    static var lastSearch: String? { last?.search }
}

/// Small judgements made by Apple's model, which runs on this Mac for free.
enum Judge {
    @available(macOS 26, *)
    @Generable
    enum Kind { case here, elsewhere, neither }

    @available(macOS 26, *)
    @Generable
    struct Choice {
        @Guide(description: "here: something to look for on the page they are on. elsewhere: a new, unrelated topic for the whole web. neither: chatter, or not something to search for.")
        var kind: Kind
    }

    @available(macOS 26, *)
    @Generable
    struct Answer { var isPlace: Bool }

    static func belongs(_ said: String, to page: String, after request: String) async -> Bool {
        guard #available(macOS 26, *), case .available = SystemLanguageModel.default.availability else { return false }
        let session = LanguageModelSession(instructions: """
        Someone is using a computer by voice. You are told the web page in front of them, and what they just said. Decide what they mean.
        here: the thing they said could be found on that website, or on the website they just searched for. On a cinema's site, a film is "here". On a shop's site, a product is "here". On a video site, any person, channel, song or show is "here".
        elsewhere: they want to look something up, but that website would not have it, such as the weather while on a shop's site.
        neither: it is not a thing to look up, such as "yeah", "what", or talking to somebody else.
        """)
        let step = await Trace.begin(.macAI, "Deciding if you mean the page that's open", page)
        let reply = try? await session.respond(to: "Page in front: \(page)\nTheir last request: \(request)\nThey now said: \(said)",
                                               generating: Choice.self, options: GenerationOptions(samplingMode: .greedy))
        await Trace.end(step, reply?.content.kind == .here ? "Yes, look on this page" : "No, it's something new")
        return reply?.content.kind == .here
    }

    /// Whether words name a website or company, as in "tickets on Vue", rather than "things to do on Saturday".
    static func isWebsite(_ name: String, lookingFor query: String? = nil) async -> Bool {
        if siteURL(name) != nil || isSearchable(name) { return true }
        guard #available(macOS 26, *), case .available = SystemLanguageModel.default.availability else { return false }
        let session = LanguageModelSession(instructions: """
        Decide whether the words name a company, shop, cinema, app or website that people visit online. Days, places in general, events and ordinary words are not.
        """)
        let question = query.map { "Words: \(name)\nThey were looking for \($0) there." } ?? "Words: \(name)"
        let step = await Trace.begin(.macAI, "Deciding if “\(name)” is a website")
        let reply = try? await session.respond(to: question, generating: Answer.self, options: GenerationOptions(samplingMode: .greedy))
        await Trace.end(step, reply?.content.isPlace == true ? "Yes" : "No")
        return reply?.content.isPlace ?? false
    }
}
