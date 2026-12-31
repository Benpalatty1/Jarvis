import Foundation
import Testing
@testable import JarvisCore

@Test func everySetHasAllFourSounds() {
    #expect(SoundSet.all.count == 8 && Set(SoundSet.all.map(\.name)).count == 8)
    for set in SoundSet.all {
        for cue in SoundSet.Cue.allCases {
            let wave = set.samples(cue), loudest = wave.map(abs).max() ?? 0
            #expect(loudest > 0.03 && loudest <= 1, "\(set.name) \(cue)")
            #expect((0.03...2).contains(Double(wave.count) / SoundSet.rate), "\(set.name) \(cue)")
            #expect(abs(wave.last ?? 1) < 0.01)  // Ends silently, so it doesn't click.
        }
    }
}

@Test func makesAPlayableFile() {
    let file = SoundSet.all[0].wav(.done)
    #expect(String(decoding: file.prefix(4), as: UTF8.self) == "RIFF" && String(decoding: file[8..<12], as: UTF8.self) == "WAVE")
    #expect(file.count == 44 + SoundSet.all[0].samples(.done).count * 2)
}

@Test func woodenTapsUnlessChosenOtherwise() throws {
    #expect(Config().sounds == "Wooden taps" && SoundSet.named(Config().sounds) != nil)
    #expect(SoundSet.named("") == nil)
    #expect(try JSONDecoder().decode(Config.self, from: Data("{}".utf8)).sounds == "Wooden taps")
    #expect(try JSONDecoder().decode(Config.self, from: Data(#"{"sounds":""}"#.utf8)).sounds == "")
}
