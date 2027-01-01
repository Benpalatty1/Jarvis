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

/// Sound effects, built from real recordings and timed to match the pictures.
public enum Soundtrack {
    enum Instrument { case harp, musicBox, celesta, glockenspiel, vibraphone, bass, steelDrums, pizzicato, horns }
    enum Sound {
        case beep(Double), whoosh(Double), jet(Double), fire(Double), wind(Double), rain(Double), boom, thunder, pop, quack, bark, ding, swish, tick, thud, step, stomp, punch, tap
        case hum(Double), saucer(Double), note(Instrument, Int, Double), kick, hat, cymbal, crackle(Double), snap, crunch, burp, smash, creak(Double), door, groan(Double), roar, trumpeting
        case boing, splash, water(Double), spooky(Double), sparkle, applause(Double), laugh(Int)
    }
    typealias Cue = (sound: Sound, at: Double, loudness: Double)

    static func cues(for trick: Trick) -> [Cue] {
        var cues: [Cue] = []
        func add(_ sound: Sound, _ at: Double, _ loudness: Double) { cues.append((sound, at, loudness)) }
        func tune(_ instrument: Instrument, _ keys: [Int], start: Double, gap: Double, length: Double, _ loudness: Double) {
            for (i, key) in keys.enumerated() { add(.note(instrument, key, length), start + Double(i) * gap, loudness) }
        }
        switch trick {
        case .missiles:
            for i in 0..<3 { add(.beep(660), Double(i) * 0.7, 0.5) }
            add(.beep(990), 2.05, 0.5); add(.jet(2.2), 2.1, 0.9); add(.boom, 4.3, 1)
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
        case .ufo: add(.saucer(3), 0.6, 0.5); add(.whoosh(0.8), 3.6, 0.6); add(.pop, 5, 0.6)
        case .barrelRoll: add(.whoosh(0.8), 0.05, 0.7); add(.whoosh(0.8), 0.75, 0.7)
        case .party:
            for i in 0..<15 { add(.kick, Double(i) * 0.5, 0.8); add(.hat, 0.25 + Double(i) * 0.5, 0.35) }
            let bass = [45, 45, 52, 45, 48, 48, 55, 48], tuneUp = [69, 72, 76, 72, 72, 76, 79, 76]
            tune(.bass, (0..<30).map { bass[$0 % 8] }, start: 0, gap: 0.25, length: 0.2, 0.6)
            tune(.steelDrums, (0..<14).map { tuneUp[$0 % 8] }, start: 0.5, gap: 0.5, length: 0.3, 0.4)
        case .newYear:
            for i in 0..<13 {
                let burst = 0.7 + Double(i) * 0.65
                add(.whoosh(0.6), burst - 0.6, 0.2); add(.boom, burst, 0.5); add(.crackle(0.8), burst + 0.15, 0.35)
            }
        case .coin: add(.ding, 0.1, 0.6); add(.tap, 1.75, 0.4); add(.tap, 1.9, 0.25); add(.ding, 1.75, 0.35); add(.ding, 1.9, 0.2)
        case .dice: add(.tap, 0.55, 0.8); add(.tap, 0.95, 0.6); add(.tap, 1.25, 0.45); add(.tap, 1.42, 0.3)
        case .eightBall:
            add(.thud, 0.45, 0.5)
            for i in 0..<3 { add(.swish, 0.8 + Double(i) * 0.3, 0.5) }
            tune(.vibraphone, [64, 68], start: 2.3, gap: 0.1, length: 0.9, 0.35)
        case .joke: add(.kick, 2, 0.8); add(.kick, 2.18, 0.9); add(.cymbal, 2.42, 0.6)
        case .roast: add(.thud, 0, 0.7)
        case .daddy: add(.ding, 0, 0.5)
        case .morning: tune(.harp, [60, 64, 67, 72], start: 0.2, gap: 0.5, length: 1.6, 0.35)
        case .night: tune(.musicBox, [72, 67, 64, 60], start: 0.2, gap: 0.6, length: 1.8, 0.3)
        case .hearts: tune(.harp, [67, 71, 74, 79], start: 0, gap: 0.2, length: 1, 0.35)
        case .podBay: add(.hum(1.8), 0, 0.35); add(.thud, 2.4, 0.5); add(.creak(1.4), 2.5, 0.7); add(.door, 3.95, 0.7)
        case .zombies:
            add(.spooky(2), 0, 0.3)
            for i in 0..<6 { add(.groan(70 + Double(i * 37 % 40)), 0.8 + Double(i) * 0.85, 0.6); add(.step, 1.1 + Double(i) * 0.8, 0.35) }
        case .ghosts: add(.pop, 0.15, 0.7); for i in 0..<3 { add(.spooky(1.7), 0.4 + Double(i) * 1.3, 0.4) }
        case .matrix: for i in 0..<44 { add(.tick, 0.3 + Double(i) * 0.11 + Double(i * 7 % 5) * 0.02, 0.4) }; add(.hum(5), 0.2, 0.15)
        case .snow: tune(.celesta, [79, 83, 81, 86, 83, 79, 81, 76], start: 0.3, gap: 0.55, length: 1.3, 0.2); add(.step, 3.1, 0.3); add(.step, 3.6, 0.3); add(.step, 4.1, 0.3); add(.wind(5), 0, 0.12)
        case .storm: add(.rain(5.5), 0, 0.35); add(.wind(5), 0, 0.25); for at in [1.2, 2.6, 4] { add(.snap, at, 0.7); add(.thunder, at + 0.05, 1) }
        case .blackHole: add(.hum(4), 0.2, 0.35); add(.wind(2.6), 1.4, 0.9); add(.boom, 4.2, 0.9); add(.pop, 4.8, 0.6)
        case .confetti: for i in 0..<3 { add(.pop, Double(i) * 0.6, 1); add(.crackle(0.8), Double(i) * 0.6 + 0.05, 0.3) }; tune(.glockenspiel, [72, 76, 79, 84], start: 0.1, gap: 0.14, length: 0.9, 0.35); add(.applause(3), 0.4, 0.3)
        case .mic: add(.thud, 1.05, 1); add(.boom, 1.05, 0.4); add(.thud, 1.6, 0.5); add(.thud, 1.9, 0.3)
        case .slime: for i in 0..<9 { add(.splash, 0.1 + Double(i) * 0.33, 0.35) }; add(.swish, 4.2, 0.6)
        case .crack: add(.whoosh(0.4), 0.1, 0.5); add(.smash, 0.5, 1); add(.thud, 0.5, 0.7); add(.crackle(0.8), 0.6, 0.4); add(.sparkle, 3.4, 0.4)
        }
        return cues
    }

