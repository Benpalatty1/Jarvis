import AVFoundation
import JarvisCore

/// Plays the short sounds that go with listening, hearing, finishing and problems.
@MainActor
enum Sounds {
    /// Three versions of each sound, used in turn, because nothing real sounds exactly the same twice.
    private static var ready: (name: String, players: [[AVAudioPlayer]])?
    private static var turn = 0

    /// Makes the chosen set ahead of time, so the first sound isn't late.
    static func prepare() {
        let name = Settings.shared.config.sounds
        guard ready?.name != name else { return }
        let players = SoundSet.named(name).map { set in SoundSet.Cue.allCases.map { cue in (0..<3).compactMap { try? AVAudioPlayer(data: set.wav(cue, take: $0)) } } } ?? []
        for player in players.joined() { player.prepareToPlay() }
        ready = (name, players)
    }

    static func play(_ cue: SoundSet.Cue) {
        prepare()
        guard let players = ready?.players, players.indices.contains(cue.rawValue), !players[cue.rawValue].isEmpty else { return }
        for player in players.joined() where player.isPlaying { player.stop() }
        turn += 1
        let player = players[cue.rawValue][turn % players[cue.rawValue].count]
        player.currentTime = 0
        player.play()
    }

    static var isPlaying: Bool { ready?.players.joined().contains(where: \.isPlaying) == true }

    /// All four, in the order you'd hear them.
    static func demo() {
        Task {
            for cue in SoundSet.Cue.allCases { play(cue); try? await Task.sleep(for: .milliseconds(850)) }
        }
    }
}
