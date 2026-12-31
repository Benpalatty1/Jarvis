import Foundation

/// A character Jarvis can draw: a kind of body, a colour and some extras.
public struct Player: Codable, Equatable, Sendable {
    public enum Body: String, Codable, CaseIterable, Sendable { case person, beast, dino, bird, fish, octopus, snake, bug, thing }
    public enum Colour: String, Codable, CaseIterable, Sendable { case red, orange, yellow, green, teal, blue, purple, pink, brown, grey, black, white }
    public enum Extra: String, Codable, CaseIterable, Sendable {
        case horns, wings, spikes, stripes, spots, mane, trunk, cape, crown, helmet, mask, beard, sunglasses, fangs, antenna, sword, wand, wheels
        case unicornHorn = "unicorn horn", wizardHat = "wizard hat", pirateHat = "pirate hat", santaHat = "santa hat", topHat = "top hat", redNose = "red nose"
    }
    public var body: Body, colour: Colour, extras: [Extra]
    /// The picture that gets a face, arms and legs when the body is a thing.
    public var face: String?

    /// Nil only for a thing with no picture. Anything else that isn't recognised gets something sensible.
    public init?(body: String, colour: String = "", extras: [String] = [], face: String = "") {
        self.face = face.first(where: \.isPicture).map(String.init)
        self.body = Body(rawValue: body.lowercased()) ?? (self.face == nil ? .person : .thing)
        guard self.body != .thing || self.face != nil else { return nil }
        self.colour = Colour(rawValue: colour.lowercased().replacing("gray", with: "grey")) ?? [.person: .blue, .beast: .brown, .dino: .green, .bird: .yellow, .fish: .teal, .octopus: .purple, .snake: .green, .bug: .black, .thing: .white][self.body]!
        self.extras = Array(extras.compactMap { Extra(rawValue: $0.lowercased().trimmingCharacters(in: .whitespaces)) }.prefix(5))
    }

    /// Short for a character in the list of themes, such as "dino green horns,wings" or "🍕 yellow sunglasses".
    init?(short: String) {
        let parts = short.split(separator: " ", maxSplits: 2).map(String.init), isThing = Body(rawValue: parts[0]) == nil
        self.init(body: isThing ? "thing" : parts[0], colour: parts.count > 1 ? parts[1] : "", extras: parts.count > 2 ? parts[2].components(separatedBy: ",") : [], face: isThing ? parts[0] : "")
    }

    public func has(_ extra: Extra) -> Bool { extras.contains(extra) }
}

/// One thing that happens in a scene.
public enum Act: String, Codable, CaseIterable, Sendable {
    case walkIn = "walk in", flyIn = "fly in", swimIn = "swim in", popUp = "pop up", dropIn = "drop in", sneakIn = "sneak in"
    case dance, jump, roar, breatheFire = "breathe fire", stomp, eat, steal, spin, wave, fight, chase, magic, flood, fallOver = "fall over", grow, multiply, rain, burst, smash, laugh
    case walkOff = "walk off", flyOff = "fly off", swimOff = "swim off", sink, explode, poof

    public enum Part: Sendable { case entrance, middle, exit }
    public var part: Part {
        switch self {
        case .walkIn, .flyIn, .swimIn, .popUp, .dropIn, .sneakIn: .entrance
        case .walkOff, .flyOff, .swimOff, .sink, .explode, .poof: .exit
        default: .middle
        }
    }
    public var length: Double {
        switch self {
        case .breatheFire: 2.1
        case .fight, .chase, .eat, .steal, .flood: 1.8
        case .sneakIn: 1.9
        case .rain, .burst: 1.7
        default: part == .middle ? 1.4 : 1.3
        }
    }
}

/// A little scene made up on the spot from something you blurt out, like "woah, dragons!".
/// It can only ever be these characters, moves and sounds, whoever makes it up.
public struct Fresh: Codable, Equatable, Sendable {
    public enum Sky: String, Codable, CaseIterable, Sendable { case none, night, eerie, fire, ocean, gold, pink, storm, space, snow }
    public struct Beat: Equatable, Sendable {
        public var act: Act, start: Double, length: Double
        public var end: Double { start + length }
    }

    public var name: String, star: Player, count: Int
    /// Someone to fight or chase.
    public var foe: Player?
    /// What gets thrown about.
    public var props: [String]
    public private(set) var acts: [Act]
    public var sky: Sky, say: String, seed: Int

