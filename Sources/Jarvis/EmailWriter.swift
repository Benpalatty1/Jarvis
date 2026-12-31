import Foundation
import FoundationModels
import JarvisCore

/// Writes a short email on this Mac. Falls back to the user's own words if the model isn't available.
enum EmailWriter {
    struct Draft: Sendable { var subject: String; var body: String }

    @available(macOS 26, *)
    @Generable
    struct Written {
        @Guide(description: "A short, plain subject line.")
        var subject: String
        @Guide(description: "One to three sentences saying only what the user asked to say. No greeting and no sign-off.")
        var message: String
    }

    static func write(to name: String, message: String) async -> Draft {
        let sender = NSFullUserName().split(separator: " ").first.map(String.init) ?? ""
        let opening = greeting(for: name)
        func body(_ text: String) -> String { "\(opening)\n\n\(text)\n\n\(sender)" }
        guard !message.isEmpty else { return Draft(subject: "", body: body("")) }

        if #available(macOS 26, *), case .available = SystemLanguageModel.default.availability {
            let session = LanguageModelSession(instructions: """
            You write short, friendly, natural emails in British English on the user's behalf, in the first person ("I").
            Say only what the user asked to say. Never add facts, reasons, times, names or promises they didn't mention.
            """)
            let prompt = "Write an email to \(name). What I want to say: \(message)"
            let step = await Trace.begin(.macAI, "Writing the email")
            if let written = try? await session.respond(to: prompt, generating: Written.self,
                                                        options: GenerationOptions(samplingMode: .greedy)).content {
                await Trace.end(step, written.subject)
                return Draft(subject: written.subject, body: body(written.message))
            }
            await Trace.end(step, "It couldn't, so I used your own words", ok: false)
        }
        return Draft(subject: "", body: body(message))
    }
}
