import AVFoundation

/// One moment of sound, left and right.
typealias Frame = SIMD2<Float>

/// Part of a real recording: an instrument, an animal, the weather. They come with every Mac, so nothing is shipped or downloaded.
struct Take: Hashable, Sendable {
    /// An instrument (and its variation) or a kit of noises from the Mac's own library, or one of its alert sounds.
    enum Source: Hashable, Sendable { case instrument(Int, Int = 0), kit(Int = 0), file(String) }
    enum Shape: Sendable { case natural, swell, fade }

    var source: Source, key: Int, held: Double, from: Double, length: Double, loudness: Double, slide: Double, shape: Shape

    /// `key` is the note, where 60 is middle C. `slide` is how many notes it moves by the end.
    init(_ source: Source, _ key: Int = 60, held: Double = 3, from: Double = 0, length: Double = 3, loudness: Double = 1, slide: Double = 0, shape: Shape = .natural) {
        self.source = source; self.key = key; self.held = held; self.from = from
        self.length = length; self.loudness = loudness; self.slide = slide; self.shape = shape
    }

    /// Empty if this Mac doesn't have the recording.
    func samples(speed: Double) -> [Float] {
        let original = Studio.shared.recording(source, key: key, held: held)
        let count = Int(length * SoundSet.rate), fade = 0.02 * SoundSet.rate
        var result: [Float] = [], place = from * SoundSet.rate
        result.reserveCapacity(min(count, original.count))
        while result.count < count, Int(place) + 1 < original.count {
            let i = Int(place), part = Float(place - Double(i)), through = Double(result.count) / Double(count)
            let shaped = switch shape { case .natural: 1.0; case .swell: sin(through * .pi); case .fade: pow(1 - through, 2) }
            result.append((original[i] * (1 - part) + original[i + 1] * part) * Float(shaped * loudness))
            place += speed * (slide == 0 ? 1 : pow(2, slide * through / 12))
        }
        for i in 0..<min(Int(fade), result.count) { result[result.count - 1 - i] *= Float(Double(i) / fade) }
        return result
    }
}

/// Plays recordings silently into memory, and puts finished sounds in a room.
final class Studio: @unchecked Sendable {
    static let shared = Studio()
    private static let library = URL(fileURLWithPath: "/System/Library/Components/CoreAudio.component/Contents/Resources/gs_instruments.dls")
    private struct Request: Hashable { var source: Take.Source, key: Int, held: Double }

    private let lock = NSLock(), format = AVAudioFormat(standardFormatWithSampleRate: SoundSet.rate, channels: 2)!
    private var kept: [Request: [Float]] = [:]
    private lazy var stage: (engine: AVAudioEngine, sampler: AVAudioUnitSampler)? = {
        let sampler = AVAudioUnitSampler()
        return engine(playing: [sampler]).map { ($0, sampler) }
    }()

    /// The whole recording at an even loudness, without any silence before it.
    func recording(_ source: Take.Source, key: Int, held: Double) -> [Float] {
        lock.withLock {
            let request = Request(source: source, key: key, held: held)
            if let ready = kept[request] { return ready }
            var sound = switch source {
            case .file(let name): file(name)
            case .instrument(let program, let variation): play(program, bank: kAUSampler_DefaultMelodicBankMSB, variation, key: key, held: held)
            case .kit(let program): play(program, bank: kAUSampler_DefaultPercussionBankMSB, 0, key: key, held: held)
            }
            let loudest = sound.map(abs).max() ?? 0
            if loudest > 0.001 {
                let first = sound.firstIndex { abs($0) > loudest * 0.02 } ?? 0, last = sound.lastIndex { abs($0) > loudest * 0.003 } ?? 0
                sound = sound[first...last].map { $0 / loudest }
            } else { sound = [] }
            kept[request] = sound
            return sound
        }
    }

    /// The same sound as you'd hear it in a small room.
    func room(_ dry: [Frame], wet: Float) -> [Frame] {
        let player = AVAudioPlayerNode(), reverb = AVAudioUnitReverb(), count = dry.count + Int(0.5 * SoundSet.rate)
        reverb.loadFactoryPreset(.smallRoom)
        reverb.wetDryMix = wet
        guard !dry.isEmpty, let engine = engine(playing: [player, reverb]),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(dry.count)), let sides = buffer.floatChannelData else { return dry }
        buffer.frameLength = buffer.frameCapacity
        for (i, frame) in dry.enumerated() { sides[0][i] = frame.x; sides[1][i] = frame.y }
        player.scheduleBuffer(buffer)
        player.play()
        return render(engine, count)
    }

    private func engine(playing nodes: [AVAudioNode]) -> AVAudioEngine? {
        let engine = AVAudioEngine()
        do {
            try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
            for node in nodes { engine.attach(node) }
            for (node, next) in zip(nodes, nodes.dropFirst() + [engine.mainMixerNode]) { engine.connect(node, to: next, format: format) }
            try engine.start()
            return engine
        } catch { return nil }
    }

    private func render(_ engine: AVAudioEngine, _ count: Int) -> [Frame] {
        guard let buffer = AVAudioPCMBuffer(pcmFormat: engine.manualRenderingFormat, frameCapacity: 4096) else { return [] }
        var result: [Frame] = []
        result.reserveCapacity(count)
        while result.count < count {
            guard (try? engine.renderOffline(AVAudioFrameCount(min(4096, count - result.count)), to: buffer)) == .success,
                  buffer.frameLength > 0, let sides = buffer.floatChannelData else { break }
            for i in 0..<Int(buffer.frameLength) { result.append([sides[0][i], sides[1][i]]) }
        }
        return result
    }

    private func play(_ program: Int, bank: Int, _ variation: Int, key: Int, held: Double) -> [Float] {
        guard let stage else { return [] }
        stage.sampler.reset()
        guard (try? stage.sampler.loadSoundBankInstrument(at: Self.library, program: UInt8(program), bankMSB: UInt8(bank), bankLSB: UInt8(variation))) != nil else { return [] }
        _ = render(stage.engine, 1024)  // Clears whatever played before.
        stage.sampler.startNote(UInt8(key), withVelocity: 100, onChannel: 0)
        let first = render(stage.engine, Int(held * SoundSet.rate))
        stage.sampler.stopNote(UInt8(key), onChannel: 0)
        return (first + render(stage.engine, Int(1.5 * SoundSet.rate))).map { ($0.x + $0.y) / 2 }
    }

    private func file(_ name: String) -> [Float] {
        guard let file = try? AVAudioFile(forReading: URL(fileURLWithPath: "/System/Library/Sounds/\(name).aiff")),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil, let sides = buffer.floatChannelData, buffer.frameLength > 1 else { return [] }
        let step = file.processingFormat.sampleRate / SoundSet.rate
        return (0..<Int(Double(buffer.frameLength - 1) / step)).map { sides[0][Int(Double($0) * step)] }
    }
}

/// The same "chance" every time, so a sound can be made twice and match.
struct Chance {
    var state: UInt64
    init(_ seed: Int) { state = UInt64(truncatingIfNeeded: seed &+ 1) &* 0x9E37_79B9_7F4A_7C15 | 1 }
    /// From -1 to 1.
    mutating func next() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state >> 11) / Double(1 << 52) - 1
    }
}
