import JarvisCore
import SwiftUI

/// Acts out the scenes made up on the spot.
extension Painter {
    typealias Beat = Fresh.Beat

    /// Somebody in the scene, and where they stand when they aren't doing anything else.
    private struct Role { var who: Player, x: Double, tall: Double, i: Int, isFoe = false, joins = -1.0 }

    func fresh(_ scene: Fresh) {
        var me = self
        let beats = scene.beats
        // Everything shakes when something heavy lands.
        for beat in beats {
            let p = t - beat.start
            let shake: Double = switch beat.act {
            case .stomp: (0..<3).map { let age = p - 0.25 - Double($0) * 0.42; return age > 0 ? exp(-age * 9) * 15 : 0 }.max()!
            case .roar: p > 0.15 && p < 1.3 ? 5 : 0
            case .smash: p > 0.5 ? exp(-(p - 0.5) * 7) * 20 : 0
            case .explode: p > 0.55 ? exp(-(p - 0.55) * 6) * 22 : 0
            case .dropIn: p > 0.5 ? exp(-(p - 0.5) * 9) * 9 : 0
            default: 0
            }
            if p > 0, shake > 0.3 { me.context.translateBy(x: sin(t * 83) * shake, y: cos(t * 71) * shake) }
        }
        me.act(scene, beats)
    }

    private func now(_ beat: Beat) -> Double { clamp((t - beat.start) / beat.length) }
    private func isOn(_ beat: Beat) -> Bool { t >= beat.start && t < beat.end }

    private func act(_ scene: Fresh, _ beats: [Beat]) {
        let k = scene.seed % 997, exit = beats[beats.count - 1], swims = scene.star.body == .fish
        let ground = H - 30, water = H * 0.5
        func beat(_ act: Act) -> Beat? { beats.first { $0.act == act } }

        // Who's here.
        let count = scene.count, big = H * (swims ? 0.36 : scene.star.body == .person || scene.star.body == .thing ? 0.42 : 0.48) / pow(Double(count), 0.4), side = scene.seed % 2 == 0 ? 0.3 : 0.7
        var cast: [Role] = (0..<count).map { i in
            Role(who: scene.star, x: count == 1 ? side : 0.1 + 0.8 * (Double((i * 3 + 1) % count) + 0.5) / Double(count) + (chance(i, k) - 0.5) * 0.04, tall: big * (i == 0 ? 1.12 : 0.82 + 0.3 * chance(i, k + 1)), i: i)
        }
        // Three laps round a crowd of three would all land on the same spot.
        if count % 3 == 0 { for i in cast.indices { cast[i].x = 0.1 + 0.8 * (Double(i) + 0.5) / Double(count) } }
        if let copy = beat(.multiply) {
            for j in 0..<5 { cast.append(Role(who: scene.star, x: 0.07 + 0.86 * (Double(j) + chance(j, k + 5) * 0.5) / 4.5, tall: big * (0.5 + 0.22 * chance(j, k + 6)), i: count + j, joins: copy.start + 0.1 + Double(j) * 0.15)) }
        }
        if let foe = scene.foe { cast.append(Role(who: foe, x: count == 1 ? 1 - side : 0.93, tall: H * 0.38, i: 20, isFoe: true)) }

        var lead = Pose(), foePose: Pose?
        var poses: [(Role, Pose)] = []
        for role in cast {
            let pose = self.pose(role, scene, beats, ground: swims ? H - water * 0.32 : ground)
            if role.i == 0 { lead = pose }
            if role.isFoe { foePose = pose }
            poses.append((role, pose))
        }
        let mouthAt = Puppet.mouth(scene.star.body)
        let mouth = CGPoint(x: lead.x + mouthAt.x * lead.scale * lead.facing, y: lead.y + mouthAt.y * lead.scale)
        let target = self.target, props = scene.props.map { context.resolve(Text($0).font(.system(size: 100))) }
        let faces = Dictionary(Set(cast.compactMap(\.who.face)).map { ($0, context.resolve(Text($0).font(.system(size: 124)))) }) { a, _ in a }

        // Behind everybody.
        sky(scene.sky)
        if let fire = beat(.breatheFire) { burn(target, part(fire.start + 0.7, fire.start + 1.5) * (1 - part(exit.start + 0.2, exit.end))) }
        if let hit = beat(.smash) { cracks(target, since: hit.start + 0.5, 1 - part(exit.start + 0.3, exit.end)) }
        let level = swims ? water * smooth(part(0, 0.9)) * (1 - smooth(part(exit.end - 0.4, exit.end + 0.5))) : beat(.flood).map { H * 0.36 * smooth(part($0.start, $0.start + 1.1)) * (1 - smooth(part(exit.start + 0.3, exit.end + 0.2))) } ?? 0
        if level > 1 { sea(level, isFront: false) }

        // The rectangle.
        var card: (p: CGPoint, angle: Double, scale: Double)? = (home, 0, 1)
        let back = part(exit.start + exit.length * 0.55, exit.end + 0.35), returned = (p: CGPoint(x: home.x, y: mix(-60, home.y, min(spring(back * 1.2), 1.15))), angle: 0.25 * (1 - back), scale: 1.0)
        var isHeld = false
        if let meal = beat(.eat), t > meal.start, t <= meal.start + 0.62 { let x = pow(part(meal.start + 0.1, meal.start + 0.6), 2); card = (CGPoint(x: home.x, y: mix(home.y, meeting.y, x)), sin(t * 40) * 0.08 * x, 1) }
        if let meal = beat(.eat), t > meal.start + 0.62 {
            let bites = clamp((t - meal.start - 0.62) / 0.6)
            card = back > 0 ? returned : bites < 1 ? (CGPoint(x: home.x + sin(t * 50) * 4, y: meeting.y), sin(t * 40) * 0.06, 1 - (bites * 3).rounded(.down) / 3) : nil
        }
        if let theft = beat(.steal), t > theft.start + 0.75 {
            if back > 0 { card = returned } else if card != nil { isHeld = true; card = (CGPoint(x: lead.x, y: lead.y - lead.tall * (scene.star.body == .fish || scene.star.body == .bug ? 0.85 : 1.12)), sin(t * 8) * 0.06, 0.9) }
        }
        if let fight = beat(.fight), scene.foe == nil, card != nil, !isHeld, isOn(fight) { let p = now(fight); card = p > 0.18 && p < 0.86 ? nil : (CGPoint(x: home.x, y: mix(home.y, meeting.y, p < 0.5 ? pow(p / 0.18, 2) : 1 - smooth((p - 0.86) / 0.14))), sin(t * 30) * 0.2 * (1 - p), 1) }
        if let run = beat(.chase), scene.foe == nil, !isHeld, card != nil, isOn(run) {
            let p = now(run), away = p < 0.45 ? mix(home.x, W + 260, pow(p / 0.45, 1.6)) : mix(-260, home.x, 1 - pow(1 - (p - 0.45) / 0.55, 1.6))
            card = (CGPoint(x: away, y: mix(home.y, H * 0.42, sin(p * .pi)) - abs(sin(t * 12)) * 24), 0.14 + sin(t * 12) * 0.1, 1)
        }
        if let spell = beat(.magic), !isHeld, card != nil, isOn(spell) { let p = now(spell); card!.angle += sin(p * 20) * 0.12 * sin(p * .pi); card!.scale *= 1 + 0.25 * sin(p * .pi); glow(home, 260, Color(hue: (t * 0.6).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 1), 0.8 * sin(p * .pi)) }
        if let hop = beats.first(where: { [.burst, .stomp, .roar].contains($0.act) && isOn($0) }), !isHeld, card != nil { card!.p.y += abs(sin(now(hop) * 3 * .pi)) * 12; card!.angle += sin(t * 45) * 0.03 }
        if level > 0, !isHeld, card != nil { card!.angle += sin(t * 2.4) * 0.03 }

        // Everybody, furthest away first.
        func draw(_ role: Role, _ pose: Pose) {
            guard pose.isShown, pose.opacity > 0, pose.tall > 4 else { return }
            if !swims, pose.y > ground - 260 { let near = 1 - clamp((ground - pose.y) / 260); context.fill(Path(ellipseIn: CGRect(x: pose.x - pose.tall * 0.3, y: ground - 7, width: pose.tall * 0.6, height: 17)), with: .color(.black.opacity(0.24 * near * pose.opacity))) }
            if role.who.body == .bug, !role.who.has(.wings), role.who.colour != .red, pose.y < ground - 6 { context.stroke(Path { $0.move(to: CGPoint(x: pose.x, y: -20)); $0.addLine(to: CGPoint(x: pose.x, y: pose.y - pose.tall * 0.4)) }, with: .color(.white.opacity(0.7)), lineWidth: 2) }
            Puppet(context, role.who, pose, t: t, i: role.i, face: role.who.face.flatMap { faces[$0] }).draw()
        }
        if let card, !isHeld { place(card.p, angle: card.angle, scale: card.scale) }
        for (role, pose) in poses.sorted(by: { ($0.0.i == 0 ? 9_999 : $0.1.tall) < ($1.0.i == 0 ? 9_999 : $1.1.tall) }) { draw(role, pose) }
        if let card, isHeld { place(card.p, angle: card.angle, scale: card.scale) }

        // In front of everybody.
        if level > 1 { sea(level, isFront: true, floating: swims ? [] : props) }
        for beat in beats where t > beat.start && t < beat.end + 1.4 { effects(beat, scene, lead: lead, foe: foePose, mouth: mouth, target: target, ground: ground, props: props, everyone: poses.filter { !$0.0.isFoe }.map(\.1), k) }
    }

