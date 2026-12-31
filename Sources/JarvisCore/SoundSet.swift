import Foundation

/// A family of short sounds, made from notes rather than stored as recordings.
public struct SoundSet: Sendable {
    public enum Cue: Int, CaseIterable, Sendable { case listening, heard, done, problem }

    struct Note { var pitch: Double, start: Double, length: Double, loudness = 1.0, glide: Double? = nil, attack = 0.004 }
    /// What gives an instrument its character: extra tones above the note, and how fast each fades.
    typealias Overtone = (ratio: Double, loudness: Double, length: Double)
    enum Wave { case sine, triangle, square }

    public let name: String, feel: String
    let overtones: [Overtone], wave: Wave, cues: [[Note]]
    public static let rate = 44_100.0

    public static func named(_ name: String) -> SoundSet? { all.first { $0.name == name } }

    func samples(_ cue: Cue) -> [Double] {
        let notes = cues[cue.rawValue], quiet = 0.0001
        var result = [Double](repeating: 0, count: Int((notes.map { $0.start + $0.attack + $0.length }.max()! + 0.01) * Self.rate))
        for note in notes {
            for tone in overtones {
                let peak = max(note.loudness * tone.loudness * 0.5, 0.0002), fade = note.length * tone.length
                let first = Int(note.start * Self.rate), count = Int((note.attack + fade) * Self.rate)
                var turn = 0.0
                for i in 0..<count where first + i < result.count {
                    let time = Double(i) / Self.rate
                    let slide = min(time / (note.length * 0.8), 1)
                    let pitch = note.pitch * tone.ratio * pow((note.glide ?? note.pitch) / note.pitch, slide)
                    turn = (turn + pitch / Self.rate).truncatingRemainder(dividingBy: 1)
                    let level = time < note.attack ? quiet * pow(peak / quiet, time / note.attack) : peak * pow(quiet / peak, (time - note.attack) / fade)
                    let shape = switch wave {
                    case .sine: sin(turn * 2 * .pi)
                    case .triangle: 4 * abs((turn + 0.75).truncatingRemainder(dividingBy: 1) - 0.5) - 1
                    case .square: turn < 0.5 ? 1.0 : -1.0
                    }
                    result[first + i] += shape * level * 0.45
                }
            }
        }
        return result.map { min(max($0, -1), 1) }
    }

    /// The sound as a WAV file.
    public func wav(_ cue: Cue) -> Data { wavFile(samples(cue)) }

    private static func n(_ pitch: Double, _ start: Double, _ length: Double, _ loudness: Double = 1, to glide: Double? = nil, a attack: Double = 0.004) -> Note {
        Note(pitch: pitch, start: start, length: length, loudness: loudness, glide: glide, attack: attack)
    }
    private static let pure: [Overtone] = [(1, 1, 1)], warm: [Overtone] = [(1, 1, 1), (1.005, 0.7, 1), (2, 0.2, 0.7)]

