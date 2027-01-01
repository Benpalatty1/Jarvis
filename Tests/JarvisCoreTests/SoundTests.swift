import Foundation
import Testing
@testable import JarvisCore

private func level(_ sample: Frame) -> Double { Double(max(abs(sample.x), abs(sample.y))) }

@Test func everySetHasAllFourSounds() {
    #expect(SoundSet.all.count == 8 && Set(SoundSet.all.map(\.name)).count == 8)
    for set in SoundSet.all {
        for cue in SoundSet.Cue.allCases {
            let wave = set.samples(cue), loudest = wave.map(level).max() ?? 0
            #expect(loudest > 0.05 && loudest <= 1, "\(set.name) \(cue)")
            #expect((0.03...2).contains(Double(wave.count) / SoundSet.rate), "\(set.name) \(cue)")
            if cue == .listening { #expect(Double(wave.count) / SoundSet.rate <= 0.81, "\(set.name) would ring over your voice") }
            #expect(level(wave.last ?? [1, 1]) < 0.01)  // Ends silently, so it doesn't click.
            #expect((wave.firstIndex { level($0) > loudest * 0.1 } ?? .max) < Int(0.06 * SoundSet.rate), "\(set.name) \(cue) starts late")
        }
    }
}

@Test func theSameSoundIsNeverPlayedExactlyTheSame() {
    let set = SoundSet.all[0]
    #expect(set.samples(.listening, take: 0) == set.samples(.listening, take: 0))
    #expect(set.samples(.listening, take: 0) != set.samples(.listening, take: 1))
}

@Test func soundsFillBothSides() {
    #expect(SoundSet.all[0].samples(.done).contains { abs($0.x - $0.y) > 0.005 })
}

/// If a Mac ever lacked one of these, that part would just go quiet, so check each is really there.
@Test func everyRecordingIsThere() {
    for (name, takes) in Soundtrack.everySound {
        #expect(!takes.isEmpty, "\(name)")
        for take in takes { #expect((take.samples(speed: 1).map(abs).max() ?? 0) > 0.1, "\(name) \(take.source)") }
    }
    #expect(Take(.file("No such sound")).samples(speed: 1).isEmpty)
}

@Test func makesAPlayableFile() {
    let file = SoundSet.all[0].wav(.done)
    #expect(String(decoding: file.prefix(4), as: UTF8.self) == "RIFF" && String(decoding: file[8..<12], as: UTF8.self) == "WAVE")
    #expect(file[22] == 2)  // Two sides.
    #expect(file.count == 44 + SoundSet.all[0].samples(.done).count * 4)
}

@Test func woodenTapsUnlessChosenOtherwise() throws {
    #expect(Config().sounds == "Wooden taps" && SoundSet.named(Config().sounds) != nil)
    #expect(SoundSet.named("") == nil)
    #expect(try JSONDecoder().decode(Config.self, from: Data("{}".utf8)).sounds == "Wooden taps")
    #expect(try JSONDecoder().decode(Config.self, from: Data(#"{"sounds":""}"#.utf8)).sounds == "")
}