    /// Where the rectangle gets dragged down to when it's being eaten or fought, so everybody fits on screen.
    private var meeting: CGPoint { CGPoint(x: home.x, y: H * 0.36) }

    /// The part of the screen that gets burnt or smashed: the window in front, or else the middle.
    private var target: CGRect {
        let all = CGRect(x: 0, y: 0, width: W, height: H), middle = CGRect(x: W * 0.28, y: H * 0.2, width: W * 0.44, height: H * 0.5)
        guard let window = scene.window?.intersection(all), window.width > 260, window.height > 180 else { return middle }
        return window
    }

    // MARK: Moving about

    private func pose(_ role: Role, _ scene: Fresh, _ beats: [Beat], ground: Double) -> Pose {
        let who = role.who, i = role.i, spot = role.x * W, near = role.x < 0.5 ? -1.0 : 1, edge = near < 0 ? -role.tall : W + role.tall, swims = who.body == .fish
        var pose = Pose(x: spot, y: ground, tall: role.tall, facing: abs(role.x - 0.5) < 0.04 ? (i % 2 == 0 ? 1 : -1) : -near)
        let beatOf = Double(i) * 0.9
        pose.squash = sin(t * 3 + beatOf) * 0.014
        pose.step = t * 13 + beatOf
        if who.has(.wings) { pose.flap = t * 5 + beatOf }
        if swims { pose.y += sin(t * 2 + beatOf) * 14; pose.turn = sin(t * 2 + beatOf + 1) * 0.05 }
        if who.body == .bug, who.has(.wings) || who.face == "🦋" { pose.y -= H * (0.14 + 0.24 * chance(i, 71)) + sin(t * 3 + beatOf) * 22 }
        if who.face == "🦋" { pose.y -= H * (0.1 + 0.4 * chance(i, 72)) + sin(t * 3 + beatOf) * 22 }
        guard t < role.joins || role.joins < 0 else { pose.tall *= min(spring((t - role.joins) * 1.4), 1.2); return perform(pose, role, scene, beats, ground, spot, near, edge) }
        if role.joins > 0 { pose.isShown = false; return pose }
        return perform(pose, role, scene, beats, ground, spot, near, edge)
    }