    public init(name: String = "", star: Player, count: Int = 1, foe: Player? = nil, props: String = "", acts: [Act] = [], sky: String = "", say: String = "", seed: Int = 0) {
        func tidy(_ text: String, _ most: Int) -> String {
            let line = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            return line.count > most ? line.prefix(most - 1) + "…" : line
        }
        self.star = star
        self.count = min(max(count, 1), 7)
        self.foe = foe
        self.props = props.filter(\.isPicture).prefix(4).map(String.init)
        if self.props.isEmpty { self.props = [star.face ?? "✨"] }
        self.sky = Sky(rawValue: sky.lowercased()) ?? .none
        self.name = name.isEmpty ? star.face ?? star.body.rawValue : tidy(name.lowercased(), 40)
        self.say = say.isEmpty ? "Ta-da!" : tidy(say, 90)
        self.seed = seed
        // Someone always arrives first, does one to four things, and leaves last.
        let entrances = Self.entrances(for: star), exits = Self.exits(for: star)
        var middle = acts.filter { $0.part == .middle }.reduce(into: [Act]()) { if $0.last != $1 { $0.append($1) } }
        if middle.isEmpty { middle = Self.favourites(of: star) }
        self.acts = [acts.first { $0.part == .entrance } ?? entrances[seed % entrances.count]] + middle.prefix(4) + [acts.last { $0.part == .exit } ?? exits[seed / 3 % exits.count]]
    }

    /// When each act happens.
    public var beats: [Beat] {
        var time = 0.1
        return acts.map { act in defer { time += act.length }; return Beat(act: act, start: time, length: act.length) }
    }
    public var length: Double { (beats.last?.end ?? 0) + 0.7 }

    // MARK: What each kind of character tends to do

    private static func entrances(for star: Player) -> [Act] {
        if star.has(.wings) { return [.flyIn] }
        return switch star.body {
        case .person: [.walkIn, .popUp, .sneakIn, .dropIn]
        case .beast: [.walkIn, .sneakIn]
        case .dino: [.walkIn]
        case .bird: [.flyIn, .walkIn, .dropIn]
        case .fish: [.swimIn]
        case .octopus: [.popUp]
        case .snake: [.walkIn, .popUp]
        case .bug: [.dropIn, .walkIn]
        case .thing: star.has(.wheels) ? [.walkIn] : [.popUp, .dropIn, .walkIn, .sneakIn]
        }
    }
    private static func exits(for star: Player) -> [Act] {
        if star.has(.wings) { return [.flyOff] }
        return switch star.body {
        case .fish: [.swimOff]
        case .octopus: [.sink]
        case .bird: [.flyOff, .walkOff]
        case .thing: star.has(.wheels) ? [.walkOff] : [.poof, .explode, .walkOff]
        default: [.walkOff, .walkOff, .poof]
        }
    }
    private static func favourites(of star: Player) -> [Act] {
        switch star.body {
        case .person: [.wave, .dance]
        case .beast: [.jump, .eat]
        case .dino: star.has(.wings) ? [.roar, .breatheFire] : [.stomp, .roar, .eat]
        case .bird: [.dance, .steal]
        case .fish: [.jump, .eat]
        case .octopus: [.smash, .steal]
        case .snake: [.dance, .eat]
        case .bug: [.multiply, .dance]
        case .thing: [.dance, .multiply]
        }
    }

    // MARK: Themes

    struct Theme {
        var names: String, star: String, most: Int, props: String, foe: String?, tales: [[Act]], sky: Sky, lines: [String]
        init(_ names: String, _ star: String, upTo most: Int = 1, _ props: String, foe: String? = nil, _ tales: [[Act]], _ sky: Sky, _ lines: String...) { (self.names, self.star, self.most, self.props, self.foe, self.tales, self.sky, self.lines) = (names, star, most, props, foe, tales, sky, lines) }
    }

    /// Made up differently each time from the same few ideas.
    static func about(_ subject: String, seed: Int) -> Fresh? {
        themes.first { $0.names.split(separator: ",").contains { $0 == subject || $0 + "s" == subject || $0 + "es" == subject } }.flatMap { make($0, seed) }
    }
    static func make(_ theme: Theme, _ seed: Int) -> Fresh? {
        guard let star = Player(short: theme.star) else { return nil }
        // Usually one big one, sometimes a whole crowd.
        let count = theme.most > 1 && seed % 3 != 0 ? 2 + seed / 5 % (theme.most - 1) : 1
        return Fresh(name: String(theme.names.prefix { $0 != "," }), star: star, count: count, foe: theme.foe.flatMap(Player.init(short:)), props: theme.props, acts: theme.tales[seed % theme.tales.count],
                     sky: theme.sky.rawValue, say: theme.lines[seed / 7 % theme.lines.count], seed: seed)
    }

