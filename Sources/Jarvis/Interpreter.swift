import Foundation
import FoundationModels
import JarvisCore

/// Turns loose phrasing into Jarvis commands with Apple's model, which runs on this Mac for free.
enum Interpreter {
    static func interpret(_ transcript: String) async -> GuessOutcome {
        guard #available(macOS 26, *) else { return .giveUp }
        return checkGuess(await guess(transcript))
    }

    @available(macOS 26, *)
    @Generable
    struct Plan {
        @Guide(description: "Commands from the list, in order. Empty if none fits.")
        var commands: [String]
    }

    @available(macOS 26, *)
    private static func guess(_ transcript: String) async -> [String] {
        guard case .available = SystemLanguageModel.default.availability else { return [] }
        let session = LanguageModelSession(instructions: """
        Rewrite what the user said as commands for a Mac voice assistant. Use only these forms:
        play <song or artist>; pause; resume; next song; previous song; volume <0-100>; volume up; volume down; mute; unmute;
        brightness <0-100>; brightness up; brightness down; turn on bluetooth; turn off bluetooth; turn on wifi; turn off wifi;
        dark mode; light mode; go to sleep;
        open <app or website>; open <website> in <browser>; close <app>; search for <words>; search <website> for <words>; search youtube for <words>;
        new tab; close tab; next tab; previous tab; go back; go forward; refresh;
        scroll up; scroll down; scroll to top; scroll to bottom;
        copy; paste; undo; save; minimise; full screen; screenshot; lock screen

        Examples:
        "can you get my emails up" -> open email
        "tell me if i have new emails" or "what was the last email from mum" -> open email
        "can you see if there are any cheap golfs on auto trader" -> search auto trader for golf
        "get netflix going" -> open netflix
        "it's too loud" -> volume down
        "i can't hear it" or "it's too quiet" -> volume up
        "my eyes hurt" or "the screen is too bright" -> brightness down
        "shut spotify down" -> close spotify
        If the request can't be done with these, return no commands. Never invent a command.
        """)
        let step = await Trace.begin(.macAI, "Working out what you meant")
        let reply = try? await session.respond(to: transcript, generating: Plan.self,
                                               options: GenerationOptions(samplingMode: .greedy))
        let commands = reply?.content.commands ?? []
        await Trace.end(step, commands.isEmpty ? "It had no idea" : commands.joined(separator: ", then "), ok: !commands.isEmpty)
        return commands
    }
}