    private func perform(_ start: Pose, _ role: Role, _ scene: Fresh, _ beats: [Beat], _ ground: Double, _ spot: Double, _ near: Double, _ edge: Double) -> Pose {
        var pose = start
        let who = role.who, i = role.i, isLead = i == 0, swims = who.body == .fish, lag = isLead || role.isFoe ? 0 : chance(i, 81) * 0.25
        if role.isFoe {
            // Whoever they pick on arrives a moment later and leaves on their own.
            let first = beats[0], last = beats[beats.count - 1], arrive = smooth(part(first.start + 0.3, first.end + 0.2)), leave = smooth(part(last.start, last.start + 1))
            pose.x = mix(mix(edge, spot, arrive), edge, leave)
            if arrive < 1 || leave > 0 { pose.stride = 1; if leave > 0 { pose.facing = near } }
        }
        for beat in beats where t >= beat.start {
            if role.joins > beat.start { continue }
            let p = clamp((now(beat) * (1 + lag) - lag)), on = isOn(beat), q = smooth(p)
            if role.isFoe {
                switch beat.act {
                case .fight:
                    if on { let middle = W / 2; pose.x = mix(spot, middle, smooth(clamp(p / 0.2))); pose.stride = p < 0.2 ? 1 : 0; pose.isShown = p < 0.18 || p > 0.84 }
                    if p > 0.84 || !on { let age = t - beat.start - beat.length * 0.84; pose.x = W / 2 + near * age * 900; pose.y = ground - age * 900 + age * age * 700; pose.turn = age * 11 * near; pose.isDizzy = true }
                case .chase:
                    guard on else { continue }
                    let way = scene.seed % 2 == 0 ? 1.0 : -1
                    pose.x = p < 0.5 ? mix(spot, way > 0 ? W + 300 : -300, smooth(p / 0.5)) : mix(way > 0 ? -300 : W + 300, spot, smooth((p - 0.5) / 0.5)); pose.facing = way; pose.stride = 1.6; pose.left = 0.9; pose.right = 0.9; pose.jaw = 0.8; pose.y -= abs(sin(t * 13)) * 16
                case .roar, .breatheFire, .stomp, .smash: if on { pose.x += sin(t * 60) * 4; pose.left = 0.85; pose.right = 0.85; pose.jaw = 0.8 }
                case .dance, .laugh: if on { pose.y -= abs(sin(p * 4 * .pi)) * 26; pose.left = 0.5 + 0.4 * sin(t * 11); pose.right = 0.5 - 0.4 * sin(t * 11) }
                default: break
                }
                continue
            }
            let hop = role.tall * (who.body == .dino ? 0.35 : 0.6)
            switch beat.act {
            case .walkIn, .swimIn: if on { pose.x = mix(edge, spot, swims ? 1 - pow(1 - p, 2) : p); pose.stride = 1; if !swims { pose.y -= abs(sin(pose.step)) * 5 } }
            case .flyIn: if on { pose.x = mix(edge, spot, 1 - pow(1 - p, 2)); pose.y -= H * 0.62 * pow(1 - p, 1.5) + sin(p * .pi) * 40; pose.flap = t * 17; pose.turn = -pose.facing * 0.22 * (1 - p); pose.left = 0.8; pose.right = 0.8 }
            case .popUp: if on { pose.y += role.tall * 1.15 * (1 - min(spring(p * 1.1), 1.12)); pose.left = 0.9 * (1 - q) + 0.2; pose.right = pose.left }
            case .dropIn: if on { let fall = clamp(p / 0.385); pose.y -= H * 1.1 * (1 - fall * fall); let age = max(t - beat.start - 0.5 - lag, 0); pose.squash += p > 0.385 ? 0.34 * exp(-age * 7) * cos(age * 20) : -0.1; pose.left = 1 - q; pose.right = 1 - q }
            case .sneakIn:
                guard on else { break }
                // Two peeks round the edge of the screen, then in they come.
                let peek = p < 0.6 ? pow(sin(clamp(p / 0.6) * 2 * .pi), 2) : 0
                pose.x = p < 0.6 ? edge + (near < 0 ? 1 : -1) * role.tall * 1.05 * peek : mix(edge, spot, smooth((p - 0.6) / 0.4)); pose.turn = p < 0.6 ? pose.facing * 0.2 * peek : 0; pose.stride = p < 0.6 ? 0 : 1.2

            case .dance:
                guard on else { break }
                let groove = sin(p * 5 * .pi + Double(i % 2) * .pi), ease = sin(p * .pi)
                pose.x += groove * role.tall * 0.09; pose.turn += groove * 0.16 * ease; pose.y -= abs(sin(p * 10 * .pi / 2)) * role.tall * 0.09; pose.left = 0.5 + 0.45 * groove; pose.right = 0.5 - 0.45 * groove; pose.step = p * 10 * .pi; pose.stride = 0.5; if p > 0.45, p < 0.7 { pose.facing *= -1 }
            case .jump:
                guard on else { break }
                let two = (p * 2).truncatingRemainder(dividingBy: 1), up = sin(two * .pi), long = swims ? H * 0.42 : hop
                pose.y -= up * long; pose.squash += two < 0.12 || two > 0.9 ? 0.16 : -0.07; pose.left = 0.2 + 0.8 * up; pose.right = pose.left; pose.flap = t * 20; pose.jaw = 0.4 * up
                if swims { pose.turn = -pose.facing * cos(two * .pi) * 0.75 }
            case .roar: if on { let open = clamp(sin(p * .pi) * 2.2); pose.jaw = open; pose.tall *= 1 + 0.1 * open; pose.turn -= pose.facing * 0.1 * open; pose.left = 0.75 * open; pose.right = 0.75 * open }
            case .breatheFire:
                guard on else { break }
                if isLead { let open = p < 0.14 ? 0 : clamp((1 - p) * 7) * clamp((p - 0.14) * 9); pose.jaw = open; pose.turn += pose.facing * (p < 0.14 ? -0.14 : 0.07 * open); pose.x += sin(t * 60) * 2 * open } else { pose = cheer(pose, p) }
            case .stomp: if on { let local = (p * beat.length - 0.0) / 0.42, up = abs(sin(clamp(local / 3.33) * 3.33 * .pi)); pose.y -= up * role.tall * 0.1; pose.step = p * 20; pose.stride = 0.9; pose.left = 0.3 + 0.5 * up; pose.right = 0.6 - 0.4 * up }
            case .eat, .steal:
                guard on, isLead else { if on { pose = cheer(pose, p) }; break }
                // Up to the rectangle and back down again.
                let m = beat.act == .eat ? Puppet.mouth(who.body) : CGPoint(x: 0, y: -200), s = pose.scale, reach = p < 0.33 ? smooth(p / 0.33) : p < 0.72 ? 1 : 1 - smooth((p - 0.72) / 0.28), hold = beat.act == .steal && p > 0.42 ? 1 - smooth(clamp((p - 0.42) / 0.4)) : reach
                pose.x = mix(pose.x, home.x - pose.facing * m.x * s, hold); pose.y = mix(pose.y, (beat.act == .eat ? meeting.y : home.y) - m.y * s, hold); pose.flap = t * 20; pose.turn += pose.facing * -0.12 * hold
                if beat.act == .eat { pose.jaw = p < 0.3 ? p / 0.3 : p < 0.72 ? abs(cos((p - 0.33) * 24)) : 0; pose.squash += p > 0.8 ? 0.12 * sin((p - 0.8) * 5 * .pi) : 0; pose.left = 0.6; pose.right = 0.6 } else { pose.left = 1; pose.right = 1 }
            case .spin: if on { if who.has(.wheels) || swims || who.has(.wings) || who.body == .thing { pose.turn += pose.facing * smooth(p) * 2 * .pi; pose.y -= sin(p * .pi) * role.tall * 0.55 } else { let c = cos(p * 6 * .pi); pose.facing *= abs(c) < 0.3 ? (c < 0 ? -0.3 : 0.3) : c; pose.left = 0.6; pose.right = 0.6 } }
            case .wave: if on { pose.left = 0.78 + 0.2 * sin(t * 16); pose.jaw = p > 0.3 && p < 0.7 ? 0.45 : 0; pose.turn += sin(t * 5) * 0.04 }
            case .fight:
                guard on, isLead else { if on { pose = cheer(pose, p) }; break }
                let there = scene.foe == nil ? home.x : W / 2, come = p < 0.2 ? smooth(p / 0.2) : p < 0.84 ? 1 : 1 - smooth((p - 0.84) / 0.16)
                pose.x = mix(pose.x, there, come); if scene.foe == nil { pose.y = mix(pose.y, meeting.y + role.tall * 0.5, come) }
                pose.isShown = p < 0.18 || p > 0.84; pose.stride = 1; pose.left = 0.8; pose.right = 0.8
            case .chase:
                guard on else { break }
                let way = scene.foe == nil ? 1.0 : scene.seed % 2 == 0 ? 1 : -1, after = clamp((p - 0.1) / 0.9)
                pose.x = after < 0.5 ? mix(spot, way > 0 ? W + role.tall : -role.tall, smooth(after / 0.5)) : mix(way > 0 ? -role.tall : W + role.tall, spot, smooth((after - 0.5) / 0.5)); pose.facing = way; pose.stride = 1.5; pose.step = t * 19 + Double(i); pose.jaw = 0.5 + 0.4 * sin(t * 15); pose.turn += way * 0.08
            case .magic: if on { if isLead { pose.left = 0.55 + 0.4 * sin(p * 2.4 * .pi); pose.right = 0.9 * sin(p * .pi); pose.y -= sin(p * .pi) * role.tall * 0.12 } else { pose = cheer(pose, p) } }
            case .flood: if on { pose.left = 0.95; pose.right = 0.95; pose.jaw = 0.7 }; if !swims, who.body != .octopus { pose.y -= H * 0.1 * smooth(p); pose.turn += sin(t * 2.6 + Double(i)) * 0.09 }
            case .fallOver: if on { let down = p < 0.32 ? pow(p / 0.32, 2) : p < 0.72 ? 1 : 1 - smooth((p - 0.72) / 0.28); pose.turn = pose.facing * 1.45 * down; pose.y -= role.tall * (who.body == .thing ? 0.34 : 0.17) * down; pose.isDizzy = p > 0.34 && p < 0.95; pose.left = 0.8 * down; pose.right = 0.9 * down; pose.jaw = 0.5 * down }
            case .grow: pose.tall *= 1 + 0.55 * min(on ? spring(p * 1.2) : 1, 1.15); if on { pose.left = 0.9 * sin(p * .pi); pose.right = pose.left }
            case .multiply: if on { pose.squash += sin(p * 8 * .pi) * 0.1 * (1 - p); pose.left = 0.8; pose.right = 0.8 }
            case .rain, .burst: if on { pose.left = 0.85 + 0.12 * sin(t * 9 + Double(i)); pose.right = 0.85 - 0.12 * sin(t * 9 + Double(i)); pose.jaw = 0.5; pose.y -= abs(sin(p * 4 * .pi)) * role.tall * 0.06 }
            case .smash:
                guard on, isLead else { if on { pose = cheer(pose, p) }; break }
                let come = p < 0.36 ? pow(p / 0.36, 2) : 1 - smooth((p - 0.36) / 0.5), hit = target
                pose.x = mix(pose.x, hit.midX, clamp(come)); pose.y = mix(pose.y, hit.midY + pose.tall * 0.4, clamp(come)) - sin(clamp(p / 0.36) * .pi) * 60; pose.tall *= 1 + 0.25 * clamp(come); pose.turn += pose.facing * 0.3 * clamp(come); pose.right = 0.6; pose.left = 0.6; pose.jaw = 0.7
            case .laugh: if on { pose = cheer(pose, p); pose.jaw = 0.35 + 0.35 * abs(sin(p * 9 * .pi)) }

            case .walkOff, .swimOff: pose.x = mix(spot, edge, swims ? p * p : p); pose.facing = near; pose.stride = 1; pose.isShown = p < 1
            case .flyOff: pose.x = mix(spot, edge, p * p); pose.y -= H * 0.85 * p * p; pose.facing = near; pose.flap = t * 18; pose.turn = near * -0.25 * p; pose.isShown = p < 1; pose.left = 0.9; pose.right = 0.9
            case .sink: pose.y += role.tall * 1.3 * p * p; pose.left = 0.9; pose.right = 0.9; pose.turn += sin(t * 9) * 0.06; pose.isShown = p < 1
            case .explode: let age = t - beat.start - lag; pose.tall *= 1 + 0.35 * clamp(age / 0.55); pose.x += sin(t * 90) * 7 * clamp(age / 0.55); pose.jaw = 0.8; pose.left = 0.9; pose.right = 0.9; pose.isShown = age < 0.55
            case .poof: let age = t - beat.start - lag; pose.left = 0.75 + 0.2 * sin(t * 16); pose.isShown = age < 0.36
            }
        }
        return pose
    }