    static let themes: [Theme] = [
        Theme("dragon", "dino green horns,wings,spikes", "🔥", [[.roar, .breatheFire], [.breatheFire, .eat], [.stomp, .breatheFire, .laugh]], .fire, "Is it getting warm in here?", "Nobody mention the gold."),
        Theme("dinosaur,dino,t rex,raptor", "dino green stripes", upTo: 3, "🦴", foe: "person orange", [[.stomp, .roar, .eat], [.roar, .chase, .stomp], [.stomp, .smash, .roar]], .none, "Clever girl.", "They're only sixty-six million years late."),
        Theme("shark,jaws", "fish grey fangs", "🐟", [[.jump, .eat], [.eat, .laugh], [.spin, .eat]], .ocean, "We're going to need a bigger screen.", "Everyone out of the water."),
        Theme("fish,fishes", "fish orange stripes", upTo: 6, "🫧", [[.dance, .spin], [.multiply, .jump]], .ocean, "Just keep swimming.", "Something smells fishy."),
        Theme("whale,dolphin", "fish blue", upTo: 2, "💦", [[.jump, .flood], [.spin, .jump]], .ocean, "Whale, hello there.", "They did that on porpoise."),
        Theme("spider", "bug black spots", upTo: 4, "🕸️", [[.dance, .steal], [.multiply, .jump], [.eat, .laugh]], .eerie, "I'll fetch a glass and some paper.", "They were more scared of you."),
        Theme("snake", "snake green stripes", upTo: 3, "🥚", [[.dance, .eat], [.roar, .eat]], .eerie, "Why did it have to be snakes?", "That was hisss-terical."),
        Theme("bat,vampire,dracula", "person black cape,fangs", "🦇", [[.flyIn, .laugh, .burst, .poof], [.flyIn, .dance, .rain, .poof], [.flyIn, .eat, .laugh, .poof]], .night, "Fangs for visiting.", "Quick, open the curtains."),
        Theme("monster,demon,devil", "beast purple horns,fangs,spots", upTo: 3, "👾", [[.roar, .smash], [.stomp, .roar, .eat], [.jump, .dance]], .eerie, "They've gone back under the bed.", "They only wanted a hug."),
        Theme("skeleton,skull", "person white", upTo: 4, "🦴", [[.popUp, .dance, .fallOver], [.popUp, .jump, .dance, .rain]], .eerie, "They haven't got the guts.", "That tickled my funny bone."),
        Theme("clown,circus", "person yellow red nose", upTo: 4, "🎈", [[.dance, .multiply, .burst], [.fallOver, .dance], [.spin, .burst]], .pink, "How did they all fit in one car?", "Nobody asked for clowns."),
        Theme("robot,terminator", "person grey antenna,helmet", upTo: 3, "⚙️", [[.stomp, .dance], [.smash, .dance], [.multiply, .dance]], .space, "My cousins say hi.", "They come in peace. Mostly."),
        Theme("ninja", "person black mask,sword", upTo: 3, "⭐️", foe: "person red mask,sword", [[.dropIn, .fight, .jump, .poof], [.dropIn, .jump, .spin, .fight, .poof], [.dropIn, .steal, .laugh, .poof]], .night, "You saw nothing.", "They were here the whole time."),
        Theme("pirate", "person red pirate hat,beard,sword", upTo: 3, "🪙", foe: "person blue pirate hat,sword", [[.fight, .steal], [.wave, .rain, .steal], [.chase, .fight]], .ocean, "Arrr, all done.", "They've taken the biscuits."),
        Theme("wizard,witch,magic", "person purple wizard hat,beard,wand", "✨", [[.magic, .burst, .poof], [.magic, .multiply, .poof], [.magic, .grow, .poof]], .night, "That was technically magic.", "Your owl is in the post."),
        Theme("unicorn", "beast white unicorn horn,mane", upTo: 3, "🌈", [[.jump, .magic], [.dance, .burst], [.spin, .rain]], .pink, "Fabulous.", "Mind the glitter."),
        Theme("rainbow", "🌈 white sunglasses", "✨", [[.popUp, .dance, .magic], [.popUp, .jump, .rain]], .gold, "No pot of gold. I checked.", "Lovely, that."),
        Theme("cat,kitten,kitty,kitties", "beast orange stripes", upTo: 4, "🐾", [[.sneakIn, .eat, .jump], [.sneakIn, .steal, .laugh], [.sneakIn, .multiply, .dance]], .none, "They knocked something off your desk.", "None of them came when called."),
        Theme("dog,doggy,puppy,puppies,doggo", "beast brown spots", upTo: 4, "🦴", foe: "beast orange stripes", [[.chase, .jump], [.jump, .steal], [.chase, .dance]], .none, "Good boys, every one.", "Who let them out?"),
        Theme("cow,moo", "beast white spots,horns", upTo: 4, "🥛", [[.dance, .jump], [.multiply, .dance], [.stomp, .jump]], .none, "That was udderly ridiculous.", "Moo-ving on."),
        Theme("pig,piggy,piggies", "beast pink wings", upTo: 4, "🐽", [[.dance, .spin], [.jump, .dance]], .pink, "So pigs do fly.", "Told you it would happen."),
        Theme("chicken,hen", "bird white", upTo: 5, "🥚", [[.dance, .rain], [.multiply, .jump], [.fallOver, .dance]], .gold, "They only wanted to cross the screen.", "Which came first? I wasn't looking."),
        Theme("monkey,gorilla,ape", "beast brown", upTo: 3, "🍌", [[.rain, .dance], [.steal, .laugh], [.stomp, .burst]], .none, "That was bananas.", "They've nicked your mouse."),
        Theme("penguin", "bird black", upTo: 6, "❄️", [[.dance, .fallOver], [.jump, .dance], [.multiply, .dance]], .snow, "Very smart. All in black tie.", "They've gone to chill."),
        Theme("elephant", "beast grey trunk", upTo: 2, "🥜", [[.stomp, .dance], [.stomp, .flood], [.roar, .stomp]], .none, "That's the elephant in the room dealt with.", "They'll never forget this."),
        Theme("frog,toad", "🐸 green", upTo: 4, "🪷", [[.jump, .eat], [.jump, .dance, .jump], [.multiply, .jump]], .none, "Toad-ally normal.", "Don't kiss any of them."),
        Theme("bee,wasp,bug", "bug yellow wings,stripes", upTo: 6, "🌼", [[.dance, .spin], [.chase, .dance]], .gold, "Bee-have yourself.", "Un-bee-lievable."),
        Theme("bird,seagull,pigeon", "bird grey", upTo: 5, "🍟", [[.steal, .laugh], [.dance, .eat]], .none, "They wanted your chips.", "Close the window next time."),
        Theme("butterfly,butterflies", "🦋 blue", upTo: 6, "🌸", [[.flyIn, .dance, .spin, .flyOff], [.flyIn, .dance, .rain, .flyOff]], .pink, "Aww.", "That was rather nice."),
        Theme("crab,lobster", "bug red", upTo: 4, "🐚", [[.walkIn, .dance, .steal], [.walkIn, .fight, .dance]], .ocean, "They went sideways.", "A bit shellfish, that lot."),
        Theme("pizza", "🍕 yellow sunglasses", upTo: 3, "🍕", [[.dance, .rain], [.multiply, .dance, .burst], [.jump, .spin]], .gold, "Now you're hungry.", "No pineapple. You're welcome."),
        Theme("burger,chips,fries", "🍔 yellow", upTo: 2, "🍟", foe: "🍟 yellow", [[.fight, .rain], [.chase, .dance], [.dance, .burst]], .gold, "Do you want fries with that?", "That counts as lunch."),
        Theme("cake,birthday", "🎂 pink", "🎈🎁", [[.dance, .burst], [.jump, .rain]], .pink, "Save me a slice.", "Make a wish."),
        Theme("doughnut,donut,biscuit,cookie,sweets,chocolate", "🍩 pink sunglasses", upTo: 4, "🍪🍬", [[.spin, .dance], [.dance, .rain], [.multiply, .spin]], .pink, "Calorie-free, sadly.", "Don't tell your dentist."),
        Theme("banana", "🍌 yellow", upTo: 5, "🍌", [[.dance, .fallOver], [.multiply, .dance], [.rain, .fallOver]], .gold, "Mind you don't slip.", "That was a-peeling."),
        Theme("taco,burrito", "🌮 yellow", upTo: 3, "🌶️", foe: "🌯 yellow", [[.fight, .dance], [.breatheFire, .dance], [.dance, .rain]], .fire, "Let's taco 'bout it.", "Is it Tuesday already?"),
        Theme("beer,wine,cocktail,drink", "🍺 yellow", upTo: 2, "🫧", [[.dance, .flood, .fallOver], [.dance, .fallOver]], .gold, "Cheers!", "Same again?"),
        Theme("car,ferrari,lamborghini,bmw,race car", "🏎️ red wheels", "💨", foe: "🚓 blue wheels", [[.chase, .spin], [.chase, .jump]], .none, "That was well over the limit.", "Mirror, signal, zoom."),
        Theme("train", "🚂 red wheels", "💨", [[.jump, .smash], [.spin, .jump]], .none, "On time, for once.", "Mind the gap."),
        Theme("plane,aeroplane,helicopter", "✈️ white wings", "☁️", [[.spin, .jump], [.spin, .rain]], .none, "Tray tables up, please.", "Thank you for flying Jarvis."),
        Theme("volcano,lava,fire", "🌋 red", "🔥", [[.popUp, .stomp, .burst, .breatheFire, .sink], [.popUp, .roar, .burst, .sink]], .fire, "This is fine.", "Anyone got a marshmallow?"),
        Theme("bomb,explosion", "💣 black", upTo: 3, "💥", [[.dance, .laugh, .explode], [.jump, .multiply, .explode]], .none, "Your files are fine.", "That could have gone worse."),
        Theme("meteor,asteroid,comet", "🪨 orange", "☄️", [[.dropIn, .stomp, .rain, .explode], [.dropIn, .smash, .rain, .explode]], .space, "Missed us.", "The dinosaurs send their sympathy."),
        Theme("star,space,planet,moon,astronaut", "person white helmet", upTo: 2, "⭐️🪐", [[.wave, .jump], [.spin, .dance], [.jump, .rain]], .space, "One small step for a rectangle.", "It's quiet up there."),
        Theme("christmas,santa,father christmas", "person red santa hat,beard", "🎁", [[.dropIn, .wave, .rain, .flyOff], [.dropIn, .dance, .burst, .flyOff], [.dropIn, .laugh, .rain, .flyOff]], .snow, "Ho ho ho.", "You're on the list. I won't say which."),
        Theme("football,goal", "⚽️ white", "🏆", [[.dropIn, .jump, .smash], [.dropIn, .spin, .burst]], .gold, "Back of the net!", "It's coming home."),
        Theme("poo,poop", "💩 brown sunglasses", upTo: 4, "🧻", [[.dance, .jump], [.multiply, .dance], [.spin, .laugh]], .none, "Very mature.", "I'm not cleaning that up."),
        Theme("flower", "🌻 yellow", upTo: 5, "🌸", [[.dance, .spin], [.dance, .rain]], .pink, "Blooming lovely.", "For you."),
        Theme("superhero,spiderman,batman,superman,avengers", "person blue cape,mask", "💥", foe: "person purple mask,horns", [[.flyIn, .fight, .laugh, .flyOff], [.flyIn, .jump, .fight, .dance, .flyOff]], .gold, "The day is saved.", "No capes near the fan, please."),
        Theme("dinner,food", "🍗 brown", upTo: 3, "🍝🥦", [[.dance, .rain], [.chase, .dance]], .gold, "Dinner is served.", "Eat your greens."),
    ]
}

