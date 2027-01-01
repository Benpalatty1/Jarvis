import Foundation

/// A family of short sounds, played on real recorded instruments.
public struct SoundSet: Sendable {
    public enum Cue: Int, CaseIterable, Sendable { case listening, heard, done, problem }

    struct Note { var key: Int, start: Double, loudness: Double }
    /// Something that plays along with every note: an instrument moved up or down, or a noise that stays put.
    enum Layer { case plays(Take.Source, up: Int = 0, Double = 1, held: Double = 0.5), noise(Take) }

    public let name: String, feel: String
    let layers: [Layer], cues: [[Note]]
    public static let rate = 44_100.0

    public static func named(_ name: String) -> SoundSet? { all.first { $0.name == name } }

    /// Each `take` is played slightly differently, the way a person would.
    func samples(_ cue: Cue, take: Int = 0) -> [Frame] {
        var chance = Chance(take * 4 + cue.rawValue), mix = Mix()
        for (i, note) in cues[cue.rawValue].enumerated() {
            let start = i == 0 ? 0 : note.start + chance.next() * 0.006, loudness = note.loudness * (1 + chance.next() * 0.1)
            let side = Double(note.key - 69) / 60 + chance.next() * 0.08
            for layer in layers {
                let sound = switch layer {
                case .plays(.file(let name), let up, let level, _): Take(.file(name), loudness: level).samples(speed: pow(2, (Double(note.key + up - 60) + chance.next() * 0.3) / 12))
                case .plays(let source, let up, let level, let held): Take(source, note.key + up, held: held, loudness: level).samples(speed: 1 + chance.next() * 0.0015)
                case .noise(let take): take.samples(speed: 1 + chance.next() * 0.04)
                }
                mix.add(sound, at: start, loudness: loudness, side: side)
            }
        }
        return mix.finished(loudest: 0.42 * (cues[cue.rawValue].map(\.loudness).max() ?? 1), wet: 14, limit: cue == .listening ? 0.8 : 1.9)  // You speak right after the first one.
    }

    /// The sound as a WAV file.
    public func wav(_ cue: Cue, take: Int = 0) -> Data { wavFile(samples(cue, take: take)) }

    private static func n(_ key: Int, _ start: Double = 0, _ loudness: Double = 1) -> Note { Note(key: key, start: start, loudness: loudness) }

    public static let all: [SoundSet] = [
        SoundSet(name: "Wooden taps", feel: "Warm marimba, short and tactile",
                 layers: [.plays(.instrument(12)), .noise(Take(.kit(), 77, loudness: 0.14))], cues: [
            [n(67), n(74, 0.09)], [n(74, 0, 0.7)], [n(67, 0, 0.8), n(71, 0.08, 0.8), n(74, 0.16, 0.85), n(79, 0.25)], [n(67, 0, 0.9), n(62, 0.14)]]),
        SoundSet(name: "Soft chime", feel: "Gentle vibraphone",
                 layers: [.plays(.instrument(11), held: 0.9), .plays(.instrument(8), 0.3)], cues: [
            [n(76, 0, 0.8), n(81, 0.1)], [n(81, 0, 0.7)], [n(81, 0, 0.8), n(85, 0.09, 0.8), n(88, 0.18)], [n(76, 0, 0.9), n(72, 0.16)]]),
        SoundSet(name: "Glass bell", feel: "Bright, delicate little bells",
                 layers: [.plays(.instrument(9), up: -12), .plays(.instrument(112), 0.35), .plays(.instrument(11), 0.3, held: 1.2)], cues: [
            [n(84, 0, 0.8)], [n(89, 0, 0.5)], [n(84, 0, 0.7), n(91, 0.12, 0.8)], [n(79, 0, 0.8), n(75, 0.16, 0.8)]]),
        SoundSet(name: "Bubble pop", feel: "Playful little pops", layers: [.plays(.file("Pop"))], cues: [
            [n(60), n(65, 0.1)], [n(67, 0, 0.8)], [n(58, 0, 0.8), n(63, 0.1, 0.9), n(70, 0.2)], [n(56), n(49, 0.15)]]),
        SoundSet(name: "Power up", feel: "Sci-fi crystals",
                 layers: [.plays(.instrument(98)), .plays(.instrument(38), up: -24, 0.35, held: 0.2)], cues: [
            [n(69, 0, 0.8), n(81, 0.12, 0.9)], [n(76, 0, 0.7)], [n(69, 0, 0.8), n(76, 0.1, 0.8), n(81, 0.2)], [n(69, 0, 0.9), n(57, 0.16, 0.9)]]),
        SoundSet(name: "Warm glow", feel: "Soft harp and electric piano",
                 layers: [.plays(.instrument(4), held: 0.9), .plays(.instrument(46), 0.45, held: 0.9)], cues: [
            [n(62, 0, 0.8), n(69, 0.1, 0.8)], [n(69, 0, 0.6)], [n(62, 0, 0.7), n(66, 0.09, 0.7), n(69, 0.18, 0.8)], [n(62, 0, 0.8), n(59, 0.17, 0.8)]]),
        SoundSet(name: "Crisp click", feel: "Minimal, like a good keyboard", layers: [.plays(.kit())], cues: [
            [n(37, 0, 0.9)], [n(75, 0, 0.5)], [n(37, 0, 0.8), n(76, 0.09, 0.9)], [n(77), n(77, 0.13, 0.8)]]),
        SoundSet(name: "Arcade", feel: "Retro game blips, electronic on purpose", layers: [.plays(.instrument(80, 1), held: 0.06)], cues: [
            [n(72, 0, 0.2), n(79, 0.07, 0.2)], [n(83, 0, 0.16)], [n(72, 0, 0.2), n(76, 0.07, 0.2), n(79, 0.14, 0.2), n(84, 0.21, 0.2)], [n(64, 0, 0.2), n(59, 0.12, 0.2)]]),
    ]
}