    private func cheer(_ pose: Pose, _ p: Double) -> Pose {
        var pose = pose
        pose.y -= abs(sin(p * 6 * .pi)) * pose.tall * 0.07; pose.squash += sin(p * 18 * .pi) * 0.035; pose.left = 0.7 + 0.25 * sin(p * 15); pose.right = 0.7 - 0.25 * sin(p * 15); pose.jaw = 0.5
        return pose
    }

    // MARK: Effects

    private func effects(_ beat: Beat, _ scene: Fresh, lead: Pose, foe: Pose?, mouth: CGPoint, target: CGRect, ground: Double, props: [GraphicsContext.ResolvedText], everyone: [Pose], _ k: Int) {
        let age = t - beat.start, p = age / beat.length
        func puff(_ p: CGPoint, _ r: Double, _ colour: Color, _ strength: Double) { if strength > 0 { dot(p, r, colour.opacity(strength)); dot(CGPoint(x: p.x - r * 0.25, y: p.y - r * 0.3), r * 0.6, .white.opacity(strength * 0.35)) } }
        func prop(_ i: Int, _ p: CGPoint, _ size: Double, angle: Double, opacity: Double = 1) { if size > 1, opacity > 0, p.y < H + 90 { moved(p, angle: angle, scale: size / 100, opacity: opacity).draw(props[i % props.count], at: .zero) } }
        func dust(_ x: Double, since: Double, _ strength: Double) { let a = age - since; if a > 0, a < 0.7 { for i in 0..<14 { let way = (Double(i) - 6.5) / 6.5; puff(CGPoint(x: x + way * (60 + 260 * a) * strength, y: ground - chance(i, 90) * 50 * a), (14 + 26 * a) * strength, Color(white: 0.82), 0.6 * (1 - a / 0.7)) } } }

        switch beat.act {
        case .dropIn: dust(lead.x, since: 0.5, 1)
        case .popUp: if scene.star.body != .octopus { dust(lead.x, since: 0.02, 0.8) } else { for i in 0..<16 where age < 1 { let x = lead.x + (chance(i, 91) - 0.5) * 500 * age; dot(CGPoint(x: x, y: H - (420 * chance(i, 92) + 160) * age + 620 * age * age), 5 + 8 * chance(i, 93), .cyan.opacity(0.7 * (1 - age))) } }
        case .stomp: for j in 0..<3 { dust(lead.x, since: 0.25 + Double(j) * 0.42, 1.15) }
        case .walkIn, .walkOff, .chase:
            if scene.star.has(.wheels) || beat.act == .chase, age < beat.length { for i in 0..<12 { let a = (t * 2.2 + Double(i) / 12).truncatingRemainder(dividingBy: 1); puff(CGPoint(x: lead.x - lead.facing * (lead.tall * 0.4 + a * 190), y: ground - 10 - a * 50 * chance(i, 94)), 8 + 22 * a, Color(white: 0.88), 0.5 * (1 - a)) } }
        case .roar:
            for j in 0..<4 { let a = (age - 0.15 - Double(j) * 0.2) / 0.7; if a > 0, a < 1 { context.stroke(Path { $0.addArc(center: mouth, radius: 40 + 420 * a, startAngle: .radians(lead.facing > 0 ? -0.75 : .pi - 0.75), endAngle: .radians(lead.facing > 0 ? 0.6 : .pi + 0.6), clockwise: false) }, with: .color(.white.opacity(0.65 * (1 - a))), style: StrokeStyle(lineWidth: 11 * (1 - a) + 2, lineCap: .round)) } }
        case .breatheFire: flames(from: mouth, to: foe.map { CGPoint(x: $0.x, y: $0.y - $0.tall * 0.4) } ?? CGPoint(x: abs(target.midX - mouth.x) < 220 ? target.midX + lead.facing * 380 : target.midX, y: min(max(target.midY, H * 0.25), H * 0.7)), since: beat.start + 0.3, until: beat.end - 0.2)
        case .eat: for i in 0..<34 { let a = age - 0.62 - Double(i / 12) * 0.24; if a > 0 { let s = 5 + 9 * chance(i, 95); moved(CGPoint(x: home.x + (chance(i, 96) - 0.5) * 520 * a, y: meeting.y - 150 * chance(i, 97) * a + 700 * a * a), angle: a * 9).fill(Path(roundedRect: CGRect(x: -s, y: -s / 2, width: s * 2, height: s), cornerRadius: 3), with: .color(i % 4 == 0 ? .yellow : Color(white: 0.09))) } }
        case .fight:
            guard p > 0.12, p < 1.05 else { break }
            // A proper cartoon scrap: a rolling cloud with fists, feet and stars flying out.
            let c = scene.foe == nil ? meeting : CGPoint(x: W / 2, y: ground - H * 0.17), size = min(clamp((p - 0.12) * 9), clamp((1.02 - p) * 7)) * H * 0.2, show = min(size / (H * 0.1), 1)
            for i in 0..<9 { let a = Double(i) * 0.7 + t * 7, far = size * (0.85 + 0.4 * abs(sin(t * 11 + Double(i) * 2))), tip = CGPoint(x: c.x + cos(a) * far * 1.35, y: c.y + sin(a) * far); context.stroke(Path { $0.move(to: c); $0.addLine(to: tip) }, with: .color(i % 2 == 0 ? Color(red: 1, green: 0.8, blue: 0.62) : Color(red: 0.25, green: 0.27, blue: 0.4)), style: StrokeStyle(lineWidth: 15, lineCap: .round)); dot(tip, 15, i % 2 == 0 ? Color(red: 1, green: 0.8, blue: 0.62) : Color(white: 0.12)) }
            for i in 0..<20 { let a = Double(i) * 2.4 + t * 5, far = size * (0.25 + 0.6 * chance(i, 98)), r = size * (0.32 + 0.16 * chance(i, 99)) * (1 + 0.12 * sin(t * 25 + Double(i))); let at = CGPoint(x: c.x + cos(a) * far * 1.25, y: c.y + sin(a) * far * 0.85); dot(at, r, Color(white: 0.7 + 0.25 * chance(i, 100)).opacity(show)); dot(CGPoint(x: at.x - r * 0.2, y: at.y - r * 0.25), r * 0.7, .white.opacity(0.5 * show)) }
            for i in 0..<9 { let a = (t * 1.7 + chance(i, 101)).truncatingRemainder(dividingBy: 1), way = chance(i, 102) * 2 * .pi, at = CGPoint(x: c.x + cos(way) * size * (0.8 + 1.5 * a), y: c.y + sin(way) * size * (0.7 + 1.2 * a)); sparkle(at, 20 * (1 - a) * show, i % 3 == 0 ? .red : .yellow) }
            let words = ["POW!", "BIFF!", "WALLOP!", "OOF!"], word = context.resolve(Text(words[(Int(t * 4) + k) % 4]).font(.system(size: 66, weight: .black, design: .rounded)).foregroundStyle(.yellow)), shadow = context.resolve(Text(words[(Int(t * 4) + k) % 4]).font(.system(size: 66, weight: .black, design: .rounded)).foregroundStyle(.red))
            let spot = moved(CGPoint(x: c.x + (Int(t * 4) % 2 == 0 ? -1 : 1) * size * 0.9, y: c.y - size * 0.95), angle: Int(t * 4) % 2 == 0 ? -0.2 : 0.17, scale: show); spot.draw(shadow, at: CGPoint(x: 4, y: 5)); spot.draw(word, at: .zero)
        case .magic:
            let from = CGPoint(x: lead.x - lead.facing * lead.tall * 0.2, y: lead.y - lead.tall * 0.85)
            for i in 0..<70 { let a = age - 0.1 - Double(i) * 0.013; if a > 0, a < 0.8 { let f = a / 0.8, r = sin(f * .pi) * 85, spin = f * 14 + Double(i % 3) * 2.1; sparkle(CGPoint(x: mix(from.x, home.x, f) + cos(spin) * r, y: mix(from.y, home.y + 20, f) + sin(spin) * r), 5 + 11 * chance(i, 103), Color(hue: chance(i, 104), saturation: 0.55, brightness: 1).opacity(1 - f * 0.4)) } }
            for i in 0..<24 { let a = age - 0.9; if a > 0 { let way = chance(i, 105) * 2 * .pi, far = 700 * chance(i, 106) * (1 - exp(-2.4 * a)); prop(i, CGPoint(x: home.x + cos(way) * far, y: home.y + 60 + sin(way) * far * 0.6 + 190 * a * a), 62 * clamp(a * 6), angle: a * 4, opacity: 1 - clamp((a - 0.9) / 0.6)) } }
        case .rain: for i in 0..<44 { let y = -80 + (age - chance(i, k + 2) * 1.25) * H * (0.8 + 0.4 * chance(i, k + 3)); if y > -80 { prop(i, CGPoint(x: chance(i, k + 4) * W, y: y), 54 + 56 * chance(i, k + 5), angle: age * 5 * (chance(i, k + 6) - 0.5)) } }
        case .burst:
            for wave in 0..<2 { let a = age - 0.1 - Double(wave) * 0.6; if a > 0 { glow(home, 330, .yellow, 0.8 * (1 - clamp(a / 0.35))); for i in 0..<22 { let j = i + wave * 22; prop(j, CGPoint(x: home.x + (chance(j, k + 7) - 0.5) * 1900 * a, y: home.y + (120 - 420 * chance(j, k + 8)) * a + 640 * a * a), (58 + 58 * chance(j, k + 9)) * clamp(a * 6), angle: a * 7 * (chance(j, k + 1) - 0.5)) } } }
        case .smash: for i in 0..<30 { let a = age - 0.5; if a > 0 { let s = 7 + 15 * chance(i, 107); moved(CGPoint(x: target.midX + (chance(i, 108) - 0.5) * 1300 * a, y: target.midY - (120 + 420 * chance(i, 109)) * a + 950 * a * a), angle: a * 11 * (chance(i, 110) - 0.5)).fill(shape([(-s, s * 0.6), (s * 0.2, -s), (s, s * 0.7)]), with: .color(.white.opacity(0.8))) } }
        case .explode:
            for pose in everyone where pose.x != lead.x {
                let a = age - 0.6, c = CGPoint(x: pose.x, y: pose.y - pose.tall * 0.45)
                guard a > 0, a < 1.1 else { continue }
                glow(c, 240 * (1 - exp(-9 * a)), .orange, 1 - clamp(a / 0.6))
                for i in 0..<12 { let way = Double(i) * 0.52, far = (50 + 130 * chance(i, 170)) * (1 - exp(-5 * a)); dot(CGPoint(x: c.x + cos(way) * far, y: c.y + sin(way) * far - 70 * a), (22 + 22 * chance(i, 171)) * (1 - 0.5 * a), [Color.orange, .yellow, .red, Color(white: 0.25)][i % 4].opacity(0.85 * (1 - a / 1.1))) }
            }
            let a = age - 0.55, c = CGPoint(x: lead.x, y: lead.y - lead.tall * 0.45)
            guard a > 0 else { glow(c, lead.tall * 0.8, .red, 0.5 * clamp(age / 0.5) * abs(sin(t * 26))); break }
            dim(.white, 0.45 * (1 - clamp(a / 0.2))); glow(c, 560 * (1 - exp(-9 * a)), .orange, 1 - clamp(a / 0.7))
            context.stroke(circle(c, 760 * (1 - exp(-3 * a))), with: .color(.white.opacity(0.7 * (1 - clamp(a / 0.7)))), lineWidth: 16 * (1 - clamp(a / 0.7)))
            for i in 0..<30 { let life = 0.7 + 0.8 * chance(i, 111), way = chance(i, 112) * 2 * .pi, far = (70 + 260 * chance(i, 113)) * (1 - exp(-5 * a)); if a < life { dot(CGPoint(x: c.x + cos(way) * far, y: c.y + sin(way) * far * 0.85 - 90 * a), (34 + 40 * chance(i, 114)) * (1 - 0.5 * a / life), [Color.orange, .yellow, .red, Color(white: 0.25)][i % 4].opacity(0.85 * (1 - a / life))) } }
            for i in 0..<20 { prop(i, CGPoint(x: c.x + (chance(i, 115) - 0.5) * 1700 * a, y: c.y - (180 + 700 * chance(i, 116)) * a + 1100 * a * a), 50 + 40 * chance(i, 117), angle: a * 12 * (chance(i, 118) - 0.5)) }
        case .poof: for pose in everyone {
            // Each one goes in its own cloud, wherever it was standing.
            let at = CGPoint(x: pose.x, y: pose.y - pose.tall * 0.45), a = age - 0.32
            guard a > 0, a < 0.95 else { continue }
            for i in 0..<18 { let way = Double(i) * 0.9, far = pose.tall * (0.15 + 0.4 * chance(i, 119)) * (0.7 + 0.8 * a); puff(CGPoint(x: at.x + cos(way) * far, y: at.y + sin(way) * far - 60 * a), pose.tall * 0.17 * (1 + 0.5 * a), Color(white: 0.9), 0.9 * (1 - a / 0.95)) }
            for i in 0..<8 { let way = chance(i, 120) * 2 * .pi; sparkle(CGPoint(x: at.x + cos(way) * 330 * a, y: at.y + sin(way) * 330 * a), 15 * (1 - a), .yellow) }
        }
        case .jump, .swimIn, .swimOff: if scene.star.body == .fish { for i in 0..<34 { let a = (age - Double(i % 4) * 0.35); if a > 0, a < 0.8 { dot(CGPoint(x: lead.x + (chance(i, 121) - 0.5) * 620 * a, y: H * 0.5 - (150 + 420 * chance(i, 122)) * a + 760 * a * a), 4 + 9 * chance(i, 123), Color(red: 0.75, green: 0.93, blue: 1).opacity(0.85 * (1 - a / 0.8))) } } } else if beat.act == .jump { dust(lead.x, since: 0.7, 0.6) }
        case .laugh: for j in 0..<5 where age < beat.length { let a = (age * 1.3 + Double(j) / 5).truncatingRemainder(dividingBy: 1); let ha = context.resolve(Text("HA").font(.system(size: 40, weight: .black, design: .rounded)).foregroundStyle(.white)); moved(CGPoint(x: mouth.x + lead.facing * (50 + 160 * a) + sin(Double(j) * 3) * 40, y: mouth.y - 40 - 170 * a), angle: sin(Double(j) * 5) * 0.3, scale: 0.5 + a, opacity: 1 - a).draw(ha, at: .zero) }
        default: break
        }
    }