    static func cues(for scene: Fresh) -> [Cue] {
        var cues: [Cue] = [(.pop, 0, 0.4)]
        func add(_ sound: Sound, _ at: Double, _ loudness: Double) { cues.append((sound, at, loudness)) }
        /// Each kind of character's own voice.
        let voice: Sound = switch scene.star.body {
        case .dino: .roar
        case .beast: scene.star.has(.trunk) ? .trumpeting : scene.star.has(.fangs) ? .roar : .bark
        case .bird: .quack
        case .fish, .octopus: .splash
        case .snake, .bug: .swish
        case .person, .thing: .boing
        }
        let bass = [48, 48, 55, 48, 52, 52, 55, 57]
        for beat in scene.beats {
            let at = beat.start, many = Int(beat.length / 0.3)
            func steps(_ loudness: Double) { for i in 0..<many { add(.step, at + Double(i) * 0.3, loudness) } }
            switch beat.act {
            case .walkIn, .walkOff: if scene.star.has(.wheels) { add(.jet(1.2), at, 0.8) } else { steps(0.35) }
            case .flyIn, .flyOff: add(.whoosh(1.2), at, 0.7); add(voice, at + 0.7, 0.4)
            case .swimIn, .swimOff: add(.splash, at, 0.6); add(.splash, at + 0.5, 0.4); add(.splash, at + 0.9, 0.3)
            case .popUp: add(.boing, at, 0.7)
            case .dropIn: add(.whoosh(0.5), at, 0.5); add(.thud, at + 0.5, 1)
            case .sneakIn: for i in 0..<4 { add(.note(.pizzicato, [60, 63, 60, 66][i], 0.2), at + Double(i) * 0.3, 0.6) }; add(.pop, at + 1.4, 0.5)
            case .dance: for i in 0..<5 { add(.kick, at + Double(i) * 0.28, 0.7); add(.hat, at + 0.14 + Double(i) * 0.28, 0.3); add(.note(.bass, bass[i % 8], 0.2), at + Double(i) * 0.28, 0.6) }
            case .jump: add(.boing, at, 0.6); add(.thud, at + 0.65, 0.6); add(.boing, at + 0.7, 0.6); add(.thud, at + 1.3, 0.6)
            case .roar: add(.roar, at + 0.15, 1); add(.boom, at + 0.2, 0.3)
            case .breatheFire: add(.roar, at + 0.2, 0.6); add(.fire(1.7), at + 0.3, 1); add(.crackle(1.8), at + 0.5, 0.8)
            case .stomp: for i in 0..<3 { add(.stomp, at + 0.25 + Double(i) * 0.42, 0.9) }
            case .eat: add(.whoosh(0.5), at, 0.4); for i in 0..<3 { add(.crunch, at + 0.65 + Double(i) * 0.24, 0.9) }; add(.burp, at + 1.35, 0.5)
            case .steal: add(.swish, at + 0.4, 0.7); add(.pop, at + 0.75, 0.8); add(.note(.pizzicato, 79, 0.15), at + 1, 0.5); add(.note(.pizzicato, 83, 0.3), at + 1.15, 0.5)
            case .spin: add(.whoosh(0.6), at, 0.6); add(.whoosh(0.6), at + 0.5, 0.6)
            case .wave: add(.ding, at + 0.1, 0.4); add(voice, at + 0.4, 0.4)
            case .fight: for i in 0..<7 { add(i % 3 == 2 ? .thud : .punch, at + 0.25 + Double(i) * 0.18, 0.7) }; add(.ding, at + 1.55, 0.7)
            case .chase: for i in 0..<9 { add(.step, at + Double(i) * 0.19, 0.4) }; add(voice, at + 0.3, 0.5)
            case .magic: add(.sparkle, at + 0.1, 0.6); add(.sparkle, at + 0.6, 0.6); add(.pop, at + 0.9, 0.5)
            case .flood: add(.water(1.7), at, 0.9); for i in 0..<4 { add(.splash, at + Double(i) * 0.4, 0.6) }
            case .fallOver: add(.swish, at + 0.1, 0.5); add(.thud, at + 0.45, 1); add(.boing, at + 0.9, 0.5)
            case .grow: add(.whoosh(1), at, 0.6); for (i, key) in [55, 60, 64, 67].enumerated() { add(.note(.horns, key, 0.9 - Double(i) * 0.1), at + Double(i) * 0.15, 0.3) }
            case .multiply: for i in 0..<6 { add(.pop, at + 0.1 + Double(i) * 0.15, 0.7) }
            case .rain: for i in 0..<9 { add(.pop, at + Double(i) * 0.17 + Double(i % 3) * 0.03, 0.4) }
            case .burst: for i in 0..<2 { add(.boom, at + 0.1 + Double(i) * 0.6, 0.5); add(.sparkle, at + 0.15 + Double(i) * 0.6, 0.4) }
            case .smash: add(.whoosh(0.4), at, 0.6); add(.smash, at + 0.5, 1); add(.boom, at + 0.5, 0.5); add(.crackle(0.8), at + 0.6, 0.4)
            case .laugh: add(.laugh([.dino, .beast].contains(scene.star.body) ? 50 : [.bird, .bug, .fish].contains(scene.star.body) ? 64 : 57), at + 0.1, 0.9)
            case .sink: add(.splash, at + 0.2, 0.5); add(.spooky(1), at, 0.2)
            case .explode: for i in 0..<4 { add(.tick, at + Double(i) * 0.13, 0.7) }; add(.boom, at + 0.55, 1); add(.crackle(0.7), at + 0.6, 0.6)
            case .poof: add(.pop, at + 0.3, 0.9); add(.swish, at + 0.3, 0.6)
            }
        }
        return cues
    }

