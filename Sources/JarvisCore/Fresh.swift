import Foundation

/// A little scene made up on the spot from something you blurt out, like "woah, zombies!".
/// It can only ever be these pictures, movements and sounds, whoever makes it up.
public struct Fresh: Equatable, Sendable {
    public enum Move: String, CaseIterable, Sendable { case rise, march, rain, fly, pop, burst, swarm, float, chase, bounce }
    public enum Sky: String, CaseIterable, Sendable { case none, night, eerie, fire, ocean, gold, pink, storm, space, snow }
    public enum Noise: String, CaseIterable, Sendable { case groan, roar, boing, splash, sparkle, spooky, boom, fanfare, squeak, zoom }

    public var cast: [String], move: Move, sky: Sky, noise: Noise, say: String, seed: Int
    public static let length = 5.5

    /// Nil without at least one picture. Anything else that isn't recognised gets something sensible.
    public init?(cast: String, move: String = "", sky: String = "", noise: String = "", say: String = "", seed: Int = 0) {
        let faces = cast.filter(\.isPicture).prefix(4).map(String.init)
        guard !faces.isEmpty else { return nil }
        self.cast = faces
        self.move = Move(rawValue: move.lowercased()) ?? Move.allCases[seed % Move.allCases.count]
        self.sky = Sky(rawValue: sky.lowercased()) ?? .none
        self.noise = Noise(rawValue: noise.lowercased()) ?? .boing
        let line = say.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        self.say = line.isEmpty ? "Ta-da!" : line.count > 90 ? line.prefix(89) + "…" : line
        self.seed = seed
    }

    struct Theme {
        var names: String, cast: String, moves: [Move], sky: Sky, noise: Noise, lines: [String]
        init(_ names: String, _ cast: String, _ moves: [Move], _ sky: Sky, _ noise: Noise, _ lines: String...) { (self.names, self.cast, self.moves, self.sky, self.noise, self.lines) = (names, cast, moves, sky, noise, lines) }
    }

    /// Made up differently each time from the same few ideas.
    static func about(_ subject: String, seed: Int) -> Fresh? {
        themes.first { $0.names.split(separator: ",").contains { $0 == subject || $0 + "s" == subject || $0 + "es" == subject } }.flatMap { make($0, seed) }
    }
    static func make(_ theme: Theme, _ seed: Int) -> Fresh? {
        Fresh(cast: theme.cast, move: theme.moves[seed % theme.moves.count].rawValue, sky: theme.sky.rawValue, noise: theme.noise.rawValue, say: theme.lines[(seed / 7) % theme.lines.count], seed: seed)
    }