    private func sparkle(_ p: CGPoint, _ r: Double, _ colour: Color) {
        guard r > 0.5 else { return }
        context.fill(Path { path in path.move(to: CGPoint(x: p.x, y: p.y - r)); for (x, y) in [(1.0, 0.0), (0, 1), (-1, 0), (0, -1)] { path.addQuadCurve(to: CGPoint(x: p.x + x * r, y: p.y + y * r), control: p) } }, with: .color(colour))
    }

    /// A roaring jet of fire that spreads as it goes and turns to smoke.
    private func flames(from a: CGPoint, to b: CGPoint, since start: Double, until end: Double) {
        guard t > start, t < end + 0.9 else { return }
        var hot = self; hot.context.blendMode = .plusLighter
        let away = hypot(b.x - a.x, b.y - a.y), dx = (b.x - a.x) / away, dy = (b.y - a.y) / away
        for i in 0..<150 {
            let born = start + Double(i) * 0.011, age = t - born, life = 0.62 + 0.25 * chance(i, 130)
            guard age > 0, age < life, born < end else { continue }
            let f = age / life, along = away * 1.15 * (1 - pow(1 - f, 1.7)), drift = (chance(i, 131) - 0.5) * 2 * along * 0.26
            let p = CGPoint(x: a.x + dx * along - dy * drift, y: a.y + dy * along + dx * drift - 70 * f * f), r = 20 + 88 * f * (0.6 + 0.5 * chance(i, 132))
            if f > 0.7 { dot(p, r * 0.7, Color(white: 0.18).opacity(0.28 * (1 - f) / 0.3)) }
            hot.glow(p, r * 1.5, f < 0.2 ? Color(red: 1, green: 0.95, blue: 0.7) : f < 0.5 ? Color(red: 1, green: 0.66, blue: 0.12) : Color(red: 0.95, green: 0.25, blue: 0.04), 0.85 * (1 - f))
        }
        if t < end { hot.glow(a, 90, .yellow, 0.8) }
    }