    /// The sound for a trick or a scene, ready to play.
    public static func wav(for trick: Trick) -> Data { wavFile(samples(for: trick)) }
    public static func wav(for scene: Fresh) -> Data { wavFile(samples(for: scene)) }

    static func samples(for trick: Trick) -> [Frame] { mix(cues(for: trick), limit: max(trick.length, 2) + 0.9) }
    static func samples(for scene: Fresh) -> [Frame] { mix(cues(for: scene), limit: scene.length + 0.9) }

    /// No two footsteps or explosions are alike, so each is a little higher or lower, louder or quieter, and to one side.
    private static func mix(_ cues: [Cue], limit: Double) -> [Frame] {
        var mix = Mix(), chance = Chance(7)
        for cue in cues where cue.at < limit {
            let inTune = if case .note = cue.sound { true } else { false }
            let speed = pow(2, chance.next() * (inTune ? 0.03 : 1.2) / 12), loudness = cue.loudness * (1 + chance.next() * 0.15), side = chance.next() * 0.45
            if case .crackle(let length) = cue.sound {
                // Lots of tiny snaps, thinning out.
                for i in 0..<Int(length * 32) {
                    let through = (chance.next() + 1) / 2, snap = takes(cue.sound)[i % 3]
                    mix.add(snap.samples(speed: pow(2, chance.next() * 0.9)), at: cue.at + through * through * length, loudness: loudness * (1.1 - through) * (0.4 + 0.3 * chance.next()), side: chance.next() * 0.8)
                }
            } else {
                for take in takes(cue.sound) { mix.add(take.samples(speed: speed), at: cue.at, loudness: loudness, side: side) }
            }
        }
        return mix.finished(loudest: 0.85, turnUp: false, wet: 16, limit: limit)
    }