    public static let all: [SoundSet] = [
        SoundSet(name: "Wooden taps", feel: "Warm marimba, short and tactile", overtones: [(1, 1, 1), (3.9, 0.3, 0.25)], wave: .sine, cues: [
            [n(392, 0, 0.22), n(587, 0.08, 0.28)], [n(587, 0, 0.18, 0.8)],
            [n(392, 0, 0.2), n(494, 0.07, 0.2), n(587, 0.14, 0.2), n(784, 0.21, 0.4)], [n(392, 0, 0.22), n(294, 0.12, 0.35)]]),
        SoundSet(name: "Soft chime", feel: "Gentle and clear", overtones: [(1, 1, 1), (2, 0.25, 0.6)], wave: .sine, cues: [
            [n(659, 0, 0.35), n(880, 0.09, 0.5)], [n(880, 0, 0.3, 0.7)],
            [n(880, 0, 0.35, 0.8), n(1109, 0.08, 0.4, 0.8), n(1319, 0.16, 0.7)], [n(659, 0, 0.35), n(523, 0.14, 0.55)]]),
        SoundSet(name: "Glass bell", feel: "Bright, delicate, long ring", overtones: [(1, 1, 1), (2.76, 0.45, 0.6), (5.4, 0.2, 0.35)], wave: .sine, cues: [
            [n(1047, 0, 0.9, 0.8)], [n(1397, 0, 0.5, 0.5)],
            [n(1047, 0, 0.7, 0.7), n(1568, 0.11, 1.2, 0.8)], [n(784, 0, 0.6, 0.8), n(622, 0.15, 0.9, 0.8)]]),
        SoundSet(name: "Bubble pop", feel: "Playful little pops", overtones: pure, wave: .sine, cues: [
            [n(380, 0, 0.11, to: 900)], [n(700, 0, 0.08, 0.8, to: 1200)],
            [n(380, 0, 0.09, to: 800), n(520, 0.1, 0.12, to: 1300)], [n(600, 0, 0.13, to: 260), n(420, 0.14, 0.16, to: 180)]]),
        SoundSet(name: "Power up", feel: "Sci-fi", overtones: warm, wave: .triangle, cues: [
            [n(180, 0, 0.34, 0.9, to: 720, a: 0.04), n(1440, 0.24, 0.35, 0.25)], [n(720, 0, 0.16, 0.7, to: 960)],
            [n(360, 0, 0.2, 0.8, to: 720), n(1080, 0.15, 0.5, 0.6), n(1440, 0.2, 0.6, 0.35)], [n(520, 0, 0.4, 0.9, to: 150, a: 0.02)]]),
        SoundSet(name: "Warm glow", feel: "Soft and calm", overtones: warm, wave: .sine, cues: [
            [n(294, 0, 0.7, 0.8, a: 0.07), n(440, 0.08, 0.8, 0.7, a: 0.07)], [n(440, 0, 0.45, 0.6, a: 0.04)],
            [n(294, 0, 0.9, 0.6, a: 0.05), n(370, 0.06, 0.9, 0.6, a: 0.05), n(440, 0.12, 1.1, 0.6, a: 0.05)], [n(294, 0, 0.7, 0.7, a: 0.05), n(247, 0.15, 0.9, 0.7, a: 0.05)]]),
        SoundSet(name: "Crisp click", feel: "Minimal, like a good keyboard", overtones: pure, wave: .sine, cues: [
            [n(190, 0, 0.07, 1.2, to: 120), n(2100, 0, 0.025, 0.5)], [n(240, 0, 0.05, to: 170), n(2600, 0, 0.02, 0.4)],
            [n(190, 0, 0.06, 1.1, to: 130), n(2100, 0, 0.02, 0.5), n(260, 0.09, 0.07, 1.2, to: 180), n(2800, 0.09, 0.025, 0.5)],
            [n(130, 0, 0.1, 1.3, to: 80), n(130, 0.13, 0.12, 1.3, to: 70)]]),
        SoundSet(name: "Arcade", feel: "Retro game blips", overtones: pure, wave: .square, cues: [
            [n(523, 0, 0.07, 0.35), n(784, 0.07, 0.12, 0.35)], [n(988, 0, 0.07, 0.3)],
            [n(523, 0, 0.07, 0.35), n(659, 0.07, 0.07, 0.35), n(784, 0.14, 0.07, 0.35), n(1047, 0.21, 0.2, 0.35)], [n(330, 0, 0.11, 0.35), n(247, 0.12, 0.22, 0.35)]]),
    ]
}

/// Turns a sound into a file that can be played.
public func wavFile(_ samples: [Double]) -> Data {
    func bytes<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
    let size = UInt32(samples.count * 2), rate = UInt32(SoundSet.rate)
    var file = Data("RIFF".utf8) + bytes(36 + size) + Data("WAVEfmt ".utf8) + bytes(UInt32(16)) + bytes(UInt16(1)) + bytes(UInt16(1))
    file += bytes(rate) + bytes(rate * 2) + bytes(UInt16(2)) + bytes(UInt16(16)) + Data("data".utf8) + bytes(size)
    file += samples.map { Int16($0 * 32_767).littleEndian }.withUnsafeBytes { Data($0) }
    return file
}