    /// Scorch marks and flames round the edge of a window.
    private func burn(_ window: CGRect, _ strength: Double) {
        guard strength > 0 else { return }
        for (from, to) in [(CGPoint(x: window.midX, y: window.maxY), CGPoint(x: window.midX, y: window.maxY - 190)), (CGPoint(x: window.minX, y: window.midY), CGPoint(x: window.minX + 130, y: window.midY)), (CGPoint(x: window.maxX, y: window.midY), CGPoint(x: window.maxX - 130, y: window.midY))] {
            context.fill(Path(window), with: .linearGradient(Gradient(colors: [Color(red: 0.12, green: 0.04, blue: 0).opacity(0.78 * strength), .clear]), startPoint: from, endPoint: to))
        }
        for i in 0..<9 { let a = (t * 0.34 + chance(i, 140)).truncatingRemainder(dividingBy: 1); dot(CGPoint(x: window.minX + chance(i, 141) * window.width + sin(t + Double(i)) * 34, y: window.maxY - 80 - a * window.height), 36 + 84 * a, Color(white: 0.16).opacity(0.2 * strength * (1 - a))) }
        func tongue(_ x: Double, _ y: Double, _ h: Double, _ i: Int) {
            let sway = sin(t * 9 + Double(i) * 1.7) * h * 0.16
            for (size, colour) in [(1.0, Color(red: 0.95, green: 0.27, blue: 0.05)), (0.68, Color(red: 1, green: 0.62, blue: 0.1)), (0.36, Color(red: 1, green: 0.95, blue: 0.6))] {
                let w = h * 0.34 * size, tall = h * size
                context.fill(Path { $0.move(to: CGPoint(x: x + sway * size, y: y - tall)); $0.addQuadCurve(to: CGPoint(x: x, y: y + 4), control: CGPoint(x: x + w * 1.9, y: y - tall * 0.2)); $0.addQuadCurve(to: CGPoint(x: x + sway * size, y: y - tall), control: CGPoint(x: x - w * 1.9, y: y - tall * 0.2)) }, with: .color(colour.opacity(0.9 * strength)))
            }
        }
        let along = max(Int(window.width / 44), 6), up = max(Int(window.height / 62), 3), foot = min(window.maxY, H - 4)
        for i in 0...up { for (x, k) in [(window.minX, 0), (window.maxX, 50)] { tongue(x + (chance(i + k, 142) - 0.5) * 18, foot - Double(i) * window.height / Double(up) * 0.92, (38 + 44 * abs(sin(t * 7 + Double(i + k) * 2.1))) * strength * (1 - 0.5 * Double(i) / Double(up)), i + k) } }
        for i in 0...along { tongue(window.minX + Double(i) * window.width / Double(along), foot, (62 + 74 * abs(sin(t * 6 + Double(i) * 2.3))) * strength, i) }
        for i in 0..<40 { let a = (t * 0.5 + chance(i, 143)).truncatingRemainder(dividingBy: 1); dot(CGPoint(x: window.minX + chance(i, 144) * window.width + sin(t * 3 + Double(i)) * 16, y: foot - a * window.height), 1.5 + 2.4 * chance(i, 145), .yellow.opacity(0.9 * strength * (1 - a))) }
    }