    /// One of each, to check that every recording exists.
    static let everySound: [(String, [Take])] = ([.beep(660), .whoosh(1), .jet(2), .fire(1.7), .wind(3), .rain(3), .boom, .thunder, .pop, .quack, .bark, .ding, .swish, .tick, .thud, .step, .stomp, .punch, .tap, .hum(3), .saucer(3), .kick, .hat, .cymbal, .crackle(1), .snap, .crunch, .burp, .smash, .creak(1.4), .door, .groan(90), .roar, .trumpeting, .boing, .splash, .water(1.7), .spooky(2), .sparkle, .applause(3), .laugh(57)]
        + [.harp, .musicBox, .celesta, .glockenspiel, .vibraphone, .bass, .steelDrums, .pizzicato, .horns].map { .note($0, 60, 0.5) }).map { ("\($0)", takes($0)) }

    /// The recordings that make up each sound, all played together.
    private static func takes(_ sound: Sound) -> [Take] {
        func key(_ pitch: Double) -> Int { Int((69 + 12 * log2(pitch / 440)).rounded()) }
        switch sound {
        case .beep(let pitch): return [Take(.instrument(80, 8), key(pitch), held: 0.1, length: 0.3, loudness: 0.5)]
        case .whoosh(let length): return [Take(.instrument(122, 3), 72, from: 0.1, length: length, loudness: 0.8, slide: 5, shape: .swell), Take(.instrument(119), 48, from: 0.2, length: length, loudness: 0.25, shape: .swell)]
        case .jet(let length): return [Take(.instrument(125, 7), 60, held: 4, from: 0.8, length: length, shape: .swell), Take(.instrument(122, 3), 64, held: 4, from: 0.3, length: length, loudness: 0.6, shape: .swell)]
        case .fire(let length): return [Take(.instrument(122, 3), 50, held: 4, from: 0.4, length: length, shape: .swell), Take(.instrument(122, 2), 62, length: length, loudness: 0.5, shape: .swell)]
        case .wind(let length): return [Take(.instrument(122, 3), 58, held: 6, length: length, shape: .swell)]
        case .rain(let length): return [Take(.instrument(122, 1), 60, held: 6, from: 0.2, length: length, shape: .swell)]
        case .boom: return [Take(.instrument(127, 3), 57, length: 2.2), Take(.instrument(116), 40, length: 1.2, loudness: 0.7)]
        case .thunder: return [Take(.instrument(122, 2), 57, from: 0, length: 3)]
        case .pop: return [Take(.file("Pop"), length: 0.3)]
        case .quack: return [Take(.instrument(109), 57, held: 0.11, length: 0.2, loudness: 0.7, slide: -3), Take(.instrument(68), 57, held: 0.11, length: 0.2, loudness: 0.5, slide: -3)]
        case .bark: return [Take(.instrument(123, 1), 56, length: 0.5)]
        case .ding: return [Take(.instrument(112), 84, length: 0.9, loudness: 0.7), Take(.kit(), 81, length: 0.8, loudness: 0.35)]
        case .swish: return [Take(.instrument(119), 72, from: 0.15, length: 0.3, loudness: 0.5, shape: .swell), Take(.instrument(122, 3), 84, from: 0.05, length: 0.3, loudness: 0.5, slide: 7, shape: .swell)]
        case .tick: return [Take(.instrument(121, 1), 60, length: 0.1)]
        case .thud: return [Take(.instrument(116), 48, held: 0.1, length: 0.35), Take(.kit(), 36, length: 0.2, loudness: 0.5)]
        case .step: return [Take(.kit(56), 56, length: 0.25)]
        case .stomp: return [Take(.instrument(116), 38, length: 1.2), Take(.instrument(127, 3), 50, length: 0.7, loudness: 0.35, shape: .fade)]
        case .punch: return [Take(.instrument(126, 3), 58, length: 0.4)]
        case .tap: return [Take(.kit(), 77, length: 0.2), Take(.kit(), 37, length: 0.1, loudness: 0.5)]
        case .hum(let length): return [Take(.instrument(91), 45, held: 5, length: length, shape: .swell)]
        case .saucer(let length): return [Take(.instrument(125, 8), 60, held: 5, from: 0.3, length: length, shape: .swell)]
        case .note(let instrument, let key, let length):
            let program = switch instrument { case .harp: 46; case .musicBox: 10; case .celesta: 8; case .glockenspiel: 9; case .vibraphone: 11; case .bass: 33; case .steelDrums: 114; case .pizzicato: 45; case .horns: 60 }
            return [Take(.instrument(program), key, held: length, length: length + 0.4)]
        case .kick: return [Take(.kit(), 36, length: 0.3)]
        case .hat: return [Take(.kit(), 42, length: 0.2)]
        case .cymbal: return [Take(.kit(), 49, length: 1.2)]
        case .crackle: return [72, 79, 84].map { Take(.instrument(127, 3), $0, length: 0.06, shape: .fade) }
        case .snap: return [Take(.kit(), 39, length: 0.15), Take(.instrument(115, 8), 55, length: 0.1, loudness: 0.8)]
        case .crunch: return [Take(.instrument(125, 4), 66, from: 0.02, length: 0.16, loudness: 0.8, shape: .fade), Take(.kit(), 31, length: 0.1, loudness: 0.5)]
        case .burp: return [Take(.instrument(58), 34, held: 0.4, length: 0.5, slide: -4)]
        case .smash: return [Take(.instrument(125, 4), 60, length: 1.3)]
        case .creak(let length): return [Take(.instrument(124, 2), 55, length: length)]
        case .door: return [Take(.instrument(124, 3), 55, length: 0.6)]
        case .groan(let pitch): return [Take(.instrument(126, 1), 30 + Int((pitch - 70) / 6), length: 1.3, slide: -3, shape: .swell)]  // A laugh, slowed right down.
        case .roar: return [Take(.instrument(126, 1), 30, length: 1.4, slide: -3, shape: .swell), Take(.instrument(123, 1), 27, length: 1.2, loudness: 0.8), Take(.instrument(122, 2), 50, length: 1.3, loudness: 0.3, shape: .swell)]
        case .trumpeting: return [Take(.instrument(57, 1), 62, held: 0.8, length: 0.8, loudness: 0.7, slide: 2), Take(.instrument(61), 67, held: 0.8, length: 0.8, loudness: 0.35, slide: 2)]
        case .boing: return [Take(.instrument(47), 45, length: 0.6, loudness: 0.9, slide: 14), Take(.kit(), 79, length: 0.3, loudness: 0.3)]
        case .splash: return [Take(.instrument(122, 4), 60, length: 0.9, shape: .fade), Take(.instrument(122, 0), 74, from: 0.4, length: 0.5, loudness: 0.5, shape: .fade)]
        case .water(let length): return [Take(.instrument(122, 4), 60, held: 5, length: length, shape: .swell), Take(.instrument(122, 0), 60, held: 5, from: 0.3, length: length, loudness: 0.7, shape: .swell)]
        case .spooky(let length): return [Take(.instrument(52), 64, held: 4, length: length, slide: 1.5, shape: .swell), Take(.instrument(122, 3), 62, held: 4, length: length, loudness: 0.8, shape: .swell)]
        case .sparkle: return [Take(.kit(), 84, length: 1, loudness: 0.8)]
        case .applause(let length): return [Take(.kit(56), 58, held: 5, length: length, shape: .swell)]
        case .laugh(let key): return [Take(.instrument(126, 1), key, length: 1.3)]
        }
    }
}
