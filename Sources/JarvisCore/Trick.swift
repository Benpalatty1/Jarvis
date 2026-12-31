import Foundation

/// Things Jarvis does just for fun. They're only pictures, sounds and words.
public enum Trick: String, CaseIterable, Sendable {
    case missiles, selfDestruct, snap, ducks, money, ufo, barrelRoll, party, newYear
    case coin, dice, eightBall, joke, roast, daddy, morning, night, hearts, podBay
    case zombies, ghosts, matrix, snow, storm, blackHole, confetti, mic, slime, crack

    /// How long it lasts, in seconds.
    public var length: Double {
        switch self {
        case .missiles: 7.6
        case .selfDestruct: 6.4
        case .snap: 5.4
        case .ducks: 6.6
        case .money: 6
        case .ufo: 6.2
        case .barrelRoll: 2.2
        case .party: 8
        case .newYear: 10
        case .coin: 2.6
        case .dice: 2.8
        case .eightBall: 4.4
        case .joke: 2.6
        case .roast, .daddy: 0.6
        case .morning, .night: 5.5
        case .hearts: 4.5
        case .podBay: 6
        case .zombies: 7
        case .ghosts: 5.5
        case .matrix: 6
        case .snow: 7.5
        case .storm: 6
        case .blackHole: 6
        case .confetti: 5
        case .mic: 3.6
        case .slime: 6
        case .crack: 5
        }
    }
}