    private func cracks(_ window: CGRect, since start: Double, _ strength: Double) {
        guard t > start, strength > 0 else { return }
        let hit = CGPoint(x: window.midX, y: window.midY), grow = 1 - exp(-16 * (t - start)), arms = 15
        func point(_ arm: Int, _ ring: Int) -> CGPoint {
            let a = (Double(arm % arms) + 0.7 * (chance(arm % arms, 150) - 0.5)) / Double(arms) * 2 * .pi, far = pow(Double(ring) / 5, 1.5) * (0.75 + 0.4 * chance(arm % arms, 151)) * grow
            return CGPoint(x: hit.x + cos(a) * far * window.width * 0.62, y: hit.y + sin(a) * far * window.height * 0.62)
        }
        let lines = Path { path in for arm in 0..<arms { path.move(to: hit); for ring in 1...5 { path.addLine(to: point(arm, ring)) }; for ring in 1...3 where chance(arm * 7 + ring, 152) > 0.3 { path.move(to: point(arm, ring)); path.addLine(to: point(arm + 1, ring)) } } }
        var inside = context; inside.clip(to: Path(roundedRect: window, cornerRadius: 12))
        for arm in 0..<arms { for ring in 0..<4 where chance(arm * 5 + ring, 153) > 0.55 { inside.fill(Path { $0.addLines([point(arm, ring), point(arm + 1, ring), point(arm + 1, ring + 1), point(arm, ring + 1)]); $0.closeSubpath() }, with: .color((arm % 2 == 0 ? Color.white : .black).opacity(0.14 * strength))) } }
        inside.translateCrack(lines, strength)
        glow(hit, 300, .white, 0.9 * (1 - part(start, start + 0.3)))
    }