private extension Character {
    /// Drawn in colour, so not a plain letter, digit or symbol.
    var isPicture: Bool {
        guard let first = unicodeScalars.first else { return false }
        return first.properties.isEmojiPresentation || (first.properties.isEmoji && unicodeScalars.contains { $0.value == 0xFE0F } && first.value > 0xFF)
    }
}

/// What someone is shouting or daydreaming about, as in "woah, zombies!", "what if zombies appeared" or "release the penguins". Nil for anything that sounds like a real request.
func outburst(_ text: String) -> String? {
    let some = #/(?:(?:its|theres|there are|there were|there was|here come|here comes|is that|are those|i see|i can see|look at|the|a|an|all|those|these|some|loads of|lots of|so many|giant|massive|huge|scary|army of|more|bunch of|load of) )*/#
    let shout = #/(?:(?:woah|whoa|wow|omg|oh my (?:god|gosh|days)|oh no|oh|ar+gh|a+h+|yikes|eek|blimey|crikey|holy moly|watch out|look out|look|quick|run|help|yay) )+/#
    let call = #/(?:release|unleash|summon|send in|let out|bring on|raise|here come|here comes|attack of) /#
    let dream = #/(?:what if|imagine if|imagine|just imagine|picture) /#
    func rest(_ start: Regex<Substring>, endings: [String] = []) -> String? {
        guard let found = text.prefixMatch(of: start), !found.output.isEmpty else { return nil }
        var left = text[found.range.upperBound...]
        let all = left.count
        if let extra = left.prefixMatch(of: some) { left = left[extra.range.upperBound...] }
        for ending in [" everywhere", " right", " are coming", " is coming", " again", " are here", " attack"] + endings where left.hasSuffix(ending) { left = left.dropLast(ending.count) }
        // Imagine Dragons are a band, so a daydream needs a little more to it.
        if !endings.isEmpty, left.count == all { return nil }
        return left.isEmpty ? nil : String(left)
    }
    if let subject = rest(shout) ?? rest(call) { return subject }
    let places = ["", " here", " in here", " on my screen", " on the screen", " in my room", " outside", " right now", " out of nowhere"]
    let happenings = ["", "appeared", "appear", "attacked", "attack", "attacked us", "attacked me", "showed up", "turned up", "popped up", "popped out", "invaded", "took over", "took over the world", "came", "came in", "broke in", "burst in", "were", "was", "escaped", "started attacking", "came to life"]
    // The longest first, so "came in here" isn't left as "in here".
    if let subject = rest(dream, endings: places.flatMap { place in happenings.map { ($0.isEmpty ? "" : " " + $0) + place } }.filter { !$0.isEmpty }.sorted { $0.count > $1.count }) { return subject }
    if let attack = text.wholeMatch(of: #/(\w+) (?:attack|apocalypse|invasion|army)/#), attack.1 != "heart", attack.1 != "panic" { return String(attack.1) }
    return nil
}

/// A scene Jarvis can make up by itself, straight away. Claude makes up the rest.
public func parseFresh(_ transcript: String, seed: Int) -> Fresh? {
    let text = spokenWords(transcript)
    if text.wholeMatch(of: #/surprise me|do something (?:funny|fun|random|silly|crazy)/#) != nil { return Fresh.make(Fresh.themes[(seed / 11) % Fresh.themes.count], seed) }
    return outburst(text).flatMap { Fresh.about($0, seed: seed) }
}

/// Scenes made up earlier, kept so they can be played again. The newest is last.
public struct SceneBook: Equatable, Sendable {
    public private(set) var scenes: [Fresh] = []
    static let most = 60

    public init(_ scenes: [Fresh] = []) { self.scenes = scenes }

    /// A new one with an old name takes its place.
    public mutating func keep(_ scene: Fresh) { remove(scene.name); scenes = Array((scenes + [scene]).suffix(Self.most)) }
    public mutating func remove(_ name: String) { scenes.removeAll { $0.name == name } }
    public func named(_ name: String) -> Fresh? { scenes.last { $0.name == name.lowercased() } }

    /// The one meant by "do that again", straight after another, or by "do the pickle party again".
    public func asked(_ transcript: String, last: Fresh?) -> Fresh? {
        let text = spokenWords(transcript)
        if let last, text.wholeMatch(of: #/(?:(?:do|play|show me) )?(?:that|it|that one)? ?(?:again|once more|one more time)/#) != nil { return last }
        guard let ask = text.wholeMatch(of: #/(?:do|play|show me|bring back) (?:the )?(.+?)(?: (?:one|scene|animation|thing))?( again)?/#) else { return nil }
        // "Play thriller" is about music, unless they say "again" or "the … one".
        guard ask.2 != nil || text.hasPrefix("bring back") || text.hasSuffix(" one") || text.hasSuffix(" scene") || text.hasSuffix(" animation") else { return nil }
        return scenes.last { let name = spokenWords($0.name); return name == ask.1 || name.split(separator: " ").contains { $0 == ask.1 } }
    }

    /// Skips any it can't read, rather than losing them all.
    public static func load(from url: URL) -> SceneBook {
        struct Either: Decodable { var scene: Fresh?; init(from decoder: Decoder) { scene = try? Fresh(from: decoder) } }
        guard let data = try? Data(contentsOf: url), let read = try? JSONDecoder().decode([Either].self, from: data) else { return SceneBook() }
        return SceneBook(read.compactMap(\.scene))
    }
    /// Readable only by you.
    public func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(scenes).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