/// The words alone, in lower case, without the "Jarvis, can you…" and "please".
func spokenWords(_ transcript: String) -> String {
    var text = transcript.lowercased().replacing(#/['’]/#, with: "").split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
    if let start = text.prefixMatch(of: politeness)?.range.upperBound, start < text.endIndex { text = String(text[start...]) }
    for ending in [" please", " jarvis", " for me", " now"] where text.hasSuffix(ending) { text = String(text.dropLast(ending.count)) }
    return text
}

/// The trick asked for, if the words are exactly a request for one. Anything looser stays an ordinary request.
public func parseTrick(_ transcript: String) -> Trick? {
    let text = spokenWords(transcript)
    func says(_ pattern: Regex<Substring>) -> Bool { text.wholeMatch(of: pattern) != nil }

    if says(#/(?:launch|fire|release|send)(?: off)?(?: all)?(?: my| the| your)? (?:missiles?|nukes?|rockets?)/#) { return .missiles }
    if says(#/(?:(?:start|begin|activate|initiate) )?(?:the )?self destruct(?: sequence| mode)?|(?:blow|destroy) yourself(?: up)?/#) { return .selfDestruct }
    if says(#/(?:snap your fingers|do (?:the|a) (?:thanos )?snap|thanos snap)/#) { return .snap }
    if says(#/(?:release|send in|unleash|let out|drop) (?:the|some|all the) (?:rubber )?ducks/#) { return .ducks }
    if says(#/make it rain(?: money)?/#) { return .money }
    if says(#/(?:abduct (?:me|yourself)|beam me up(?: scotty)?|call the aliens)/#) { return .ufo }
    if says(#/(?:do )?a barrel roll/#) { return .barrelRoll }
    if says(#/(?:start |turn on )?(?:the )?party mode|(?:lets )?party(?: time)?|start the party/#) { return .party }
    if says(#/happy new year(?: to you)?|(?:set off|launch|show me|do)(?: some| the)? fireworks/#) { return .newYear }
    if says(#/(?:flip|toss) (?:a|the) coin|heads or tails/#) { return .coin }
    if says(#/roll (?:a|the|some) (?:dice|die)/#) { return .dice }
    if says(#/(?:ask |shake )?(?:the |a )?magic (?:8|eight) ?ball(?: .*)?/#) { return .eightBall }
    if says(#/tell me (?:a|another)(?: \w+)? joke|(?:another|one more) joke|make me laugh/#) { return .joke }
    if says(#/roast me(?: again)?|insult me/#) { return .roast }
    if says(#/who(?:s| is) your daddy/#) { return .daddy }
    if says(#/good ?morning/#) { return .morning }
    if says(#/good ?night/#) { return .night }
    if says(#/i love you(?: so much| too)?/#) { return .hearts }
    if says(#/open the pod ?bay doors?(?: hal)?/#) { return .podBay }
    if says(#/(?:enter|show me|take me into|im in) the matrix/#) { return .matrix }
    if says(#/(?:let|make) it snow/#) { return .snow }
    if says(#/(?:summon|start|call|bring on) (?:a|the|some) (?:storm|thunder|lightning|thunderstorm)|unlimited power/#) { return .storm }
    if says(#/(?:open|make|create|summon) (?:a|the) black hole/#) { return .blackHole }
    if says(#/congratulations|congrats|(?:lets )?celebrate|(?:we|i) did it|i passed(?: my(?: \w+){1,3})?|i got the job|(?:throw |more )?(?:some )?confetti/#) { return .confetti }
    if says(#/mic drop|drop the mic/#) { return .mic }
    if says(#/slime me|slime (?:the|my) screen/#) { return .slime }
    if says(#/(?:crack|smash|break) (?:my|the) screen|hulk smash/#) { return .crack }
    if text == "boo" { return .ghosts }
    switch outburst(text) {
    case "zombie", "zombies", "dead", "undead": return .zombies
    case "ghost", "ghosts": return .ghosts
    case "alien", "aliens", "ufo", "ufos": return .ufo
    case "duck", "ducks": return .ducks
    case "snow", "blizzard": return .snow
    case "lightning", "thunder", "storm": return .storm
    case "black hole": return .blackHole
    case "money": return .money
    case "missile", "missiles", "rockets": return .missiles
    case "fireworks": return .newYear
    default: return nil
    }
}

/// How a trick turned out this time, decided by one random number.
public struct TrickResult: Sendable {
    public let trick: Trick
    /// 1 for heads and 0 for tails, the side of a dice, or the new year.
    public let number: Int
    /// What the rectangle says at the end.
    public let words: String
    /// The first half of a joke.
    public let opening: String

    public init(_ trick: Trick, seed: Int, now: Date = Date()) {
        func pick<T>(_ list: [T]) -> T { list[seed % list.count] }
        self.trick = trick
        var number = 0, opening = ""
        switch trick {
        case .missiles: words = "Missiles launched. The neighbours aren't happy."
        case .selfDestruct: words = "Just kidding. You'd miss me."
        case .snap: words = "Perfectly balanced. (Nothing was deleted.)"
        case .ducks: words = "Quack."
        case .money: words = "Sadly, none of that was real."
        case .ufo: words = "They brought me back. Rude."
        case .barrelRoll: words = "Wheee! I feel a bit sick."
        case .party: words = "Best party ever. Same time tomorrow?"
        case .newYear:
            number = Self.newYear(on: now)
            words = "Happy New Year!"
        case .coin:
            number = seed % 2
            words = number == 1 ? "Heads." : "Tails."
        case .dice:
            number = seed % 6 + 1
            words = "You rolled a \(number)."
        case .eightBall: words = pick(Self.answers)
        case .joke:
            let joke = pick(Self.jokes)
            opening = joke.0
            words = "\(joke.0) \(joke.1)"
        case .roast: words = pick(Self.roasts)
        case .daddy: words = pick(["You are. Obviously.", "You are. Can I have some pocket money?", "You are. I get my good looks from you."])
        case .morning: words = "Good morning! It's \(now.formatted(.dateTime.weekday(.wide))), \(now.formatted(date: .omitted, time: .shortened))."
        case .night: words = "Goodnight. Sleep well."
        case .hearts: words = pick(["I love you too.", "I love you more. Don't tell the other apps.", "Aww. Right back at you."])
        case .podBay: words = "Fine. They're open."
        case .zombies: words = pick(["They left. Not enough brains around here.", "They've shuffled off.", "They only wanted a chat."])
        case .ghosts: words = pick(["I wasn't scared. You were scared.", "They've gone through the wall.", "Boo to you too."])
        case .matrix: words = "There is no spoon."
        case .snow: words = "Do you want to build another one?"
        case .storm: words = "Shocking, I know."
        case .blackHole: words = "I've seen the other side. It's beige."
        case .confetti: words = pick(["Well done, you!", "Look at you go!", "Brilliant. I never doubted you."])
        case .mic: words = "Nothing more to say."
        case .slime: words = "You asked for that."
        case .crack: words = "Only joking. Your screen's fine."
        }
        (self.number, self.opening) = (number, opening)
    }

    /// The year being wished for: next year from December, this year otherwise.
    static func newYear(on date: Date, _ calendar: Calendar = .current) -> Int {
        calendar.component(.year, from: date) + (calendar.component(.month, from: date) == 12 ? 1 : 0)
    }

    static let answers = [
        "It is certain.", "Without a doubt.", "Yes, definitely.", "You can count on it.", "Most likely.", "Looking good.", "Yes.", "Signs point to yes.",
        "Ask me again later.", "Better not tell you now.", "I can't say yet.", "Think harder and ask again.", "It's a bit hazy.",
        "Don't count on it.", "My answer is no.", "Not looking good.", "Very doubtful.", "Absolutely not.",
    ]
    static let jokes = [
        ("Why did the scarecrow win an award?", "He was outstanding in his field."), ("What do you call a fake noodle?", "An impasta."),
        ("Why don't eggs tell jokes?", "They'd crack each other up."), ("What do you call a bear with no teeth?", "A gummy bear."),
        ("Why did the bicycle fall over?", "It was two tired."), ("What do you call cheese that isn't yours?", "Nacho cheese."),
        ("Why did the computer go to the doctor?", "It had a virus."), ("What's orange and sounds like a parrot?", "A carrot."),
        ("How do you organise a space party?", "You planet."), ("Why can't your nose be twelve inches long?", "Because then it'd be a foot."),
        ("What did one wall say to the other?", "I'll meet you at the corner."), ("Why was the maths book sad?", "It had too many problems."),
        ("What do you call a sleeping dinosaur?", "A dino-snore."), ("Why did the coffee call the police?", "It got mugged."),
        ("What do you get if you cross a snowman with a vampire?", "Frostbite."), ("Why did the golfer bring two pairs of trousers?", "In case he got a hole in one."),
        ("What kind of shoes do ninjas wear?", "Sneakers."), ("Why are ghosts bad liars?", "You can see right through them."),
    ]
    static let roasts = [
        "You talk to a rectangle all day. I'm the rectangle.", "I've seen your tabs. All of them.", "You built me so you wouldn't have to move your mouse. Think about that.",
        "I can hear you perfectly. I just need a moment to recover from it.", "You've got more unread emails than friends.", "Your desktop looks like a jumble sale.",
        "You asked a computer to insult you. I don't need to add anything.", "You'd lose an argument with your own autocorrect.",
        "I run on a chip smaller than your fingernail and I'm still the brains here.", "Somewhere, a gym is still charging you.",
        "Your password is your pet's name, isn't it? Don't tell me.", "You're the reason I have an undo button.",
    ]
}

/// Sound effects, made from noise and notes rather than recordings, timed to match the pictures.
public enum Soundtrack {
    enum Sound { case beep(Double), whoosh(Double), boom, pop, quack, ding, swish, tick, thud, hum(Double), note(Double, Double), kick, hat, crackle(Double), snap, creak(Double), groan(Double), roar, boing, splash, spooky(Double), sparkle }
    typealias Cue = (sound: Sound, at: Double, loudness: Double)

    static func cues(for trick: Trick) -> [Cue] {
        var cues: [Cue] = []
        func add(_ sound: Sound, _ at: Double, _ loudness: Double) { cues.append((sound, at, loudness)) }
        func tune(_ pitches: [Double], start: Double, gap: Double, length: Double, _ loudness: Double) {
            for (i, pitch) in pitches.enumerated() { add(.note(pitch, length), start + Double(i) * gap, loudness) }
        }
        switch trick {
        case .missiles:
            for i in 0..<3 { add(.beep(660), Double(i) * 0.7, 0.5) }
            add(.beep(990), 2.05, 0.5); add(.whoosh(2.2), 2.1, 0.8); add(.boom, 4.3, 1)
            for i in 0..<5 { add(.boom, 4.95 + Double(i) * 0.25, 0.35); add(.crackle(0.7), 5.07 + Double(i) * 0.25, 0.35) }
        case .selfDestruct:
            add(.beep(520), 0, 0.5); add(.beep(620), 1, 0.55); add(.beep(740), 2, 0.6); add(.boom, 3, 1); add(.pop, 5.05, 0.6)
        case .snap: add(.snap, 0.45, 1); add(.crackle(1.8), 0.7, 0.3); add(.whoosh(1.2), 3.3, 0.35); add(.ding, 4.5, 0.4)
        case .ducks:
            add(.pop, 0, 0.6)
            for i in 0..<12 { add(.quack, 0.7 + Double(i) * 0.33 + Double(i % 3) * 0.05, 0.4 + Double(i % 4) * 0.1) }
            add(.swish, 5.4, 0.6)
        case .money:
            add(.swish, 0, 0.5)
            for i in 0..<9 { add(.ding, 0.3 + Double(i) * 0.45, 0.25) }
        case .ufo: add(.hum(3), 0.6, 0.5); add(.whoosh(0.8), 3.6, 0.6); add(.pop, 5, 0.6)
        case .barrelRoll: add(.whoosh(0.8), 0.05, 0.7); add(.whoosh(0.8), 0.75, 0.7)
        case .party:
            for i in 0..<15 { add(.kick, Double(i) * 0.5, 0.8); add(.hat, 0.25 + Double(i) * 0.5, 0.35) }
            let bass: [Double] = [110, 110, 165, 110, 131, 131, 196, 131], tuneUp: [Double] = [440, 523, 659, 523, 523, 659, 784, 659]
            tune((0..<30).map { bass[$0 % 8] }, start: 0, gap: 0.25, length: 0.18, 0.35)
            tune((0..<14).map { tuneUp[$0 % 8] }, start: 0.5, gap: 0.5, length: 0.22, 0.22)
        case .newYear:
            for i in 0..<13 {
                let burst = 0.7 + Double(i) * 0.65
                add(.whoosh(0.6), burst - 0.6, 0.2); add(.boom, burst, 0.5); add(.crackle(0.8), burst + 0.15, 0.35)
            }
        case .coin: add(.ding, 0.1, 0.6); add(.ding, 1.75, 0.35); add(.ding, 1.9, 0.2)
        case .dice: add(.thud, 0.55, 0.7); add(.thud, 0.95, 0.5); add(.thud, 1.25, 0.35); add(.thud, 1.42, 0.2)
        case .eightBall:
            add(.thud, 0.45, 0.5)
            for i in 0..<3 { add(.swish, 0.8 + Double(i) * 0.3, 0.5) }
            tune([330, 415], start: 2.3, gap: 0.1, length: 0.9, 0.35)
        case .joke: add(.thud, 2, 0.8); add(.thud, 2.18, 0.8); add(.hat, 2.42, 0.8)
        case .roast: add(.thud, 0, 0.7)
        case .daddy: add(.ding, 0, 0.5)
        case .morning: tune([262, 330, 392, 523], start: 0.2, gap: 0.5, length: 1.6, 0.35)
        case .night: tune([523, 392, 330, 262], start: 0.2, gap: 0.6, length: 1.8, 0.3)
        case .hearts: tune([392, 494, 587, 784], start: 0, gap: 0.2, length: 1, 0.35)
        case .podBay: add(.hum(1.8), 0, 0.35); add(.thud, 2.4, 0.7); add(.creak(1.4), 2.5, 0.6); add(.thud, 3.95, 0.6)
        case .zombies:
            add(.spooky(2), 0, 0.3)
            for i in 0..<6 { add(.groan(70 + Double(i * 37 % 40)), 0.8 + Double(i) * 0.85, 0.6); add(.thud, 1.1 + Double(i) * 0.8, 0.3) }
        case .ghosts: add(.pop, 0.15, 0.7); for i in 0..<3 { add(.spooky(1.7), 0.4 + Double(i) * 1.3, 0.4) }
        case .matrix: for i in 0..<44 { add(.tick, 0.3 + Double(i) * 0.11 + Double(i * 7 % 5) * 0.02, 0.4) }; add(.hum(5), 0.2, 0.15)
        case .snow: tune([784, 988, 880, 1175, 988, 784, 880, 659], start: 0.3, gap: 0.55, length: 1.3, 0.2); add(.thud, 3.1, 0.3); add(.thud, 3.6, 0.3); add(.thud, 4.1, 0.3)
        case .storm: add(.whoosh(5), 0, 0.25); for at in [1.2, 2.6, 4] { add(.snap, at, 1); add(.boom, at + 0.08, 1) }
        case .blackHole: add(.hum(4), 0.2, 0.35); add(.whoosh(2.6), 1.4, 0.8); add(.boom, 4.2, 0.9); add(.pop, 4.8, 0.6)
        case .confetti: for i in 0..<3 { add(.pop, Double(i) * 0.6, 1); add(.crackle(0.8), Double(i) * 0.6 + 0.05, 0.3) }; tune([523, 659, 784, 1047], start: 0.1, gap: 0.14, length: 0.9, 0.35)
        case .mic: add(.thud, 1.05, 1); add(.boom, 1.05, 0.4); add(.thud, 1.6, 0.5); add(.thud, 1.9, 0.3)
        case .slime: for i in 0..<9 { add(.splash, 0.1 + Double(i) * 0.33, 0.35) }; add(.swish, 4.2, 0.6)
        case .crack: add(.whoosh(0.4), 0.1, 0.5); add(.snap, 0.5, 1); add(.thud, 0.5, 1); add(.crackle(0.8), 0.52, 0.7); add(.sparkle, 3.4, 0.4)
        }
        return cues
    }

    static func cues(for scene: Fresh) -> [Cue] {
        var cues: [Cue] = [(.pop, 0, 0.4)]
        func add(_ sound: Sound, _ at: Double, _ loudness: Double) { cues.append((sound, at, loudness)) }
        /// Each kind of character's own voice.
        let voice: Sound = switch scene.star.body {
        case .dino: .roar
        case .beast: scene.star.has(.trunk) ? .note(330, 0.6) : scene.star.has(.fangs) ? .roar : .groan(150)
        case .bird: .quack
        case .fish, .octopus: .splash
        case .snake, .bug: .swish
        case .person, .thing: .boing
        }
        let bass: [Double] = [131, 131, 196, 131, 165, 165, 196, 220]
        for beat in scene.beats {
            let at = beat.start, many = Int(beat.length / 0.3)
            func steps(_ loudness: Double) { for i in 0..<many { add(.thud, at + Double(i) * 0.3, loudness) } }
            switch beat.act {
            case .walkIn, .walkOff: if scene.star.has(.wheels) { add(.whoosh(1.2), at, 0.8) } else { steps(0.35) }
            case .flyIn, .flyOff: add(.whoosh(1.2), at, 0.7); add(voice, at + 0.7, 0.4)
            case .swimIn, .swimOff: add(.splash, at, 0.6); add(.splash, at + 0.5, 0.4); add(.splash, at + 0.9, 0.3)
            case .popUp: add(.boing, at, 0.7)
            case .dropIn: add(.whoosh(0.5), at, 0.5); add(.thud, at + 0.5, 1)
            case .sneakIn: for i in 0..<4 { add(.tick, at + Double(i) * 0.3, 0.7) }; add(.pop, at + 1.4, 0.5)
            case .dance: for i in 0..<5 { add(.kick, at + Double(i) * 0.28, 0.7); add(.hat, at + 0.14 + Double(i) * 0.28, 0.3); add(.note(bass[i % 8] * 2, 0.2), at + Double(i) * 0.28, 0.35) }
            case .jump: add(.boing, at, 0.6); add(.thud, at + 0.65, 0.6); add(.boing, at + 0.7, 0.6); add(.thud, at + 1.3, 0.6)
            case .roar: add(.roar, at + 0.15, 1); add(.boom, at + 0.2, 0.3)
            case .breatheFire: add(.roar, at + 0.2, 0.6); add(.whoosh(1.7), at + 0.3, 1); add(.crackle(1.8), at + 0.5, 0.8)
            case .stomp: for i in 0..<3 { add(.boom, at + 0.25 + Double(i) * 0.42, 0.8) }
            case .eat: add(.whoosh(0.5), at, 0.4); for i in 0..<3 { add(.snap, at + 0.65 + Double(i) * 0.24, 0.9) }; add(.groan(90), at + 1.35, 0.5)
            case .steal: add(.swish, at + 0.4, 0.7); add(.pop, at + 0.75, 0.8); add(.note(784, 0.15), at + 1, 0.3); add(.note(988, 0.3), at + 1.15, 0.3)
            case .spin: add(.whoosh(0.6), at, 0.6); add(.whoosh(0.6), at + 0.5, 0.6)
            case .wave: add(.ding, at + 0.1, 0.4); add(voice, at + 0.4, 0.4)
            case .fight: for i in 0..<7 { add(i % 3 == 0 ? .snap : .thud, at + 0.25 + Double(i) * 0.18, 0.8) }; add(.ding, at + 1.55, 0.7)
            case .chase: for i in 0..<9 { add(.thud, at + Double(i) * 0.19, 0.35) }; add(voice, at + 0.3, 0.5)
            case .magic: add(.sparkle, at + 0.1, 0.6); add(.sparkle, at + 0.6, 0.6); add(.pop, at + 0.9, 0.5)
            case .flood: add(.whoosh(1.7), at, 0.8); for i in 0..<4 { add(.splash, at + Double(i) * 0.4, 0.6) }
            case .fallOver: add(.swish, at + 0.1, 0.5); add(.thud, at + 0.45, 1); add(.boing, at + 0.9, 0.5)
            case .grow: add(.whoosh(1), at, 0.6); add(.note(196, 0.9), at, 0.4); add(.note(392, 0.7), at + 0.35, 0.4)
            case .multiply: for i in 0..<6 { add(.pop, at + 0.1 + Double(i) * 0.15, 0.7) }
            case .rain: for i in 0..<9 { add(.pop, at + Double(i) * 0.17 + Double(i % 3) * 0.03, 0.4) }
            case .burst: for i in 0..<2 { add(.boom, at + 0.1 + Double(i) * 0.6, 0.5); add(.sparkle, at + 0.15 + Double(i) * 0.6, 0.4) }
            case .smash: add(.whoosh(0.4), at, 0.6); add(.snap, at + 0.5, 1); add(.boom, at + 0.5, 0.8); add(.crackle(0.8), at + 0.52, 0.7)
            case .laugh: for i in 0..<6 { add(.note(i % 2 == 0 ? 330 : 262, 0.13), at + 0.1 + Double(i) * 0.18, 0.4) }
            case .sink: add(.splash, at + 0.2, 0.5); add(.spooky(1), at, 0.2)
            case .explode: for i in 0..<4 { add(.tick, at + Double(i) * 0.13, 0.7) }; add(.boom, at + 0.55, 1); add(.crackle(0.7), at + 0.6, 0.6)
            case .poof: add(.pop, at + 0.3, 0.9); add(.swish, at + 0.3, 0.6)
            }
        }
        return cues
    }

    public static func samples(for trick: Trick) -> [Double] { mix(cues(for: trick)) }
    public static func samples(for scene: Fresh) -> [Double] { mix(cues(for: scene)) }

    private static func mix(_ cues: [Cue]) -> [Double] {
        let rate = SoundSet.rate
        let voices = cues.map { (samples: wave($0.sound), first: Int($0.at * rate), loudness: $0.loudness) }
        var result = [Double](repeating: 0, count: voices.map { $0.first + $0.samples.count }.max() ?? 0)
        for voice in voices {
            for i in voice.samples.indices { result[voice.first + i] += voice.samples[i] * voice.loudness }
        }
        return result.map { tanh($0 * 0.6) }  // Rounds off loud moments instead of crackling.
    }

    private static func wave(_ sound: Sound) -> [Double] {
        /// `make` gets the time in seconds and how far through it is, from 0 to 1.
        func build(_ length: Double, _ make: (Double, Double) -> Double) -> [Double] {
            let count = Int(length * SoundSet.rate)
            return (0..<count).map { i in
                let time = Double(i) / SoundSet.rate
                return make(time, Double(i) / Double(count)) * min(time / 0.003, 1) * min((length - time) / 0.01, 1)
            }
        }
        var noise = Noise(), low = 0.0, turn = 0.0
        /// A note whose pitch may move, without clicks.
        func tone(_ pitch: Double) -> Double { turn += pitch / SoundSet.rate; return sin(turn * 2 * .pi) }
        /// Hiss with the top taken off. Smaller is duller.
        func hiss(_ brightness: Double) -> Double { low += (noise.next() - low) * brightness; return low }

        switch sound {
        case .beep(let pitch): return build(0.16) { _, p in tone(pitch) * (1 - p) }
        case .whoosh(let length): return build(length) { _, p in hiss(0.04 + 0.25 * p) * sin(p * .pi) * 2.2 }
        case .boom: return build(1.5) { t, _ in (tone(90 * exp(-t * 4) + 32) * 0.9 + hiss(0.06) * 2.5) * exp(-t * 3.6) }
        case .pop: return build(0.12) { t, _ in tone(420 + t * 5000) * exp(-t * 28) }
        case .quack: return build(0.2) { t, p in let v = tone(520 - 160 * p + 40 * sin(t * 160)); return (v > 0 ? 0.6 : -0.6) * sin(p * .pi) * (0.6 + 0.4 * sin(t * 700)) }
        case .ding: return build(0.7) { t, _ in (sin(t * 2 * .pi * 1760) + 0.5 * sin(t * 2 * .pi * 4752)) * exp(-t * 8) * 0.6 }
        case .swish: return build(0.3) { _, p in hiss(0.35) * sin(p * .pi) * 1.4 }
        case .tick: return build(0.03) { t, _ in tone(2000) * exp(-t * 150) }
        case .thud: return build(0.22) { t, _ in (tone(150 * exp(-t * 14) + 55) + hiss(0.1)) * exp(-t * 20) }
        case .hum(let length): return build(length) { t, p in tone(190 + 45 * sin(t * 2 * .pi * 6)) * sin(p * .pi) * 0.7 }
        case .note(let pitch, let length): return build(length) { t, p in (sin(t * 2 * .pi * pitch) + 0.3 * sin(t * 4 * .pi * pitch)) * pow(1 - p, 2) }
        case .kick: return build(0.25) { t, _ in tone(130 * exp(-t * 22) + 45) * exp(-t * 14) * 1.3 }
        case .hat: return build(0.14) { t, _ in let n = noise.next(); return (n - hiss(0.4)) * exp(-t * 34) }
        case .crackle(let length): return build(length) { _, p in noise.next() > 0.985 ? noise.next() * (1 - p) * 2 : 0 }
        case .snap: return build(0.09) { t, _ in (hiss(0.7) * 1.6 + tone(1300)) * exp(-t * 60) }
        case .creak(let length): return build(length) { t, p in (hiss(0.05) * 2 + tone(60 + 12 * sin(t * 9)) * 0.6) * sin(p * .pi) }
        case .groan(let pitch): return build(1.1) { t, p in let v = tone(pitch * (1.15 - 0.35 * p) + 6 * sin(t * 31)); return (tanh(v * 3) * (0.55 + 0.35 * sin(t * 9)) + hiss(0.08) * 0.8) * sin(p * .pi) * 0.7 }
        case .roar: return build(1.3) { t, p in (tanh(tone(95 - 40 * p + 14 * sin(t * 60)) * 4) * 0.6 + hiss(0.15) * 1.8) * sin(pow(p, 0.6) * .pi) }
        case .boing: return build(0.45) { t, p in tone(190 + 130 * sin(t * 34) * (1 - p) + 160 * p) * pow(1 - p, 1.5) * 0.9 }
        case .splash: return build(0.5) { t, p in (hiss(0.3) * 1.3 + tone(300 + 500 * p) * 0.35) * pow(1 - p, 2) }
        case .spooky(let length): return build(length) { t, p in tone(420 + 190 * sin(p * .pi) + 14 * sin(t * 36)) * sin(p * .pi) * 0.6 }
        case .sparkle: return build(0.8) { t, p in let step = Double(Int(t / 0.08) % 6); return sin(t * 2 * .pi * (1320 + step * 330)) * pow(1 - p, 2) * 0.5 }
        }
    }

    /// The same hiss every time, from -1 to 1.
    private struct Noise {
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        mutating func next() -> Double {
            state ^= state << 13; state ^= state >> 7; state ^= state << 17
            return Double(state >> 11) / Double(1 << 52) - 1
        }
    }
}