    /// Water filling the bottom of the screen, half behind everybody and half in front.
    private func sea(_ level: Double, isFront: Bool, floating: [GraphicsContext.ResolvedText] = []) {
        func surface(_ x: Double) -> Double { H - level + sin(x * 0.0085 + t * (isFront ? 2.4 : 1.8)) * 13 + sin(x * 0.019 - t * 3.1) * 6 - (isFront ? 0 : 20) }
        let top = stride(from: 0.0, through: W + 24, by: 24).map { CGPoint(x: $0, y: surface($0)) }
        let deep = Color(red: 0.03, green: 0.25, blue: 0.55), shallow = Color(red: 0.2, green: 0.68, blue: 0.9)
        for (i, face) in floating.enumerated() where isFront { for j in 0..<3 { let x = W * chance(i * 3 + j, 160) * 0.9 + W * 0.05 + sin(t * 0.8 + Double(j)) * 40; moved(CGPoint(x: x, y: surface(x) - 14), angle: sin(t * 2.6 + Double(i + j)) * 0.3, scale: 0.6).draw(face, at: .zero) } }
        context.fill(Path { $0.addLines(top); $0.addLine(to: CGPoint(x: W + 24, y: H + 30)); $0.addLine(to: CGPoint(x: 0, y: H + 30)); $0.closeSubpath() }, with: .linearGradient(Gradient(colors: [shallow.opacity(isFront ? 0.36 : 0.62), deep.opacity(isFront ? 0.5 : 0.85)]), startPoint: CGPoint(x: 0, y: H - level), endPoint: CGPoint(x: 0, y: H)))
        context.stroke(Path { $0.addLines(top) }, with: .color(.white.opacity(isFront ? 0.85 : 0.4)), style: StrokeStyle(lineWidth: isFront ? 5 : 3, lineCap: .round))
        if isFront { for i in 0..<26 { let f = (t * 0.35 * (0.6 + chance(i, 161)) + chance(i, 162)).truncatingRemainder(dividingBy: 1), x = chance(i, 163) * W + sin(t * 2 + Double(i)) * 10; context.stroke(circle(CGPoint(x: x, y: H - f * level * 0.92), 3 + 7 * chance(i, 164)), with: .color(.white.opacity(0.5 * (1 - f))), lineWidth: 1.7) } }
    }
}
