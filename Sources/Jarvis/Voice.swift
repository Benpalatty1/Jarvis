import AVFoundation
import JarvisCore

/// Reads answers aloud with a voice that's already on this Mac.
@MainActor
enum Voice {
    private static let speaker = AVSpeechSynthesizer()
    private static let listener = Listener()
    /// Kept here because the synthesizer only says it's speaking a moment after it's asked to.
    private static var current: ObjectIdentifier?

    private final class Listener: NSObject, AVSpeechSynthesizerDelegate {
        nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish speech: AVSpeechUtterance) { ended(speech) }
        nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel speech: AVSpeechUtterance) { ended(speech) }
        private nonisolated func ended(_ speech: AVSpeechUtterance) {
            let id = ObjectIdentifier(speech)
            Task { @MainActor in if Voice.current == id { Voice.current = nil } }
        }
    }

    static func say(_ text: String, voice: String?) {
        stop()
        let words = spokenVersion(text)
        guard !words.isEmpty, let chosen = chosen(voice) else { return }
        let speech = AVSpeechUtterance(string: words)
        speech.voice = chosen
        speech.rate = AVSpeechUtteranceDefaultSpeechRate * 1.05
        if Sounds.isPlaying { speech.preUtteranceDelay = 0.45 }  // Lets the sound finish first.
        speaker.delegate = listener
        current = ObjectIdentifier(speech)
        speaker.speak(speech)
    }

    /// The voice answers will be read in, or nil if there's only the robotic kind and none was picked.
    static func chosen(_ id: String?) -> AVSpeechSynthesisVoice? {
        voiceToUse(chosen: id, from: best.map { VoiceChoice(id: $0.identifier, language: $0.language, quality: $0.quality.rawValue) })
            .flatMap { AVSpeechSynthesisVoice(identifier: $0) }
    }

    static func stop() {
        current = nil
        speaker.stopSpeaking(at: .immediate)
    }
    static var isSpeaking: Bool { current != nil }

    /// English voices, best first, leaving out the joke ones.
    static var best: [AVSpeechSynthesisVoice] {
        func rank(_ voice: AVSpeechSynthesisVoice) -> Int {
            voice.quality.rawValue * 10 + (voice.language == "en-GB" ? 5 : 0) + (voice.identifier.contains("eloquence") ? -4 : 0)
        }
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") && !$0.voiceTraits.contains(.isNoveltyVoice) && !$0.voiceTraits.contains(.isPersonalVoice) }
            .sorted { (rank($0), $1.name) > (rank($1), $0.name) }
    }
}
