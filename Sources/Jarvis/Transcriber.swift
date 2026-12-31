import AVFoundation
import JarvisCore

enum TranscriberError: LocalizedError {
    case handyMissing, tooSlow, noResult

    var errorDescription: String? {
        switch self {
        case .handyMissing: "Jarvis needs the free app Handy to understand speech. Get it from handy.computer and put it in your Applications folder."
        case .tooSlow: "Understanding that took too long, so I gave up. Try again."
        case .noResult: "Handy couldn't transcribe that. Open Handy and check that the model called Parakeet Unified English is downloaded."
        }
    }
}

/// Uses Handy's own model, on this Mac.
enum Transcriber {
    /// Pinned, because Handy's own setting may be a chat-style model that answers instead of transcribing.
    /// English-only, because the multilingual one sometimes wrote English in Russian letters.
    private static let model = "handy-computer/parakeet-unified-en-0.6b-gguf/parakeet-unified-en-0.6b-Q8_0.gguf"
    private static let handy = "/Applications/Handy.app/Contents/MacOS/handy"

    /// Deletes the recording afterwards, whatever happens.
    static func transcribe(_ wav: URL, timeout: TimeInterval = 15) async throws -> String {
        defer { try? FileManager.default.removeItem(at: wav) }
        guard FileManager.default.isExecutableFile(atPath: handy) else { throw TranscriberError.handyMissing }
        let result = try await runProcess(handy, ["--transcribe-file", wav.path, "--json", "--model", model], timeout: timeout)
        if result.timedOut { throw TranscriberError.tooSlow }
        guard result.status == 0, let text = transcriptText(fromHandyOutput: result.output) else {
            throw TranscriberError.noResult
        }
        return text
    }

    static func isReady() async -> Bool {
        struct Model: Decodable { var id: String, is_downloaded: Bool }
        guard FileManager.default.isExecutableFile(atPath: handy),
              let result = try? await runProcess(handy, ["--list-models", "--json"], timeout: 20),
              let start = result.output.firstIndex(of: "["), let end = result.output.lastIndex(of: "]"),
              let models = try? JSONDecoder().decode([Model].self, from: Data(result.output[start...end].utf8)) else { return false }
        return models.contains { $0.id == model && $0.is_downloaded }
    }

    /// The first run after a restart takes several seconds, so do it on a second of silence.
    static func warmUp() async {
        let url = Recorder.temporaryWAV()
        do {
            let file = try AVAudioFile(forWriting: url, settings: Recorder.format)
            guard let silence = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 16_000) else { return }
            silence.frameLength = 16_000
            try file.write(from: silence)
            file.close()
        } catch { return }
        _ = try? await transcribe(url, timeout: 60)
    }
}
