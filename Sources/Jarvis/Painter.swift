import JarvisCore
import SwiftUI

/// Draws one moment of an animation. Everything follows from the time alone, so any frame can be drawn by itself.
struct Painter {
    var context: GraphicsContext
    let size: CGSize, t: Double, scene: Scene, card: GraphicsContext.ResolvedSymbol
    var W: Double { size.width }
    var H: Double { size.height }
    var length: Double { scene.length }
    /// Where the rectangle normally sits.
    var home: CGPoint { CGPoint(x: scene.middle == 0 ? W / 2 : scene.middle, y: scene.top + card.size.height / 2) }
    /// Fades in at the start and out at the end.
    var fade: Double { min(clamp(t / 0.5), clamp((length - t) / 0.6)) }

    func paint() {
        if let fresh = scene.fresh { return self.fresh(fresh) }
        switch scene.result.trick {
        case .missiles: missiles()
        case .selfDestruct: selfDestruct()
        case .snap: snap()
        case .ducks: ducks()
        case .money: money()
        case .ufo: ufo()
        case .barrelRoll: barrelRoll()
        case .party: party()
        case .newYear: newYear()
        case .coin: coin()
        case .dice: dice()
        case .eightBall: eightBall()
        case .morning: morning()
        case .night: night()
        case .hearts: hearts()
        case .podBay: podBay()
        case .zombies: zombies()
        case .ghosts: ghosts()
        case .matrix: matrix()
        case .snow: snow()
        case .storm: storm()
        case .blackHole: blackHole()
        case .confetti: confetti()
        case .mic: mic()
        case .slime: slime()
        case .crack: crack()
        case .joke, .roast, .daddy: place()
        }
    }

    // MARK: Tools

