import AVFoundation
import JarvisCore

/// Plays the short sounds that go with listening, hearing, finishing and problems.
@MainActor
enum Sounds {
    private static var ready: (name: String, players: [AVAudioPlayer])?

    /// Makes the chosen set ahead of time, so the first sound isn't late.
    static func prepare() {
        let name = Settings.shared.config.sounds
        guard ready?.name != name else { return }
        let players = SoundSet.named(name).map { set in SoundSet.Cue.allCases.compactMap { try? AVAudioPlayer(data: set.wav($0)) } } ?? []
        for player in players { player.prepareToPlay() }
        ready = (name, players)
    }

    static func play(_ cue: SoundSet.Cue) {
        prepare()
        guard let players = ready?.players, players.indices.contains(cue.rawValue) else { return }
        for player in players where player.isPlaying { player.stop() }
        players[cue.rawValue].currentTime = 0
        players[cue.rawValue].play()
    }

    static var isPlaying: Bool { ready?.players.contains(where: \.isPlaying) == true }

    /// All four, in the order you'd hear them.
    static func demo() {
        Task {
            for cue in SoundSet.Cue.allCases { play(cue); try? await Task.sleep(for: .milliseconds(850)) }
        }
    }
}