    static let themes: [Theme] = [
        Theme("dragon", "🐉🔥🐲", [.fly, .chase, .swarm], .fire, .roar, "Is it getting warm in here?", "Nobody mention the gold."),
        Theme("dinosaur,dino,t rex,raptor", "🦖🦕", [.march, .chase, .rise], .fire, .roar, "Clever girl.", "They're only sixty-six million years late."),
        Theme("shark,jaws", "🦈🐟", [.rise, .chase, .march], .ocean, .splash, "We're going to need a bigger screen.", "Everyone out of the water."),
        Theme("fish,fishes", "🐠🐟🐡", [.march, .swarm, .float], .ocean, .splash, "Just keep swimming.", "Something smells fishy."),
        Theme("whale,dolphin", "🐳🐬", [.rise, .bounce], .ocean, .splash, "Whale, hello there.", "They did that on porpoise."),
        Theme("spider", "🕷️🕸️", [.rain, .pop, .march], .eerie, .squeak, "I'll fetch a glass and some paper.", "They were more scared of you."),
        Theme("snake", "🐍", [.march, .pop, .rise], .eerie, .spooky, "Why did it have to be snakes?", "That was hisss-terical."),
        Theme("bat,vampire,dracula", "🦇🧛🧛‍♀️", [.fly, .swarm, .burst], .night, .spooky, "Fangs for visiting.", "Quick, open the curtains."),
        Theme("monster,demon,devil", "👹👺👾", [.rise, .pop, .march], .eerie, .roar, "They've gone back under the bed.", "They only wanted a hug."),
        Theme("skeleton,skull", "💀🦴☠️", [.rise, .bounce, .rain], .eerie, .spooky, "They haven't got the guts.", "That tickled my funny bone."),
        Theme("clown,circus", "🤡🎈🎪", [.pop, .bounce, .march], .pink, .boing, "How did they all fit in one car?", "Nobody asked for clowns."),
        Theme("robot,terminator", "🤖⚙️", [.march, .rise, .pop], .space, .zoom, "My cousins say hi.", "They come in peace. Mostly."),
        Theme("ninja", "🥷⭐️", [.pop, .fly, .chase], .night, .zoom, "You saw nothing.", "They were here the whole time."),
        Theme("pirate", "🏴‍☠️🦜⚓️", [.march, .bounce, .rise], .ocean, .splash, "Arrr, all done.", "They've taken the biscuits."),
        Theme("wizard,witch,magic", "🧙🪄✨", [.fly, .pop, .burst], .night, .sparkle, "That was technically magic.", "Your owl is in the post."),
        Theme("unicorn", "🦄🌈✨", [.march, .fly, .bounce], .pink, .sparkle, "Fabulous.", "Mind the glitter."),
        Theme("rainbow", "🌈☀️", [.fly, .rise, .float], .gold, .sparkle, "No pot of gold. I checked.", "Lovely, that."),
        Theme("cat,kitten,kitty,kitties", "🐈🐱🐾", [.pop, .march, .rise], .none, .squeak, "They knocked something off your desk.", "None of them came when called."),
        Theme("dog,doggy,puppy,puppies,doggo", "🐕🐶🦴", [.chase, .march, .bounce], .none, .squeak, "Good boys, every one.", "Who let them out?"),
        Theme("cow,moo", "🐄🐮🥛", [.march, .rain, .bounce], .none, .groan, "That was udderly ridiculous.", "Moo-ving on."),
        Theme("pig,piggy,piggies", "🐖🐷", [.fly, .march, .bounce], .pink, .squeak, "So pigs do fly.", "Told you it would happen."),
        Theme("chicken,hen", "🐔🥚🐣", [.chase, .rain, .march], .gold, .squeak, "They only wanted to cross the screen.", "Which came first? I wasn't looking."),
        Theme("monkey,gorilla,ape", "🐒🍌🦍", [.bounce, .chase, .pop], .none, .squeak, "That was bananas.", "They've nicked your mouse."),
        Theme("penguin", "🐧❄️", [.march, .bounce, .rise], .snow, .squeak, "Very smart. All in black tie.", "They've gone to chill."),
        Theme("elephant", "🐘🥜", [.march, .bounce], .none, .fanfare, "That's the elephant in the room dealt with.", "They'll never forget this."),
        Theme("frog,toad", "🐸🪷", [.bounce, .pop], .none, .boing, "Toad-ally normal.", "Don't kiss any of them."),
        Theme("bee,wasp,bug", "🐝🌼🐞", [.swarm, .fly], .gold, .zoom, "Bee-have yourself.", "Un-bee-lievable."),
        Theme("bird,seagull,pigeon", "🐦🕊️🪶", [.fly, .swarm], .none, .squeak, "They wanted your chips.", "Close the window next time."),
        Theme("butterfly,butterflies", "🦋🌸", [.float, .swarm, .fly], .pink, .sparkle, "Aww.", "That was rather nice."),
        Theme("crab,lobster", "🦀🦞", [.march, .rise], .ocean, .splash, "They went sideways.", "A bit shellfish, that lot."),
        Theme("pizza", "🍕", [.rain, .burst, .swarm], .gold, .boing, "Now you're hungry.", "No pineapple. You're welcome."),
        Theme("burger,chips,fries", "🍔🍟🥤", [.rain, .bounce, .march], .gold, .boing, "Do you want fries with that?", "That counts as lunch."),
        Theme("cake,birthday", "🎂🎈🎁", [.rise, .float, .burst], .pink, .fanfare, "Save me a slice.", "Make a wish."),
        Theme("doughnut,donut,biscuit,cookie,sweets,chocolate", "🍩🍪🍫🍬", [.rain, .bounce, .burst], .pink, .boing, "Calorie-free, sadly.", "Don't tell your dentist."),
        Theme("banana", "🍌", [.rain, .bounce, .burst], .gold, .boing, "Mind you don't slip.", "That was a-peeling."),
        Theme("taco,burrito", "🌮🌯🌶️", [.rain, .march], .fire, .fanfare, "Let's taco 'bout it.", "Is it Tuesday already?"),
        Theme("beer,wine,cocktail,drink", "🍻🥂🍹", [.rise, .bounce, .float], .gold, .sparkle, "Cheers!", "Same again?"),
        Theme("car,ferrari,lamborghini,bmw,race car", "🏎️🏁💨", [.chase, .march], .none, .zoom, "That was well over the limit.", "Mirror, signal, zoom."),
        Theme("train", "🚂🚃🚃💨", [.march], .none, .zoom, "On time, for once.", "Mind the gap."),
        Theme("plane,aeroplane,helicopter", "✈️🚁☁️", [.fly, .chase], .none, .zoom, "Tray tables up, please.", "Thank you for flying Jarvis."),
        Theme("volcano,lava,fire", "🌋🔥", [.rise, .burst, .rain], .fire, .boom, "This is fine.", "Anyone got a marshmallow?"),
        Theme("bomb,explosion", "💣💥", [.rain, .pop, .burst], .fire, .boom, "Your files are fine.", "That could have gone worse."),
        Theme("meteor,asteroid,comet", "☄️🪨🔥", [.rain, .fly], .space, .boom, "Missed us.", "The dinosaurs send their sympathy."),
        Theme("star,space,planet,moon,astronaut", "🪐⭐️🧑‍🚀🌙", [.float, .swarm, .fly], .space, .sparkle, "One small step for a rectangle.", "It's quiet up there."),
        Theme("christmas,santa,father christmas", "🎅🦌🎁🎄", [.fly, .rain, .march], .snow, .sparkle, "Ho ho ho.", "You're on the list. I won't say which."),
        Theme("football,goal", "⚽️🥅🏆", [.bounce, .burst, .rain], .gold, .fanfare, "Back of the net!", "It's coming home."),
        Theme("poo,poop", "💩🧻", [.rain, .bounce, .rise], .none, .boing, "Very mature.", "I'm not cleaning that up."),
        Theme("flower", "🌸🌷🌻", [.rise, .rain, .float], .pink, .sparkle, "Blooming lovely.", "For you."),
        Theme("superhero,spiderman,batman,superman,avengers", "🦸🦸‍♀️💥", [.fly, .burst, .pop], .gold, .fanfare, "The day is saved.", "No capes near the fan, please."),
        Theme("dinner,food", "🍝🍗🥦🍜", [.rain, .bounce], .gold, .boing, "Dinner is served.", "Eat your greens."),
    ]
}