    func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
    /// How far through a stretch of time we are, from 0 to 1.
    func part(_ from: Double, _ to: Double) -> Double { clamp((t - from) / (to - from)) }
    func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }
    /// Overshoots a little, then settles at 1.
    func spring(_ x: Double) -> Double { x <= 0 ? 0 : 1 - exp(-6 * x) * cos(11 * x) }
    /// The same "random" number every time for the same thing.
    func chance(_ i: Int, _ salt: Int) -> Double {
        let x = sin(Double(i) * 127.1 + Double(salt) * 311.7) * 43758.5453
        return x - x.rounded(.down)
    }
    func mix(_ a: Double, _ b: Double, _ x: Double) -> Double { a + (b - a) * x }
    func circle(_ p: CGPoint, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)) }

    func dot(_ p: CGPoint, _ r: Double, _ colour: Color) { if r > 0 { context.fill(circle(p, r), with: .color(colour)) } }
    func glow(_ p: CGPoint, _ r: Double, _ colour: Color, _ strength: Double = 1) {
        guard r > 0, strength > 0 else { return }
        context.fill(circle(p, r), with: .radialGradient(Gradient(colors: [colour.opacity(strength), colour.opacity(strength * 0.35), colour.opacity(0)]), center: p, startRadius: 0, endRadius: r))
    }
    func dim(_ colour: Color, _ strength: Double) { context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(colour.opacity(strength))) }
    func moved(_ p: CGPoint, angle: Double = 0, scale: Double = 1, opacity: Double = 1) -> GraphicsContext {
        var copy = context
        copy.translateBy(x: p.x, y: p.y)
        copy.rotate(by: .radians(angle))
        copy.scaleBy(x: scale, y: scale)
        copy.opacity = opacity
        return copy
    }
    /// The rectangle, wherever it's needed.
    func place(_ p: CGPoint? = nil, angle: Double = 0, scale: Double = 1, opacity: Double = 1) {
        guard scale > 0, opacity > 0 else { return }
        moved(p ?? home, angle: angle, scale: scale, opacity: opacity).draw(card, at: .zero)
    }
    func shape(_ points: [(Double, Double)]) -> Path {
        Path { path in path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) }); path.closeSubpath() }
    }

    func firework(at p: CGPoint, since start: Double, hue: Double, reach: Double, sparks: Int = 130, seed: Int = 0) {
        let age = t - start, life = 2.0
        guard age > 0, age < life else { return }
        glow(p, reach * 0.9 * (1 - clamp(age / 0.35)), .white, 0.8)
        let alpha = pow(1 - age / life, 0.7)
        func spot(_ i: Int, _ age: Double) -> CGPoint {
            let angle = chance(i, seed) * 2 * .pi, far = reach * (0.2 + 0.8 * sqrt(chance(i, seed + 9))) * (1 - exp(-3.2 * age))
            return CGPoint(x: p.x + cos(angle) * far, y: p.y + sin(angle) * far + 70 * age * age)
        }
        for i in 0..<sparks {
            let now = spot(i, age), before = spot(i, max(age - 0.24, 0))
            let twinkle = age > 0.8 ? 0.45 + 0.55 * abs(sin(age * 22 + Double(i))) : 1
            let colour = Color(hue: (hue + chance(i, seed + 3) * 0.09).truncatingRemainder(dividingBy: 1), saturation: i % 5 == 0 ? 0.15 : 0.8, brightness: 1).opacity(alpha * twinkle)
            context.stroke(Path { $0.move(to: before); $0.addLine(to: now) }, with: .color(colour), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
            dot(now, 2.6, .white.opacity(alpha * twinkle))
        }
    }

    // MARK: Missiles

    private static let flight: [(Double, Double)] = [(0.5, 0.09), (0.53, 0.3), (0.68, 0.5), (0.86, 0.42), (0.84, 0.2), (0.68, 0.17), (0.52, 0.36), (0.3, 0.3), (0.15, 0.4), (0.2, 0.62), (0.36, 0.72), (0.5, 0.86)]
    /// A smooth line through all of the points above.
    private func flown(_ x: Double) -> CGPoint {
        let points = Self.flight, along = clamp(x) * Double(points.count - 1), i = min(Int(along), points.count - 2), f = along - Double(i)
        func p(_ j: Int) -> (Double, Double) { points[min(max(j, 0), points.count - 1)] }
        func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
            0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f * f * f)
        }
        let (a, b, c, d) = (p(i - 1), p(i), p(i + 1), p(i + 2))
        return CGPoint(x: curve(a.0, b.0, c.0, d.0) * W, y: curve(a.1, b.1, c.1, d.1) * H)
    }

    private func missiles() {
        let launch = 2.1, crash = 4.3
        func along(_ time: Double) -> Double { let x = clamp((time - launch) / (crash - launch)); return 0.35 * x * x + 0.65 * x }
        // Smoke
        for i in 0..<230 {
            let born = launch + Double(i) * 0.0096, age = t - born
            guard age > 0, age < 1.7 else { continue }
            let p = flown(along(born))
            dot(CGPoint(x: p.x + (chance(i, 1) - 0.5) * 30 * age, y: p.y + (chance(i, 2) - 0.7) * 34 * age), 6 + 5 * chance(i, 4) + age * 26, Color(white: 0.8 + 0.2 * chance(i, 3)).opacity(0.24 * (1 - age / 1.7)))
        }
        let shake = t < launch ? sin(t * 70) * (0.5 + t * 1.4) : t < launch + 0.3 ? sin(t * 90) * 7 * (1 - (t - launch) / 0.3) : 0
        if t > launch, t < crash {
            let here = flown(along(t)), ahead = flown(along(t) + 0.004)
            missile(at: here, angle: atan2(ahead.y - here.y, ahead.x - here.x), scale: 1.15 * smooth(part(launch, launch + 0.2)))
        }
        let ground = flown(1)
        if t > crash {
            let age = t - crash
            dim(.white, 0.5 * (1 - clamp(age / 0.25)))
            glow(ground, 420 * smooth(clamp(age / 0.18)) * (1 - 0.3 * clamp(age)), .orange, 1 - clamp(age / 0.9))
            context.stroke(circle(ground, 640 * (1 - exp(-3 * age))), with: .color(.white.opacity(0.6 * (1 - clamp(age / 0.7)))), lineWidth: 12 * (1 - clamp(age / 0.7)))
            for i in 0..<26 {
                let life = 0.9 + chance(i, 7) * 0.9, a = chance(i, 4) * 2 * .pi, far = (60 + 130 * chance(i, 5)) * (1 - exp(-4 * age))
                guard age < life else { continue }
                let fire = i % 2 == 0 ? Color.orange : i % 3 == 0 ? .yellow : Color(white: 0.3)
                dot(CGPoint(x: ground.x + cos(a) * far, y: ground.y + sin(a) * far * 0.8 - 70 * age), (26 + 30 * chance(i, 6)) * (1 - age / life * 0.6), fire.opacity(0.75 * (1 - age / life)))
            }
            for i in 0..<22 {  // Bits of missile
                let vx = (chance(i, 11) - 0.5) * 1300, vy = -350 - chance(i, 12) * 650
                let p = CGPoint(x: ground.x + vx * age, y: ground.y + vy * age + 900 * age * age)
                if p.y < H + 30 { moved(p, angle: age * 14 * (chance(i, 13) - 0.5) * 2).fill(Path(CGRect(x: -6, y: -3, width: 12, height: 6)), with: .color(i % 2 == 0 ? .red : Color(white: 0.85))) }
            }
            firework(at: ground, since: crash, hue: 0.08, reach: 380, sparks: 170, seed: 40)
            let bursts: [(Double, Double, Double)] = [(0.22, 0.32, 0.55), (0.78, 0.28, 0.93), (0.5, 0.22, 0.13), (0.34, 0.5, 0.78), (0.68, 0.48, 0.35)]
            for (i, burst) in bursts.enumerated() {
                let start = 4.95 + Double(i) * 0.25, target = CGPoint(x: burst.0 * W, y: burst.1 * H), up = part(start - 0.5, start)
                if up > 0, up < 1 {
                    let p = CGPoint(x: mix(ground.x, target.x, up), y: mix(ground.y, target.y, 1 - (1 - up) * (1 - up)))
                    glow(p, 16, .yellow); dot(p, 3, .white)
                }
                firework(at: target, since: start, hue: burst.2, reach: 270, seed: 50 + i)
            }
        }
        place(CGPoint(x: home.x + shake, y: home.y - (t > launch && t < launch + 0.4 ? 10 * sin(part(launch, launch + 0.4) * .pi) : 0)))
    }

    private func missile(at p: CGPoint, angle: Double, scale: Double) {
        let c = moved(p, angle: angle, scale: scale), flame = 34 + 16 * sin(t * 90) + 8 * sin(t * 57)
        glow(CGPoint(x: p.x - cos(angle) * 60, y: p.y - sin(angle) * 60), 90, .orange, 0.7)
        c.fill(Path { $0.move(to: CGPoint(x: -44, y: -11)); $0.addQuadCurve(to: CGPoint(x: -44 - flame * 1.5, y: 0), control: CGPoint(x: -60, y: -15)); $0.addQuadCurve(to: CGPoint(x: -44, y: 11), control: CGPoint(x: -60, y: 15)) }, with: .color(.orange))
        c.fill(Path { $0.move(to: CGPoint(x: -44, y: -6)); $0.addQuadCurve(to: CGPoint(x: -44 - flame * 0.8, y: 0), control: CGPoint(x: -56, y: -8)); $0.addQuadCurve(to: CGPoint(x: -44, y: 6), control: CGPoint(x: -56, y: 8)) }, with: .color(.yellow))
        for side in [-1.0, 1] {
            c.fill(shape([(-44, 12 * side), (-20, 12 * side), (-40, 30 * side), (-54, 30 * side)]), with: .color(Color(red: 0.8, green: 0.1, blue: 0.12)))
        }
        c.fill(Path(roundedRect: CGRect(x: -46, y: -14, width: 72, height: 28), cornerRadius: 5), with: .linearGradient(Gradient(colors: [.white, Color(white: 0.62)]), startPoint: CGPoint(x: 0, y: -14), endPoint: CGPoint(x: 0, y: 14)))
        c.fill(Path { $0.move(to: CGPoint(x: 25, y: -14)); $0.addQuadCurve(to: CGPoint(x: 60, y: 0), control: CGPoint(x: 48, y: -13)); $0.addQuadCurve(to: CGPoint(x: 25, y: 14), control: CGPoint(x: 48, y: 13)) },
               with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.3, blue: 0.3), Color(red: 0.7, green: 0.05, blue: 0.1)]), startPoint: CGPoint(x: 0, y: -14), endPoint: CGPoint(x: 0, y: 14)))
        c.fill(Path(CGRect(x: -34, y: -14, width: 7, height: 28)), with: .color(Color(red: 0.85, green: 0.12, blue: 0.15)))
        c.fill(circle(CGPoint(x: 6, y: 0), 7), with: .color(Color(red: 0.2, green: 0.55, blue: 0.95)))
        c.stroke(circle(CGPoint(x: 6, y: 0), 7), with: .color(Color(white: 0.4)), lineWidth: 2)
    }

    // MARK: The rectangle in trouble

    private func selfDestruct() {
        let bang = 3.0, back = 5.0
        if t < bang {
            let pulse = pow(1 - t.truncatingRemainder(dividingBy: 1), 1.5)  // Once a second, so it never strobes.
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(Gradient(colors: [.red.opacity(0), .red.opacity(0.5 * pulse)]), center: CGPoint(x: W / 2, y: H / 2), startRadius: H * 0.3, endRadius: W * 0.62))
            let force = 1 + t * t * 1.3
            place(CGPoint(x: home.x + sin(t * 83) * force, y: home.y + cos(t * 71) * force * 0.6), angle: sin(t * 61) * 0.004 * force, scale: 1 + 0.05 * pulse)
        } else {
            let age = t - bang
            dim(.white, 0.55 * (1 - clamp(age / 0.3)))
            glow(home, 460 * smooth(clamp(age / 0.15)), .orange, 1 - clamp(age / 0.7))
            context.stroke(circle(home, 900 * (1 - exp(-2.4 * age))), with: .color(.orange.opacity(0.6 * (1 - clamp(age / 0.9)))), lineWidth: 14 * (1 - clamp(age / 0.9)))
            if age < 2.2 { shards(age) }
            if t > back { place(CGPoint(x: home.x, y: mix(-60, home.y, spring(t - back)))) }
        }
    }

    private func shards(_ age: Double) {
        let columns = 9, rows = 3, w = card.size.width, h = card.size.height
        func corner(_ x: Int, _ y: Int) -> CGPoint {
            let edgeX = x == 0 || x == columns, edgeY = y == 0 || y == rows, i = y * 20 + x
            return CGPoint(x: (Double(x) + (edgeX ? 0 : (chance(i, 21) - 0.5) * 0.7)) * w / Double(columns) - w / 2, y: (Double(y) + (edgeY ? 0 : (chance(i, 22) - 0.5) * 0.7)) * h / Double(rows) - h / 2)
        }
        for y in 0..<rows {
            for x in 0..<columns {
                let (a, b, c, d) = (corner(x, y), corner(x + 1, y), corner(x + 1, y + 1), corner(x, y + 1))
                for (half, points) in [[a, b, c], [a, c, d]].enumerated() {
                    let i = (y * columns + x) * 2 + half, middle = CGPoint(x: (points[0].x + points[1].x + points[2].x) / 3, y: (points[0].y + points[1].y + points[2].y) / 3)
                    let vx = middle.x * 3.4 + (chance(i, 23) - 0.5) * 500, vy = middle.y * 6 + (chance(i, 24) - 0.35) * 520
                    var piece = moved(CGPoint(x: home.x + middle.x + vx * age, y: home.y + middle.y + vy * age + 620 * age * age), angle: (chance(i, 25) - 0.5) * 16 * age, scale: 1 + age * 0.3)
                    piece.translateBy(x: -middle.x, y: -middle.y)
                    piece.clip(to: Path { $0.addLines(points); $0.closeSubpath() })
                    piece.draw(card, at: .zero)
                }
            }
        }
    }

    private func snap() {
        let w = card.size.width, h = card.size.height, left = home.x - w / 2
        /// The dust that leaves each part of the rectangle as the edge passes over it.
        func dust(_ age: (Double) -> Double) {
            for i in 0..<620 {
                let x = chance(i, 31), y = chance(i, 32), old = age(x)
                guard old > 0, old < 1.7 else { continue }
                let p = CGPoint(x: left + x * w + old * (110 + 260 * chance(i, 33)) + sin(old * 5 + Double(i)) * 12, y: home.y - h / 2 + y * h + old * (chance(i, 34) - 0.62) * 230)
                let colour: Color = i % 9 == 0 ? .cyan : i % 4 == 0 ? .white : Color(white: 0.12 + 0.35 * chance(i, 35))
                dot(p, 1.2 + 2.3 * chance(i, 36), colour.opacity(1 - old / 1.7))
            }
        }
        func partly(from x: Double) {
            var c = context
            c.clip(to: Path(CGRect(x: left + x * w, y: home.y - h, width: w * 2, height: h * 3)))
            c.draw(card, at: home)
        }
        if t < 0.45 { place() }
        else if t < 3.2 {
            glow(home, 300, .yellow, 0.6 * (1 - part(0.45, 0.7)))
            let edge = part(0.7, 2)
            if edge < 1 { partly(from: edge) }
            dust { t - (0.7 + $0 * 1.3) }
        } else {
            // The same dust, blowing back together.
            let edge = part(3.3, 4.4)
            dust { (3.3 + (1 - $0) * 1.1) + 0.25 - t }
            if edge > 0 { partly(from: 1 - edge) }
        }
    }

    private func barrelRoll() {
        let x = part(0, 1.6), turn = smooth(x) * 4 * .pi, drop = sin(x * .pi)
        let p = CGPoint(x: home.x, y: home.y + drop * card.size.width * 0.62)
        for i in 1...5 where x > 0 && x < 1 { place(p, angle: turn - Double(i) * 0.13 * drop, scale: 1 + 0.25 * drop, opacity: 0.1) }
        place(p, angle: turn, scale: 1 + 0.25 * drop)
    }

    private func ufo() {
        let low = CGPoint(x: home.x, y: H * 0.5), arrive = spring(part(0.6, 1.6) * 1.2)
        let leave = pow(part(3.5, 4.3), 2.4)
        var ship = CGPoint(x: mix(-160, home.x, arrive), y: H * 0.2 + sin(t * 3) * 8)
        ship = CGPoint(x: ship.x + leave * W * 0.9, y: ship.y - leave * H * 0.5)
        let beam = min(part(1.6, 1.9), 1 - part(3.2, 3.45)), up = smooth(part(1.9, 3.2))
        if beam > 0 {
            let wide = 190 + 8 * sin(t * 20)
            context.fill(shape([(ship.x - 40, ship.y + 14), (ship.x + 40, ship.y + 14), (ship.x + wide, H * 0.62), (ship.x - wide, H * 0.62)]),
                         with: .linearGradient(Gradient(colors: [Color(red: 0.6, green: 1, blue: 0.7).opacity(0.75 * beam), Color(red: 0.6, green: 1, blue: 0.7).opacity(0)]), startPoint: ship, endPoint: CGPoint(x: ship.x, y: H * 0.64)))
        }
        if t < 3.2 {
            let float = smooth(part(0.1, 1.1)), p = CGPoint(x: home.x, y: mix(mix(home.y, low.y, float), ship.y + 20, up))
            place(p, angle: sin(t * 7) * 0.1 * float + up * up * 5, scale: 1 - up * 0.94)
        }
        if t < 4.4 { saucer(ship, tilt: -leave * 0.5 + sin(t * 3) * 0.04, scale: 1 - leave * 0.6) }
        if t > 4.25, t < 4.7 { glow(CGPoint(x: W * 0.93, y: H * 0.04), 60 * sin(part(4.25, 4.7) * .pi), .white) }
        if t > 5 { place(CGPoint(x: home.x, y: mix(-60, home.y, spring(t - 5)))) }
    }

    private func saucer(_ p: CGPoint, tilt: Double, scale: Double) {
        let c = moved(p, angle: tilt, scale: scale * 1.25)
        c.fill(Path(ellipseIn: CGRect(x: -42, y: -46, width: 84, height: 72)), with: .linearGradient(Gradient(colors: [Color(red: 0.75, green: 0.95, blue: 1).opacity(0.9), Color(red: 0.3, green: 0.6, blue: 0.8).opacity(0.7)]), startPoint: CGPoint(x: 0, y: -46), endPoint: CGPoint(x: 0, y: 10)))
        c.fill(Path(ellipseIn: CGRect(x: -15, y: -34, width: 30, height: 34)), with: .color(Color(red: 0.4, green: 0.85, blue: 0.35)))  // The pilot
        for x in [-6.0, 6] { c.fill(Path(ellipseIn: CGRect(x: x - 4, y: -26, width: 8, height: 11)), with: .color(.black)) }
        c.fill(Path(ellipseIn: CGRect(x: -110, y: -18, width: 220, height: 46)), with: .linearGradient(Gradient(colors: [Color(white: 0.88), Color(white: 0.4)]), startPoint: CGPoint(x: 0, y: -18), endPoint: CGPoint(x: 0, y: 28)))
        for i in 0..<7 {
            let lit = Int(t * 6) % 7 == i
            c.fill(circle(CGPoint(x: Double(i - 3) * 28, y: 8 - abs(Double(i - 3)) * 1.6), lit ? 7 : 5), with: .color(lit ? .yellow : Color(red: 0.9, green: 0.4, blue: 0.2)))
        }
    }

    // MARK: Things that fall

    private func ducks() {
        let r = 46.0, perRow = max(Int(W / (r * 1.75)), 1), gap = W / Double(perRow), count = perRow * 2 + perRow / 2
        let away = max(t - 5.4, 0)
        for i in 0..<count {
            // Fill the bottom row first, in a jumbled order.
            let row = i / perRow, slot = (i % perRow * 7 + row * 3) % perRow
            let x = (Double(slot) + (row % 2 == 0 ? 0.5 : 0.95)) * gap + (chance(i, 41) - 0.5) * 14
            let y = H - r * 0.75 - Double(row) * r * 1.35, start = 0.1 + Double(i) * 3.1 / Double(count), fall = 1.05, x0 = clamp((t - start) / fall)
            guard t > start else { continue }
            let after = max(t - start - fall, 0), bounce = after < 0.42 ? sin(after / 0.42 * .pi) * 34 : 0
            let rise = -120 * sin(x0 * .pi)
            let p = CGPoint(x: mix(home.x, x, x0), y: mix(home.y, y, x0 * x0) + rise * (1 - x0) - bounce + 1700 * away * away * (0.8 + 0.4 * chance(i, 42)))
            duck(p, r, angle: (1 - x0) * (chance(i, 43) - 0.5) * 14 + (chance(i, 44) - 0.5) * 0.35, facing: chance(i, 45) > 0.5 ? 1 : -1)
        }
        place(CGPoint(x: home.x + (t < 3.2 ? sin(t * 50) * 2 : 0), y: home.y))
    }

    private func duck(_ p: CGPoint, _ r: Double, angle: Double, facing: Double) {
        guard p.y < H + r * 2 else { return }
        var c = moved(p, angle: angle)
        c.scaleBy(x: facing * r / 46, y: r / 46)
        let body = Gradient(colors: [Color(red: 1, green: 0.88, blue: 0.25), Color(red: 0.96, green: 0.68, blue: 0.05)])
        func fill(_ path: Path, from: Double, to: Double) { c.fill(path, with: .linearGradient(body, startPoint: CGPoint(x: 0, y: from), endPoint: CGPoint(x: 0, y: to))) }
        fill(shape([(-30, 4), (-50, -14), (-24, -8)]), from: -14, to: 6)
        fill(Path(ellipseIn: CGRect(x: -42, y: -12, width: 80, height: 46)), from: -12, to: 34)
        c.fill(Path(ellipseIn: CGRect(x: 30, y: -34, width: 24, height: 11)), with: .color(Color(red: 1, green: 0.45, blue: 0.1)))
        fill(circle(CGPoint(x: 18, y: -26), 21), from: -47, to: -5)
        c.fill(circle(CGPoint(x: 24, y: -32), 4.5), with: .color(.black)); c.fill(circle(CGPoint(x: 25.5, y: -33.5), 1.6), with: .color(.white))
        c.stroke(Path { $0.move(to: CGPoint(x: -24, y: 4)); $0.addQuadCurve(to: CGPoint(x: 8, y: 6), control: CGPoint(x: -8, y: 24)) }, with: .color(Color(red: 0.85, green: 0.55, blue: 0)), lineWidth: 2.5)
        c.fill(Path(ellipseIn: CGRect(x: 8, y: -42, width: 10, height: 6)), with: .color(.white.opacity(0.5)))
    }

    private func money() {
        for i in 0..<110 {
            let start = Double(i) * 0.034, age = t - start
            guard age > 0 else { continue }
            let fall = 210 + 130 * chance(i, 51), sway = sin(age * (2 + chance(i, 52) * 2) + Double(i)) * 46
            let p = CGPoint(x: chance(i, 53) * W + sway, y: -40 + fall * age)
            guard p.y < H + 60 else { continue }
            var c = moved(p, angle: sin(age * 2.2 + Double(i) * 2) * 0.55, scale: 0.8 + 0.5 * chance(i, 54), opacity: fade)
            c.scaleBy(x: 1, y: 0.25 + 0.75 * abs(cos(age * (2.4 + chance(i, 55) * 2) + Double(i))))
            let note = Path(roundedRect: CGRect(x: -44, y: -22, width: 88, height: 44), cornerRadius: 4)
            c.fill(note, with: .color([Color(red: 0.36, green: 0.68, blue: 0.45), Color(red: 0.6, green: 0.42, blue: 0.72), Color(red: 0.85, green: 0.5, blue: 0.3)][i % 3]))
            c.stroke(Path(roundedRect: CGRect(x: -39, y: -17, width: 78, height: 34), cornerRadius: 3), with: .color(.white.opacity(0.6)), lineWidth: 1.5)
            c.fill(circle(.zero, 13), with: .color(.white.opacity(0.35)))
            c.draw(Text("£").font(.system(size: 21, weight: .heavy, design: .rounded)).foregroundStyle(.white), at: .zero)
        }
        place()
    }

    // MARK: Parties

    private func party() {
        dim(Color(red: 0.05, green: 0, blue: 0.15), 0.42 * fade)
        let ball = CGPoint(x: home.x, y: mix(-90, H * 0.27, spring(part(0, 1.6) * 1.6)) - 400 * pow(part(length - 0.6, length), 2))
        var light = context
        light.blendMode = .plusLighter
        for i in 0..<9 {
            let angle = Double(i) / 9 * 2 * .pi + t * 0.55, hue = (Double(i) / 9 + t * 0.08).truncatingRemainder(dividingBy: 1), far = W
            let a = CGPoint(x: ball.x + cos(angle - 0.075) * far, y: ball.y + sin(angle - 0.075) * far), b = CGPoint(x: ball.x + cos(angle + 0.075) * far, y: ball.y + sin(angle + 0.075) * far)
            light.fill(Path { $0.addLines([ball, a, b]); $0.closeSubpath() }, with: .radialGradient(Gradient(colors: [Color(hue: hue, saturation: 0.85, brightness: 1).opacity(0.5 * fade), Color(hue: hue, saturation: 0.85, brightness: 1).opacity(0)]), center: ball, startRadius: 0, endRadius: far * 0.75))
        }
        for i in 0..<60 {  // Spots of light sliding round the room
            let p = CGPoint(x: (chance(i, 61) * W + t * (40 + 60 * chance(i, 62))).truncatingRemainder(dividingBy: W), y: chance(i, 63) * H)
            light.fill(Path(ellipseIn: CGRect(x: p.x - 13, y: p.y - 9, width: 26, height: 18)), with: .color(Color(hue: chance(i, 64), saturation: 0.6, brightness: 1).opacity(0.32 * fade)))
        }
        for i in 0..<170 {
            let age = t - 0.4 - Double(i) * 0.03
            guard age > 0 else { continue }
            let p = CGPoint(x: chance(i, 65) * W + sin(age * 3 + Double(i)) * 24, y: -20 + age * (180 + 160 * chance(i, 66)))
            guard p.y < H + 20 else { continue }
            var c = moved(p, angle: age * 5 * (chance(i, 67) - 0.5), opacity: fade)
            c.scaleBy(x: 1, y: cos(age * 6 + Double(i)))
            c.fill(Path(CGRect(x: -6, y: -4, width: 12, height: 8)), with: .color(Color(hue: chance(i, 68), saturation: 0.8, brightness: 1)))
        }
        context.stroke(Path { $0.move(to: CGPoint(x: ball.x, y: 0)); $0.addLine(to: ball) }, with: .color(Color(white: 0.6)), lineWidth: 2)
        mirrorBall(ball, 68)
        let beat = pow(1 - (t * 2).truncatingRemainder(dividingBy: 1), 3) * fade
        place(CGPoint(x: home.x, y: home.y + 4 * beat), angle: sin(t * .pi * 2) * 0.03 * fade, scale: 1 + 0.07 * beat)
    }

    private func mirrorBall(_ p: CGPoint, _ r: Double) {
        glow(p, r * 2.4, .white, 0.35)
        var c = context
        c.clip(to: circle(p, r))
        c.fill(circle(p, r), with: .radialGradient(Gradient(colors: [Color(white: 0.95), Color(white: 0.35)]), center: CGPoint(x: p.x - r * 0.4, y: p.y - r * 0.4), startRadius: 0, endRadius: r * 1.6))
        let rows = 11
        for row in 0..<rows {
            let up = -1 + (Double(row) + 0.5) * 2 / Double(rows), wide = sqrt(1 - up * up)
            for column in 0..<20 {
                let turn = (Double(column) / 20 * 2 * .pi + t * 0.8).truncatingRemainder(dividingBy: 2 * .pi)
                guard cos(turn) > 0.08 else { continue }
                let x = sin(turn) * wide * r, w = cos(turn) * wide * r * 0.28, shine = chance(row * 20 + column, 71 + Int(t * 3))
                c.fill(Path(CGRect(x: p.x + x - w / 2, y: p.y + up * r - r / Double(rows) * 0.85, width: w, height: r / Double(rows) * 1.7)),
                       with: .color(Color(hue: chance(row * 20 + column, 72), saturation: 0.35, brightness: 0.45 + 0.55 * shine).opacity(0.85)))
            }
        }
    }

    private func newYear() {
        dim(Color(red: 0.01, green: 0.01, blue: 0.08), 0.55 * fade)
        for i in 0..<13 {
            let start = 0.7 + Double(i) * 0.65, up = part(start - 0.6, start)
            let target = CGPoint(x: W * [0.2, 0.78, 0.5, 0.33, 0.68, 0.12, 0.88, 0.42, 0.6, 0.25, 0.75, 0.5, 0.35][i], y: H * (0.2 + 0.3 * chance(i, 81)))
            if up > 0, up < 1 {
                for j in 0..<8 {
                    let x = max(up - Double(j) * 0.02, 0), eased = 1 - (1 - x) * (1 - x)
                    dot(CGPoint(x: mix(W / 2 + (target.x - W / 2) * 0.5, target.x, eased), y: mix(H + 10, target.y, eased)), 3.4 - Double(j) * 0.35, .yellow.opacity(1 - Double(j) / 8))
                }
            }
            firework(at: target, since: start, hue: chance(i, 82), reach: 250 + 150 * chance(i, 83), seed: 100 + i * 5)
        }
        let show = min(spring(part(1.2, 2.6) * 1.4), clamp((length - 0.2 - t) / 0.6))
        if show > 0 {
            let gold = GraphicsContext.Shading.linearGradient(Gradient(colors: [Color(red: 1, green: 0.95, blue: 0.7), Color(red: 1, green: 0.75, blue: 0.2)]), startPoint: CGPoint(x: 0, y: -H * 0.1), endPoint: CGPoint(x: 0, y: H * 0.1))
            func big(_ words: String, _ size: Double, y: Double) {
                let c = moved(CGPoint(x: W / 2, y: y), scale: 0.6 + 0.4 * show, opacity: clamp(show))
                var text = c.resolve(Text(words).font(.system(size: size, weight: .black, design: .rounded)))
                text.shading = gold
                c.draw(text, at: .zero)
            }
            big("Happy New Year", W * 0.062, y: H * 0.6)
            big(String(scene.result.number), W * 0.13, y: H * 0.75)
        }
        place()
    }

    // MARK: Chance

    private func coin() {
        let x = part(0.1, 1.75), centre = CGPoint(x: home.x, y: H * 0.42), heads = scene.result.number == 1
        if t > 0.1 {
            let p = CGPoint(x: home.x, y: mix(home.y, centre.y, x) - sin(x * .pi) * -H * 0.18)
            let turns = heads ? 9.0 : 10.0, turn = cos((1 - (1 - x) * (1 - x)) * turns * .pi + (heads ? .pi : 0)), away = 1 - part(length - 0.25, length)
            glow(p, 190, .yellow, 0.45 * part(1.75, 1.95) * away)
            var c = moved(p, scale: mix(0.3, 1, clamp(x * 2)) * (1 + 0.12 * sin(part(1.75, 2) * .pi)) * away)
            c.scaleBy(x: 1, y: max(abs(turn), 0.06))
            c.fill(circle(CGPoint(x: 0, y: 5), 92), with: .color(Color(red: 0.62, green: 0.42, blue: 0.05)))
            c.fill(circle(.zero, 92), with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.92, blue: 0.5), Color(red: 0.88, green: 0.62, blue: 0.12)]), startPoint: CGPoint(x: -60, y: -92), endPoint: CGPoint(x: 60, y: 92)))
            c.stroke(circle(.zero, 79), with: .color(Color(red: 0.68, green: 0.46, blue: 0.06)), style: StrokeStyle(lineWidth: 3, dash: [3, 5]))
            // It lands with the right side up.
            c.draw(Text((turn >= 0) == (x >= 1 || heads) || x >= 1 ? (heads ? "HEADS" : "TAILS") : (heads ? "TAILS" : "HEADS")).font(.system(size: 33, weight: .black, design: .rounded)).foregroundStyle(Color(red: 0.5, green: 0.32, blue: 0.02)), at: .zero)
        }
        place()
    }

    private func dice() {
        let hits = [0.55, 0.95, 1.25, 1.42], ground = H * 0.45, r = 68.0
        if t > 0.05 {
            var y = ground, spin = 0.0
            if t < hits[0] { let x = part(0.05, hits[0]); y = mix(home.y, ground, x * x); spin = (1 - x) * -7 }
            else {
                for i in 0..<3 where t >= hits[i] && t < hits[i + 1] { let x = part(hits[i], hits[i + 1]); y = ground - 4 * x * (1 - x) * [120, 60, 22][i]; spin = (1 - x) * [3.1, 1.6, 0.5][i] + [1.6, 0.5, 0][i] }
            }
            let face = t < 1.42 ? Int(chance(Int(t / 0.11), 91) * 6) + 1 : scene.result.number, away = 1 - part(length - 0.25, length)
            let p = CGPoint(x: home.x + -150 * sin(part(0.05, 1.42) * .pi), y: y)
            context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: ground + r - 4, width: r * 2, height: 20)), with: .color(.black.opacity(0.28 * part(0.3, 0.55) * away)))
            let c = moved(p, angle: spin, scale: (1 + 0.12 * sin(part(1.42, 1.7) * .pi)) * away * mix(0.25, 1, part(0.05, 0.35)))
            let box = Path(roundedRect: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), cornerRadius: 26)
            c.fill(box, with: .linearGradient(Gradient(colors: [.white, Color(white: 0.8)]), startPoint: CGPoint(x: -r, y: -r), endPoint: CGPoint(x: r, y: r)))
            c.stroke(box, with: .color(Color(white: 0.6)), lineWidth: 2)
            let (a, b) = (-34.0, 34.0)
            let pips: [[(Double, Double)]] = [[(0, 0)], [(a, a), (b, b)], [(a, a), (0, 0), (b, b)], [(a, a), (b, a), (a, b), (b, b)], [(a, a), (b, a), (0, 0), (a, b), (b, b)], [(a, a), (b, a), (a, 0), (b, 0), (a, b), (b, b)]]
            for pip in pips[face - 1] { c.fill(circle(CGPoint(x: pip.0, y: pip.1), 12), with: .color(face == 1 ? .red : Color(white: 0.12))) }
        }
        place()
    }

    private func eightBall() {
        let x = part(0.05, 0.45), r = 165.0, away = 1 - part(length - 0.3, length)
        if t > 0.05 {
            let shake = t > 0.75 && t < 1.75 ? sin((t - 0.75) * 6 * 2 * .pi / 2) * 46 * sin(part(0.75, 1.75) * .pi) : 0
            let p = CGPoint(x: home.x + shake, y: mix(home.y, H * 0.46, x * x) - 26 * sin(part(0.45, 0.75) * .pi))
            let c = moved(p, angle: shake * 0.004, scale: mix(0.2, 1, x) * away)
            c.fill(circle(.zero, r), with: .radialGradient(Gradient(colors: [Color(white: 0.38), Color(white: 0.09), .black]), center: CGPoint(x: -60, y: -75), startRadius: 0, endRadius: r * 1.35))
            let open = smooth(part(1.8, 2.2))
            if open < 1 {
                var front = c; front.opacity = (1 - open) * away
                front.fill(circle(.zero, 74), with: .color(.white))
                front.draw(Text("8").font(.system(size: 104, weight: .black, design: .rounded)).foregroundStyle(.black), at: .zero)
            }
            if open > 0 {
                var window = c; window.opacity = open * away
                window.fill(circle(.zero, 98), with: .radialGradient(Gradient(colors: [Color(red: 0.1, green: 0.12, blue: 0.4), Color(red: 0.02, green: 0.02, blue: 0.12)]), center: .zero, startRadius: 0, endRadius: 98))
                window.stroke(circle(.zero, 98), with: .color(Color(white: 0.3)), lineWidth: 4)
                let rise = smooth(part(2.2, 2.8)); window.opacity = rise * away
                window.scaleBy(x: 0.7 + 0.3 * rise, y: 0.7 + 0.3 * rise)
                window.fill(shape([(-86, -44), (86, -44), (0, 94)]), with: .linearGradient(Gradient(colors: [Color(red: 0.25, green: 0.45, blue: 1), Color(red: 0.1, green: 0.2, blue: 0.75)]), startPoint: CGPoint(x: 0, y: -44), endPoint: CGPoint(x: 0, y: 94)))
let lines = Self.lines(scene.result.words)
                for (i, line) in lines.enumerated() {
                    window.draw(Text(line).font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(.white), at: CGPoint(x: 0, y: -22 + Double(i) * 17 + (lines.count == 1 ? 10 : 0)))
                }
            }
        }
        place()
    }

    /// Splits the answer into lines that get shorter, to fit the triangle.
    private static func lines(_ words: String) -> [String] {
        let room = [12, 10, 8, 6]
        var lines = [""]
        for word in words.uppercased().trimmingCharacters(in: .punctuationCharacters).split(separator: " ") {
            let longer = lines.last!.isEmpty ? String(word) : lines.last! + " " + word
            if lines.last!.isEmpty || longer.count <= room[min(lines.count - 1, 3)] { lines[lines.count - 1] = longer } else { lines.append(String(word)) }
        }
        return lines
    }

    // MARK: Sky

    private func morning() {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [Color(red: 0.35, green: 0.6, blue: 1).opacity(0.18 * fade), Color(red: 1, green: 0.65, blue: 0.35).opacity(0.45 * fade), Color(red: 1, green: 0.45, blue: 0.3).opacity(0.75 * fade)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: H)))
        let sun = CGPoint(x: W / 2, y: mix(H + 170, H * 0.66, smooth(part(0, 2.8))))
        for i in 0..<16 {
            let a = Double(i) / 16 * 2 * .pi + t * 0.12
            context.fill(Path { $0.addLines([sun, CGPoint(x: sun.x + cos(a - 0.09) * W, y: sun.y + sin(a - 0.09) * W), CGPoint(x: sun.x + cos(a + 0.09) * W, y: sun.y + sin(a + 0.09) * W)]); $0.closeSubpath() },
                         with: .radialGradient(Gradient(colors: [.yellow.opacity(0.32 * fade), .yellow.opacity(0)]), center: sun, startRadius: 120, endRadius: W * 0.6))
        }
        glow(sun, 400, Color(red: 1, green: 0.85, blue: 0.4), 0.8 * fade)
        context.fill(circle(sun, 138), with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.98, blue: 0.8).opacity(fade), Color(red: 1, green: 0.8, blue: 0.25).opacity(fade)]), center: sun, startRadius: 0, endRadius: 138))
        for i in 0..<5 {  // Birds
            let p = CGPoint(x: -60 + (t - 0.6 - Double(i) * 0.12) * W * 0.24, y: H * (0.3 + 0.05 * abs(Double(i) - 2))), flap = 7 + 7 * sin(t * 9 + Double(i))
            context.stroke(Path { $0.move(to: CGPoint(x: p.x - 18, y: p.y - flap)); $0.addQuadCurve(to: p, control: CGPoint(x: p.x - 8, y: p.y - flap - 5)); $0.addQuadCurve(to: CGPoint(x: p.x + 18, y: p.y - flap), control: CGPoint(x: p.x + 8, y: p.y - flap - 5)) }, with: .color(.black.opacity(0.65 * fade)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        place()
    }

    private func night() {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [Color(red: 0.02, green: 0.03, blue: 0.16).opacity(0.86 * fade), Color(red: 0.12, green: 0.1, blue: 0.35).opacity(0.7 * fade)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: H)))
        for i in 0..<130 { dot(CGPoint(x: chance(i, 101) * W, y: chance(i, 102) * H * 0.85), 0.9 + 1.9 * chance(i, 103), .white.opacity(fade * (0.35 + 0.65 * abs(sin(t * (0.8 + 2 * chance(i, 104)) + Double(i)))))) }
        let moon = CGPoint(x: W * 0.72, y: mix(H * 1.15, H * 0.32, smooth(part(0, 2.6))))
        glow(moon, 300, Color(red: 0.9, green: 0.92, blue: 1), 0.4 * fade)
        context.fill(circle(moon, 92).subtracting(circle(CGPoint(x: moon.x + 44, y: moon.y - 24), 78)), with: .color(Color(red: 1, green: 0.97, blue: 0.82).opacity(fade)))
        let x = part(2.7, 3.4)
        if x > 0, x < 1 {
            let p = CGPoint(x: mix(W * 0.12, W * 0.5, x), y: mix(H * 0.14, H * 0.4, x)), tail = CGPoint(x: p.x - 170, y: p.y - 105)
            context.stroke(Path { $0.move(to: tail); $0.addLine(to: p) }, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(sin(x * .pi))]), startPoint: tail, endPoint: p), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            glow(p, 14, .white, sin(x * .pi))
        }
        for i in 0..<4 {  // Zzz
            let age = (t - 1.2 - Double(i) * 0.8)
            if age > 0, age < 2 { moved(CGPoint(x: home.x + card.size.width / 2 + 10 + age * 34, y: home.y + 30 - age * 8 + sin(age * 4) * 6), opacity: sin(age / 2 * .pi) * fade).draw(Text("z").font(.system(size: 22 + age * 14, weight: .bold, design: .rounded)).foregroundStyle(.white), at: .zero) }
        }
        place()
    }

    private func hearts() {
        let heart = Path { p in
            p.move(to: CGPoint(x: 0, y: 30))
            p.addCurve(to: CGPoint(x: 0, y: -14), control1: CGPoint(x: -52, y: -4), control2: CGPoint(x: -26, y: -44))
            p.addCurve(to: CGPoint(x: 0, y: 30), control1: CGPoint(x: 26, y: -44), control2: CGPoint(x: 52, y: -4))
        }
        for i in 0..<70 {
            let age = t - Double(i) * 0.036
            guard age > 0 else { continue }
            let p = CGPoint(x: chance(i, 111) * W + sin(age * 2.4 + Double(i)) * 32, y: H + 50 - age * (260 + 210 * chance(i, 112)))
            guard p.y > -50 else { continue }
            let c = moved(p, angle: sin(age * 2 + Double(i)) * 0.25, scale: (0.5 + 1.1 * chance(i, 113)) * min(age * 3, 1), opacity: fade * 0.95)
            c.fill(heart, with: .linearGradient(Gradient(colors: [Color(hue: 0.93 + 0.06 * chance(i, 114), saturation: 0.55, brightness: 1), Color(hue: 0.96, saturation: 0.9, brightness: 0.85)]), startPoint: CGPoint(x: 0, y: -30), endPoint: CGPoint(x: 0, y: 30)))
            c.fill(Path(ellipseIn: CGRect(x: -20, y: -22, width: 10, height: 8)), with: .color(.white.opacity(0.55)))
        }
        place(scale: 1 + 0.05 * pow(abs(sin(t * .pi * 1.2)), 6))
    }

    private func podBay() {
        let centre = CGPoint(x: W / 2, y: H * 0.5)
        dim(.black, 0.5 * fade)
        let eye = min(part(0, 0.3), 1 - part(1.9, 2.2))
        if eye > 0 {
            let c = moved(centre, opacity: eye), pulse = 0.85 + 0.15 * sin(t * 5)
            c.fill(circle(.zero, 118), with: .linearGradient(Gradient(colors: [Color(white: 0.75), Color(white: 0.3)]), startPoint: CGPoint(x: 0, y: -118), endPoint: CGPoint(x: 0, y: 118)))
            c.fill(circle(.zero, 104), with: .color(.black))
            c.fill(circle(.zero, 96), with: .radialGradient(Gradient(colors: [.red.opacity(pulse), Color(red: 0.5, green: 0, blue: 0).opacity(0.7), .black]), center: .zero, startRadius: 0, endRadius: 96))
            c.fill(circle(.zero, 13), with: .radialGradient(Gradient(colors: [.white, .yellow, .orange]), center: .zero, startRadius: 0, endRadius: 13))
        }
        let doors = min(part(1.95, 2.3), clamp((length - t) / 0.5))
        if doors > 0 {
            let w = W * 0.46, h = H * 0.54, frame = CGRect(x: -w / 2, y: -h / 2, width: w, height: h), hatch = Path(roundedRect: frame, cornerRadius: 40)
            let c = moved(centre, opacity: doors), open = smooth(part(2.5, 3.95)) * w / 2
            c.fill(Path(roundedRect: frame.insetBy(dx: -20, dy: -20), cornerRadius: 56), with: .color(Color(white: 0.28)))
            var inside = c
            inside.clip(to: hatch)
            inside.fill(hatch, with: .linearGradient(Gradient(colors: [Color(red: 0.02, green: 0.02, blue: 0.1), Color(red: 0.1, green: 0.05, blue: 0.22)]), startPoint: CGPoint(x: 0, y: -h / 2), endPoint: CGPoint(x: 0, y: h / 2)))
            for i in 0..<90 { inside.fill(circle(CGPoint(x: (chance(i, 121) - 0.5) * w, y: (chance(i, 122) - 0.5) * h), 0.8 + 1.7 * chance(i, 123)), with: .color(.white.opacity(0.9))) }
            var pod = inside  // A little pod drifting out
            let out = part(3.2, 6)
            pod.translateBy(x: sin(t) * 14, y: 10); pod.scaleBy(x: 1.35 - out * 0.7, y: 1.35 - out * 0.7)
            pod.fill(circle(.zero, 70), with: .radialGradient(Gradient(colors: [.white, Color(white: 0.55)]), center: CGPoint(x: -25, y: -30), startRadius: 0, endRadius: 110))
            pod.fill(Path(ellipseIn: CGRect(x: -34, y: -30, width: 68, height: 42)), with: .color(Color(red: 0.1, green: 0.15, blue: 0.25)))
            for x in [-1.0, 1] { pod.fill(circle(CGPoint(x: x * 34, y: 38), 9), with: .color(.yellow)) }
            for side in [-1.0, 1] {
                var door = inside
                door.translateBy(x: side * open, y: 0)
                let panel = CGRect(x: side < 0 ? -w / 2 : 0, y: -h / 2, width: w / 2, height: h)
                door.fill(Path(panel), with: .linearGradient(Gradient(colors: [Color(white: side < 0 ? 0.62 : 0.72), Color(white: side < 0 ? 0.72 : 0.6)]), startPoint: CGPoint(x: panel.minX, y: 0), endPoint: CGPoint(x: panel.maxX, y: 0)))
                for i in 1..<5 { door.fill(Path(CGRect(x: panel.minX, y: -h / 2 + Double(i) * h / 5, width: w / 2, height: 3)), with: .color(Color(white: 0.45))) }
                for i in 0..<14 { door.fill(shape([(0, -h / 2 + Double(i) * h / 14), (side * 22, -h / 2 + Double(i) * h / 14), (side * 22, -h / 2 + (Double(i) + 0.5) * h / 14), (0, -h / 2 + (Double(i) + 0.5) * h / 14)]), with: .color(i % 2 == 0 ? .yellow : .black)) }
            }
        }
        place()
    }
}
