import AVFoundation

@MainActor
final class Recorder {
    private var recorder: AVAudioRecorder?

    nonisolated static var format: [String: Any] { [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16_000, AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false,
    ] }

    nonisolated static func temporaryWAV() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("jarvis-\(UUID().uuidString).wav")
    }

    var isRecording: Bool { recorder?.isRecording ?? false }

    func start() -> Bool {
        discard()
        guard let recorder = try? AVAudioRecorder(url: Self.temporaryWAV(), settings: Self.format) else { return false }
        self.recorder = recorder
        if recorder.record() { return true }
        discard()
        return false
    }

    /// The caller owns the returned file and must delete it.
    func stop() -> URL? {
        defer { recorder = nil }
        recorder?.stop()
        return recorder?.url
    }

    func discard() {
        if let url = stop() { try? FileManager.default.removeItem(at: url) }
    }
}