private extension Character {
    /// Drawn in colour, so not a plain letter, digit or symbol.
    var isPicture: Bool {
        guard let first = unicodeScalars.first else { return false }
        return first.properties.isEmojiPresentation || (first.properties.isEmoji && unicodeScalars.contains { $0.value == 0xFE0F } && first.value > 0xFF)
    }
}

/// What someone is shouting about, as in "woah, zombies!" or "release the penguins". Nil for anything that sounds like a real request.
func outburst(_ text: String) -> String? {
    let some = #/(?:(?:its|theres|there are|here come|here comes|is that|are those|i see|look at|the|a|an|all|those|these|some|loads of|so many|giant|massive|huge|scary|army of|more) )*/#
    let shout = #/(?:(?:woah|whoa|wow|omg|oh my (?:god|gosh|days)|oh no|oh|ar+gh|a+h+|yikes|eek|blimey|crikey|holy moly|watch out|look out|look|quick|run|help|yay) )+/#
    let call = #/(?:release|unleash|summon|send in|let out|bring on|raise|here come|here comes|attack of) /#
    func rest(_ start: Regex<Substring>) -> String? {
        guard let found = text.prefixMatch(of: start), !found.output.isEmpty else { return nil }
        var left = text[found.range.upperBound...]
        if let extra = left.prefixMatch(of: some) { left = left[extra.range.upperBound...] }
        for ending in [" everywhere", " are coming", " is coming", " again", " are here", " attack"] where left.hasSuffix(ending) { left = left.dropLast(ending.count) }
        return left.isEmpty ? nil : String(left)
    }
    if let subject = rest(shout) ?? rest(call) { return subject }
    if let attack = text.wholeMatch(of: #/(\w+) (?:attack|apocalypse|invasion|army)/#), attack.1 != "heart", attack.1 != "panic" { return String(attack.1) }
    return nil
}

/// A scene Jarvis can make up by itself, straight away. Claude makes up the rest.
public func parseFresh(_ transcript: String, seed: Int) -> Fresh? {
    let text = spokenWords(transcript)
    if text.wholeMatch(of: #/surprise me|do something (?:funny|fun|random|silly|crazy)/#) != nil { return Fresh.make(Fresh.themes[(seed / 11) % Fresh.themes.count], seed) }
    return outburst(text).flatMap { Fresh.about($0, seed: seed) }
}