/// Lays sounds over each other.
struct Mix {
    private var frames: [Frame] = []

    /// `side` is where it comes from, from -1 for left to 1 for right.
    mutating func add(_ sound: [Float], at start: Double, loudness: Double, side: Double) {
        let first = max(Int(start * SoundSet.rate), 0), angle = (min(max(side, -1), 1) + 1) * .pi / 4
        let sides = Frame(Float(cos(angle)), Float(sin(angle))) * Float(loudness * 1.414)
        if frames.count < first + sound.count { frames += [Frame](repeating: .zero, count: first + sound.count - frames.count) }
        for (i, sample) in sound.enumerated() { frames[first + i] += sides * sample }
    }

    /// In a room, no louder than `loudest`, and fading to nothing by `limit` seconds.
    func finished(loudest: Double, turnUp: Bool = true, wet: Float, limit: Double) -> [Frame] {
        var result = Studio.shared.room(frames, wet: wet)
        let peak = result.reduce(Float(0)) { max($0, $1.max(), -$1.min()) }
        guard peak > 0 else { return [] }
        let last = result.lastIndex { max($0.max(), -$0.min()) > peak * 0.004 } ?? 0
        result = Array(result.prefix(min(last + 1, Int(limit * SoundSet.rate))))
        let gain = Float(loudest) / peak, fade = min(Int(0.15 * SoundSet.rate), result.count)
        for i in result.indices {
            let left = result.count - 1 - i
            result[i] *= (turnUp ? gain : min(gain, 1)) * (left < fade ? Float(left) / Float(fade) : 1)
        }
        return result
    }
}

/// Turns a sound into a file that can be played.
func wavFile(_ frames: [Frame]) -> Data {
    func bytes<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
    let size = UInt32(frames.count * 4), rate = UInt32(SoundSet.rate)
    var file = Data("RIFF".utf8) + bytes(36 + size) + Data("WAVEfmt ".utf8) + bytes(UInt32(16)) + bytes(UInt16(1)) + bytes(UInt16(2))
    file += bytes(rate) + bytes(rate * 4) + bytes(UInt16(4)) + bytes(UInt16(16)) + Data("data".utf8) + bytes(size)
    file += frames.flatMap { [Int16($0.x * 32_767).littleEndian, Int16($0.y * 32_767).littleEndian] }.withUnsafeBytes { Data($0) }
    return file
}
