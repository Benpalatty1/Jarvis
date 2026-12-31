import JarvisCore
import SwiftUI

/// The second batch of animations, and the ones made up on the spot.
extension Painter {
    // MARK: Spooky

    func zombies() {
        let green = Color(red: 0.35, green: 0.9, blue: 0.4)
        dim(Color(red: 0.02, green: 0.06, blue: 0.08), 0.62 * fade)
        glow(CGPoint(x: W * 0.82, y: H * 0.2), 330, green, 0.35 * fade)
        dot(CGPoint(x: W * 0.82, y: H * 0.2), 62, Color(red: 0.85, green: 1, blue: 0.8).opacity(0.95 * fade))
        for (x, y, r) in [(-18.0, -12.0, 13.0), (22, 16, 9), (6, -30, 6)] { dot(CGPoint(x: W * 0.82 + x, y: H * 0.2 + y), r, .black.opacity(0.1 * fade)) }
        fog(green, H, 0.5)
        let places = [0.08, 0.3, 0.52, 0.74, 0.94, 0.19, 0.42, 0.63, 0.86, 0.05, 0.35, 0.68]
        for (i, x) in places.enumerated() {
            let row = i / 5, tall = 210 + Double(row) * 95 + chance(i, 201) * 40, start = 0.5 + chance(i, 202) * 1.8
            let up = smooth(part(start, start + 1.1)) * (1 - smooth(part(5.6 + chance(i, 203) * 0.4, 6.7)))
            guard up > 0 else { continue }
            let step = t * 3 + Double(i) * 1.7, facing = x < 0.5 ? 1.0 : -1
            zombie(CGPoint(x: x * W + facing * max(t - start, 0) * 22 + sin(step) * 7, y: H + 24 + tall * (1 - up) * 1.15 - abs(sin(step)) * 7), tall, facing: facing, step: step, i)
        }
        fog(green, H + 30, 0.35)
        let fear = part(1.4, 2.2) * (1 - part(5.4, 5.8)) * 3.5
        place(CGPoint(x: home.x + sin(t * 60) * fear, y: home.y))
    }

    private func fog(_ colour: Color, _ y: Double, _ strength: Double) {
        for i in 0..<11 { glow(CGPoint(x: (Double(i) / 10) * W + sin(t * 0.7 + Double(i) * 2) * 70, y: y + chance(i, 205) * 40), 230 + chance(i, 206) * 90, colour, strength * 0.55 * fade) }
    }

    /// `p` is between its feet.
    private func zombie(_ p: CGPoint, _ tall: Double, facing: Double, step: Double, _ i: Int) {
        var c = moved(p, angle: sin(step) * 0.07, scale: tall / 200)
        c.scaleBy(x: facing, y: 1)
        let skin = Color(hue: 0.27 + chance(i, 210) * 0.08, saturation: 0.45, brightness: 0.68 + chance(i, 211) * 0.12), shade = Color(red: 0.2, green: 0.35, blue: 0.2)
        let shirt = [Color(red: 0.55, green: 0.24, blue: 0.24), Color(red: 0.25, green: 0.36, blue: 0.55), Color(red: 0.5, green: 0.45, blue: 0.32), Color(red: 0.42, green: 0.3, blue: 0.5)][i % 4]
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ colour: Color, turn: Double = 0) {
            var d = c; d.translateBy(x: x, y: y); d.rotate(by: .radians(turn))
            d.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerRadius: r), with: .color(colour))
        }
        let swing = sin(step) * 0.16
        box(-22, -72, 19, 72, 6, Color(red: 0.2, green: 0.21, blue: 0.28), turn: swing); box(3, -72, 19, 72, 6, Color(red: 0.24, green: 0.25, blue: 0.33), turn: -swing)
        box(10, -122 + sin(step + 1) * 6, 72, 15, 7, shade, turn: -0.12)  // The far arm
        c.fill(shape([(-28, -132), (28, -132), (30, -62), (20, -70), (12, -58), (2, -68), (-8, -57), (-18, -68), (-30, -60)]), with: .color(shirt))
        box(-13, -112, 15, 11, 3, skin)  // A hole in the shirt
        box(-9, -146, 18, 18, 4, shade)
        var head = c
        head.translateBy(x: 2, y: -140); head.rotate(by: .radians(sin(step * 0.8) * 0.13 + 0.08))
        head.fill(Path(roundedRect: CGRect(x: -27, y: -54, width: 54, height: 58), cornerRadius: 19), with: .color(skin))
        head.fill(shape([(-27, -36), (-29, -52), (-15, -62), (-8, -55), (2, -64), (10, -56), (22, -59), (27, -40), (14, -47), (4, -42), (-8, -48), (-18, -40)]), with: .color(Color(white: 0.13)))
        for (x, r) in [(-6.0, 7.5), (14, 9.5)] {
            head.fill(circle(CGPoint(x: x, y: -29), r + 2.5), with: .color(shade)); head.fill(circle(CGPoint(x: x, y: -29), r), with: .color(Color(red: 1, green: 0.98, blue: 0.75)))
            head.fill(circle(CGPoint(x: x + 2 + sin(step) * 1.5, y: -28), 2.4), with: .color(.black))
        }
        let gape = 7 + 5 * abs(sin(step * 1.3))
        head.fill(Path(roundedRect: CGRect(x: -7, y: -15, width: 25, height: gape), cornerRadius: 4), with: .color(Color(red: 0.22, green: 0.05, blue: 0.08)))
        for x in [-3.0, 6, 12] { head.fill(Path(CGRect(x: x, y: -15, width: 4, height: 4.5)), with: .color(Color(red: 0.95, green: 0.93, blue: 0.75))) }
        let reach = -126 + sin(step) * 7
        box(-4, reach, 34, 18, 7, shirt, turn: 0.05); box(26, reach + 3, 56, 15, 7, skin, turn: 0.05)
        for y in [0.0, 5, 10] { box(80, reach + 4 + y, 14, 4.5, 2, skin, turn: 0.35) }
    }

    func ghosts() {
        dim(Color(red: 0.05, green: 0.04, blue: 0.16), 0.6 * fade)
        for i in 0..<11 {
            let born = 0.15 + Double(i) * 0.24, age = t - born
            guard age > 0 else { continue }
            let far = clamp(age / 3.6), x = W * (0.07 + 0.86 * chance(i, 220)), scale = 0.65 + chance(i, 221) * 0.9
            let p = CGPoint(x: x + sin(age * 1.8 + Double(i)) * 55, y: mix(H + 130, -150, far))
            var c = moved(p, angle: sin(age * 1.8 + Double(i)) * 0.12, scale: scale, opacity: 0.85 * fade)
            glow(p, 150 * scale, Color(red: 0.7, green: 0.8, blue: 1), 0.3 * fade)
            if i % 2 == 0 { c.scaleBy(x: -1, y: 1) }
            let sheet = Path { path in
                path.move(to: CGPoint(x: -52, y: 62))
                path.addLine(to: CGPoint(x: -52, y: -8))
                path.addCurve(to: CGPoint(x: 52, y: -8), control1: CGPoint(x: -52, y: -82), control2: CGPoint(x: 52, y: -82))
                path.addLine(to: CGPoint(x: 52, y: 62))
                for j in 0..<4 {
                    let from = 52 - Double(j) * 26, wave = 15 + 7 * sin(age * 7 + Double(j))
                    path.addQuadCurve(to: CGPoint(x: from - 26, y: 62), control: CGPoint(x: from - 13, y: j % 2 == 0 ? 62 + wave : 62 - wave))
                }
                path.closeSubpath()
            }
            c.fill(sheet, with: .linearGradient(Gradient(colors: [.white, Color(red: 0.7, green: 0.76, blue: 0.95).opacity(0.75)]), startPoint: CGPoint(x: 0, y: -65), endPoint: CGPoint(x: 0, y: 70)))
            for x in [-17.0, 15] { c.fill(Path(ellipseIn: CGRect(x: x - 7, y: -28, width: 14, height: 20)), with: .color(Color(white: 0.12))) }
            c.fill(Path(ellipseIn: CGRect(x: -10, y: 0, width: 19, height: 14 + 9 * abs(sin(age * 3)))), with: .color(Color(white: 0.12)))
        }
        place(CGPoint(x: home.x + sin(t * 65) * 3 * (1 - part(0.2, 1.2)), y: home.y + 40 * sin(part(0.15, 0.6) * .pi)))
    }

    // MARK: Weather and space

    func matrix() {
        dim(.black, 0.88 * fade)
        let letters = "アイウエオカキクケコサシスセソタチツテトナニ0123789Z".map { String($0) }
        func ready(_ colour: Color) -> [GraphicsContext.ResolvedText] { letters.map { context.resolve(Text($0).font(.system(size: 22, weight: .semibold, design: .monospaced)).foregroundStyle(colour)) } }
        let bright = ready(Color(red: 0.8, green: 1, blue: 0.85)), green = ready(Color(red: 0.1, green: 0.9, blue: 0.35))
        let columns = Int(W / 28)
        for x in 0..<columns {
            let speed = 13 + chance(x, 230) * 15, head = Int(t * speed - chance(x, 231) * 26), rows = Int(H / 26)
            for back in 0..<17 {
                let row = head - back - (head > rows + 17 ? (rows + 20) * (head / (rows + 20)) : 0)
                guard row >= 0, row <= rows else { continue }
                var c = context
                c.opacity = fade * (back == 0 ? 1 : 0.95 * (1 - Double(back) / 17))
                let pick = Int(chance(x * 60 + row, 232 + (back < 3 ? Int(t * 8) : 0)) * Double(letters.count))
                c.draw((back == 0 ? bright : green)[pick], at: CGPoint(x: Double(x) * 28 + 14, y: Double(row) * 26 + 13))
            }
        }
        let bend = sin(part(3, 4.6) * .pi)
        place(angle: sin(t * 7) * 0.12 * bend, scale: 1 + 0.12 * bend)
    }

    func snow() {
        dim(Color(red: 0.25, green: 0.4, blue: 0.65), 0.3 * fade)
        let melt = 1 - smooth(part(6.2, 7.3)), deep = 78 * smooth(part(0.6, 4.5)) * melt
        for i in 0..<330 {
            let near = 0.4 + chance(i, 240), speed = 150 + near * 170, from = -chance(i, 241) * H * 1.6
            let y = (from + t * speed), x = chance(i, 242) * W + sin(t * (0.8 + near) + Double(i)) * 26
            if y > -10, y < H - deep * 0.6 { dot(CGPoint(x: x, y: y), 1.8 + near * 3.2, .white.opacity(0.9 * fade)) }
        }
        func hill(_ x: Double) -> Double { H - deep - sin(x / W * 7 + 1) * 13 * (deep / 78) - sin(x / W * 17) * 5 * (deep / 78) }
        if deep > 0 {
            let ground = Path { path in
                path.move(to: CGPoint(x: 0, y: H + 5))
                for x in stride(from: 0, through: W + 20, by: 20) { path.addLine(to: CGPoint(x: x, y: hill(x))) }
                path.addLine(to: CGPoint(x: W + 20, y: H + 5))
            }
            context.fill(ground, with: .linearGradient(Gradient(colors: [.white, Color(red: 0.8, green: 0.88, blue: 1)]), startPoint: CGPoint(x: 0, y: H - 90), endPoint: CGPoint(x: 0, y: H)))
        }
        // A snowman, one ball at a time
        let foot = CGPoint(x: W * 0.72, y: hill(W * 0.72) + 14 + (1 - melt) * 330)
        func ball(_ start: Double, _ up: Double, _ r: Double) -> CGPoint? {
            guard t > start - 0.35 else { return nil }
            let p = CGPoint(x: foot.x, y: mix(-90, foot.y - up, pow(part(start - 0.35, start), 2)) - 14 * sin(part(start, start + 0.3) * .pi))
            context.fill(circle(p, r), with: .radialGradient(Gradient(colors: [.white, Color(red: 0.76, green: 0.84, blue: 0.96)]), center: CGPoint(x: p.x - r * 0.35, y: p.y - r * 0.4), startRadius: 0, endRadius: r * 1.5))
            return p
        }
        _ = ball(3.1, 62, 68)
        if let middle = ball(3.6, 158, 50), t > 4.3 {
            for side in [-1.0, 1] { context.stroke(Path { $0.move(to: CGPoint(x: middle.x + side * 44, y: middle.y)); $0.addLine(to: CGPoint(x: middle.x + side * 108, y: middle.y - 38 - 14 * sin(t * 9) * (side > 0 ? 1 : 0))) }, with: .color(.brown), style: StrokeStyle(lineWidth: 6, lineCap: .round)) }
            for y in [-18.0, 4, 26] { dot(CGPoint(x: middle.x, y: middle.y + y), 4.5, .black) }
        }
        if let top = ball(4.1, 232, 36), t > 4.3 {
            for x in [-12.0, 12] { dot(CGPoint(x: top.x + x, y: top.y - 8), 4.5, .black) }
            context.fill(shape([(top.x - 3, top.y - 2), (top.x + 36, top.y + 6), (top.x - 3, top.y + 9)]), with: .color(.orange))
            context.fill(Path(CGRect(x: top.x - 40, y: top.y - 36, width: 80, height: 8)), with: .color(Color(white: 0.12)))
            context.fill(Path(CGRect(x: top.x - 25, y: top.y - 82, width: 50, height: 48)), with: .color(Color(white: 0.12)))
            context.fill(Path(CGRect(x: top.x - 25, y: top.y - 48, width: 50, height: 9)), with: .color(.red))
        }
        place()
        for i in 0..<30 { dot(CGPoint(x: home.x + (Double(i) / 29 - 0.5) * (card.size.width - 34), y: home.y - card.size.height / 2 + 13 - 2 * chance(i, 245)), (4 + 6 * chance(i, 246)) * smooth(part(1, 4)) * melt, .white) }
    }

    func storm() {
        dim(Color(red: 0.03, green: 0.05, blue: 0.12), 0.68 * fade)
        rain(170)
        for i in 0..<34 {
            let p = CGPoint(x: (Double(i) / 33) * W + sin(t * 0.6 + Double(i)) * 24, y: chance(i, 250) * 70 - 30 + (1 - fade) * -120)
            dot(p, 74 + chance(i, 251) * 50, Color(white: 0.13 + 0.12 * chance(i, 252)).opacity(0.85))
        }
        var shake = 0.0
        for (n, start) in [1.2, 2.6, 4.0].enumerated() {
            let age = t - start
            guard age > 0, age < 0.75 else { continue }
            let left = 1 - age / 0.75
            shake = 7 * left
            dim(Color(red: 0.75, green: 0.82, blue: 1), 0.32 * left * left)  // One soft flash each time, well apart.
            bolt(from: CGPoint(x: W * [0.27, 0.74, 0.5][n], y: 40), seed: n, left)
        }
        place(CGPoint(x: home.x + sin(t * 80) * shake, y: home.y + cos(t * 70) * shake * 0.5))
    }

    private func bolt(from top: CGPoint, seed: Int, _ strength: Double) {
        var points = [top]
        while let last = points.last, last.y < H { points.append(CGPoint(x: last.x + (chance(points.count, 260 + seed) - 0.5) * 130, y: last.y + 34 + 38 * chance(points.count, 270 + seed))) }
        func draw(_ points: [CGPoint], _ width: Double) {
            let path = Path { $0.addLines(points) }
            context.stroke(path, with: .color(Color(red: 0.55, green: 0.65, blue: 1).opacity(0.35 * strength)), style: StrokeStyle(lineWidth: width * 5, lineJoin: .round))
            context.stroke(path, with: .color(.white.opacity(strength)), style: StrokeStyle(lineWidth: width, lineJoin: .round))
        }
        draw(points, 6)
        for start in [3, 6, 9] where start < points.count {
            var branch = [points[start]]
            let side = start % 2 == 0 ? 1.0 : -1
            for j in 0..<5 { branch.append(CGPoint(x: branch[j].x + side * (20 + 42 * chance(j + start, 280 + seed)), y: branch[j].y + 22 + 24 * chance(j, 290 + seed))) }
            draw(branch, 2.5)
        }
        glow(points.last!, 190, Color(red: 0.7, green: 0.8, blue: 1), strength)
    }

    private func rain(_ drops: Int) {
        for i in 0..<drops {
            let y = (chance(i, 253) * H + t * (900 + 500 * chance(i, 254))).truncatingRemainder(dividingBy: H + 60) - 40, x = chance(i, 255) * (W + 100)
            context.stroke(Path { $0.move(to: CGPoint(x: x, y: y)); $0.addLine(to: CGPoint(x: x - 6, y: y + 30)) }, with: .color(Color(red: 0.7, green: 0.8, blue: 1).opacity(0.4 * fade)), lineWidth: 1.6)
        }
    }

    func blackHole() {
        let centre = CGPoint(x: W / 2, y: H * 0.5), open = spring(part(0.2, 1.6)) * (1 - pow(part(3.7, 4.2), 2)), r = 92 * open
        dim(Color(red: 0.03, green: 0.01, blue: 0.1), 0.72 * fade)
        if t < 4.2 { stars(120, pullingTo: centre, by: part(1, 4.2)) }
        if open > 0 {
            glow(centre, r * 3.6, Color(red: 1, green: 0.5, blue: 0.15), 0.55)
            for i in 0..<420 {
                let lap = (chance(i, 300) + t * (0.16 + 0.2 * chance(i, 301))).truncatingRemainder(dividingBy: 1), far = r * (3.3 - 2.25 * lap), a = chance(i, 302) * 2 * .pi + 9 * lap * lap + t * 1.6
                let p = CGPoint(x: centre.x + cos(a) * far, y: centre.y + sin(a) * far * 0.36)
                if sin(a) < 0 { dot(p, 1.4 + 2.6 * chance(i, 303), Color(hue: 0.03 + 0.1 * lap, saturation: 0.9 - 0.6 * lap, brightness: 1).opacity(0.85 * min(lap * 5, 1))) }
            }
            dot(centre, r, .black)
            context.stroke(circle(centre, r * 1.03), with: .color(Color(red: 1, green: 0.85, blue: 0.6).opacity(0.9)), lineWidth: 4)
            for i in 0..<420 {
                let lap = (chance(i, 300) + t * (0.16 + 0.2 * chance(i, 301))).truncatingRemainder(dividingBy: 1), far = r * (3.3 - 2.25 * lap), a = chance(i, 302) * 2 * .pi + 9 * lap * lap + t * 1.6
                let p = CGPoint(x: centre.x + cos(a) * far, y: centre.y + sin(a) * far * 0.36)
                if sin(a) >= 0 { dot(p, 1.6 + 3 * chance(i, 303), Color(hue: 0.03 + 0.1 * lap, saturation: 0.9 - 0.6 * lap, brightness: 1).opacity(0.9 * min(lap * 5, 1))) }
            }
        }
        let fall = part(1.4, 3.5)
        if fall < 1 {
            let pull = fall * fall, a = -Double.pi / 2 + pull * 10, far = (centre.y - home.y) * (1 - pull)
            place(CGPoint(x: mix(home.x, centre.x, pull) + cos(a) * far, y: centre.y + sin(a) * far), angle: pull * 13, scale: 1 - 0.96 * pull)
        }
        if t > 4.2 { glow(centre, 900 * part(4.2, 4.5), .white, 0.7 * (1 - part(4.2, 4.8))) }
        if t > 4.8 { place(CGPoint(x: home.x, y: mix(-60, home.y, spring(t - 4.8)))) }
    }

    private func stars(_ count: Int, pullingTo centre: CGPoint? = nil, by pull: Double = 0) {
        for i in 0..<count {
            let p = CGPoint(x: chance(i, 310) * W, y: chance(i, 311) * H), c = centre ?? p
            dot(CGPoint(x: mix(p.x, c.x, pull * pull), y: mix(p.y, c.y, pull * pull)), 0.8 + 1.8 * chance(i, 312), .white.opacity((0.5 + 0.5 * sin(t * 2 + Double(i))) * fade))
        }
    }

    // MARK: Showing off

    func confetti() {
        for burst in 0..<3 {
            let age = t - Double(burst) * 0.6
            guard age > 0 else { continue }
            for side in [0.0, 1] {
                let corner = CGPoint(x: side * W, y: H + 10)
                glow(corner, 260, .yellow, 0.7 * (1 - clamp(age / 0.25)))
                for i in 0..<110 {
                    let k = i + burst * 200 + Int(side) * 1000, a = (0.24 + 0.24 * chance(k, 320)) * .pi, speed = H * (0.75 + 1.05 * chance(k, 321)), slow = (1 - exp(-1.7 * age)) / 1.7
                    let p = CGPoint(x: corner.x + (side == 0 ? 1 : -1) * cos(a) * speed * 1.5 * slow + sin(age * 4 + Double(k)) * 12, y: corner.y - sin(a) * speed * 1.75 * slow + 170 * age * age * 0.6)
                    guard p.y < H + 20 else { continue }
                    var c = moved(p, angle: age * 5 * (chance(k, 322) - 0.5) * 2, opacity: fade == 0 ? 0 : clamp((length - t) / 0.6))
                    c.scaleBy(x: 1, y: cos(age * (5 + 6 * chance(k, 323)) + Double(k)))
                    let paint = Color(hue: chance(k, 324), saturation: 0.8, brightness: 1)
                    if k % 5 == 0 { c.fill(circle(.zero, 6), with: .color(paint)) } else { c.fill(Path(CGRect(x: -7, y: -4.5, width: 14, height: 9)), with: .color(paint)) }
                }
            }
        }
        let jump = abs(sin(min(t, 3) * 2 * .pi)) * (1 - part(2.4, 3))
        place(CGPoint(x: home.x, y: home.y + 12 * jump), scale: 1 + 0.12 * jump)
    }

    func mic() {
        dim(.black, 0.7 * fade)
        let floor = H * 0.8, spot = CGPoint(x: home.x, y: floor + 16)
        context.fill(shape([(home.x - 34, -10), (home.x + 34, -10), (home.x + 215, floor + 16), (home.x - 215, floor + 16)]), with: .linearGradient(Gradient(colors: [.white.opacity(0.42 * fade), .white.opacity(0.1 * fade)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: floor)))
        context.fill(Path(ellipseIn: CGRect(x: spot.x - 215, y: spot.y - 32, width: 430, height: 64)), with: .color(.white.opacity(0.32 * fade)))
        if t > 0.35 {
            let drop = t - 0.35, land = 0.7
            var y = floor, angle = 1.45, x = home.x
            if drop < land { let d = drop / land; y = mix(home.y + 30, floor, d * d); angle = d * 1.2 }
            else {
                for (from, long, high) in [(land, 0.55, 95.0), (1.25, 0.3, 28)] where drop > from && drop < from + long { let b = (drop - from) / long; y = floor - 4 * high * b * (1 - b); angle = 1.45 + (high > 50 ? b * 2 * .pi : 0) }
                x += min(drop - land, 0.85) * 46
            }
            let c = moved(CGPoint(x: x, y: y), angle: angle, scale: 1.5, opacity: clamp((length - t) / 0.4))
            c.fill(shape([(-9, -10), (9, -10), (6, 62), (-6, 62)]), with: .linearGradient(Gradient(colors: [Color(white: 0.4), Color(white: 0.12)]), startPoint: CGPoint(x: -9, y: 0), endPoint: CGPoint(x: 9, y: 0)))
            c.fill(Path(roundedRect: CGRect(x: -13, y: -16, width: 26, height: 9), cornerRadius: 3), with: .color(Color(white: 0.6)))
            c.fill(circle(CGPoint(x: 0, y: -30), 19), with: .radialGradient(Gradient(colors: [Color(white: 0.95), Color(white: 0.35)]), center: CGPoint(x: -6, y: -37), startRadius: 0, endRadius: 30))
            for i in -2...2 { c.stroke(Path { $0.move(to: CGPoint(x: Double(i) * 7, y: -46 + abs(Double(i)) * 3)); $0.addLine(to: CGPoint(x: Double(i) * 7, y: -14 - abs(Double(i)) * 3)) }, with: .color(.black.opacity(0.3)), lineWidth: 1.2) }
            if drop > land { context.stroke(Path(ellipseIn: CGRect(x: home.x - 260 * part(1.05, 1.6), y: floor - 40 * part(1.05, 1.6) + 16, width: 520 * part(1.05, 1.6), height: 80 * part(1.05, 1.6))), with: .color(.white.opacity(0.6 * (1 - part(1.05, 1.6)))), lineWidth: 4) }
        }
        place()
    }

    func slime() {
        let slide = pow(part(4.1, 5.5), 2) * H * 1.35, columns = 26, wide = W / Double(columns - 1)
        func low(_ i: Int) -> Double {
            let start = chance(i, 330) * 1, far = 0.2 + 0.62 * chance(i, 331) + (i % 3 == 0 ? 0.14 : 0)
            return H * far * (1 - exp(-1.1 * max(t - start, 0))) + 6 * sin(t * 2 + Double(i))
        }
        let goo = Path { path in
            path.move(to: CGPoint(x: -40, y: -60 + slide * 0.9))
            path.addLine(to: CGPoint(x: -40, y: low(0) + slide))
            for i in 0..<columns {
                let x = Double(i) * wide, y = low(i) + slide, dip = y * 0.52 + slide * 0.48
                path.addCurve(to: CGPoint(x: x + wide * 0.5, y: dip), control1: CGPoint(x: x + wide * 0.12, y: y + 34), control2: CGPoint(x: x + wide * 0.3, y: dip))
                if i < columns - 1 { path.addCurve(to: CGPoint(x: x + wide, y: low(i + 1) + slide), control1: CGPoint(x: x + wide * 0.7, y: dip), control2: CGPoint(x: x + wide * 0.88, y: low(i + 1) + slide + 34)) }
            }
            path.addLine(to: CGPoint(x: W + 40, y: -60 + slide * 0.9))
            path.closeSubpath()
        }
        place()
        context.fill(goo, with: .linearGradient(Gradient(colors: [Color(red: 0.55, green: 0.95, blue: 0.2).opacity(0.95), Color(red: 0.2, green: 0.68, blue: 0.12).opacity(0.93)]), startPoint: CGPoint(x: 0, y: slide), endPoint: CGPoint(x: 0, y: H * 0.8 + slide)))
        context.stroke(goo, with: .color(Color(red: 0.12, green: 0.45, blue: 0.08).opacity(0.8)), lineWidth: 4)
        for i in 0..<columns { let y = low(i) + slide; context.fill(Path(ellipseIn: CGRect(x: Double(i) * wide - 9, y: y - 42, width: 8, height: 30)), with: .color(.white.opacity(0.6))) }
        for i in 0..<16 { let y = chance(i, 335) * H * 0.3 + slide; if t > 1 { context.stroke(circle(CGPoint(x: chance(i, 336) * W, y: y), 5 + 9 * chance(i, 337) * abs(sin(t * 1.5 + Double(i)))), with: .color(.white.opacity(0.45)), lineWidth: 2) } }
        place(opacity: t < 4.6 ? 0.55 : mix(0.55, 1, part(4.6, 5)))
    }

    func crack() {
        let hit = CGPoint(x: W * 0.52, y: H * 0.46), mend = 1 - part(3.4, 4), grow = 1 - exp(-16 * max(t - 0.5, 0))
        if t < 0.5 { let x = pow(part(0.12, 0.5), 2.4); place(CGPoint(x: mix(home.x, hit.x, x), y: mix(home.y, hit.y, x) - 40 * sin(x * .pi)), angle: -0.5 * sin(part(0, 0.5) * .pi), scale: 1 + 0.7 * x); return }
        let arms = 17
        func point(_ arm: Int, _ ring: Int) -> CGPoint {
            let a = (Double(arm % arms) + 0.7 * (chance(arm % arms, 340) - 0.5)) / Double(arms) * 2 * .pi + (chance((arm % arms) * 10 + ring, 341) - 0.5) * 0.16
            let far = pow(Double(ring) / 6, 1.55) * W * 0.62 * (0.75 + 0.5 * chance(arm % arms, 342)) * grow
            return CGPoint(x: hit.x + cos(a) * far, y: hit.y + sin(a) * far)
        }
        if mend > 0 {
            let lines = Path { path in
                for arm in 0..<arms {
                    path.move(to: hit)
                    for ring in 1...6 { path.addLine(to: point(arm, ring)) }
                    for ring in 1...4 where chance(arm * 7 + ring, 343) > 0.28 { path.move(to: point(arm, ring)); path.addLine(to: point(arm + 1, ring)) }
                }
            }
            for arm in 0..<arms { for ring in 0..<4 where chance(arm * 5 + ring, 344) > 0.6 { context.fill(Path { $0.addLines([point(arm, ring), point(arm + 1, ring), point(arm + 1, ring + 1), point(arm, ring + 1)]); $0.closeSubpath() }, with: .color((arm % 2 == 0 ? Color.white : .black).opacity(0.13 * mend))) } }
            context.translateCrack(lines, mend)
            glow(hit, 240, .white, 0.8 * (1 - part(0.5, 0.8)))
        }
        for i in 0..<34 {
            let age = t - 0.5, vx = (chance(i, 345) - 0.5) * 900, vy = -120 - 480 * chance(i, 346), p = CGPoint(x: hit.x + vx * age, y: hit.y + vy * age + 850 * age * age)
            if p.y < H + 20 { let s = 5 + 11 * chance(i, 347); moved(p, angle: age * 9 * (chance(i, 348) - 0.5)).fill(shape([(-s, s * 0.6), (s * 0.2, -s), (s, s * 0.7)]), with: .color(.white.opacity(0.75))) }
        }
        let back = smooth(part(0.62, 1.1))
        place(CGPoint(x: mix(hit.x, home.x, back), y: mix(hit.y, home.y, back)), angle: 0.25 * (1 - back), scale: mix(1.7, 1, back))
    }

    // MARK: Made up on the spot

    func fresh(_ scene: Fresh) {
        sky(scene.sky)
        // Drawn big once, then shrunk, so they stay sharp.
        let faces = scene.cast.map { context.resolve(Text($0).font(.system(size: 130))) }, k = scene.seed % 997
        func draw(_ i: Int, _ p: CGPoint, _ big: Double, angle: Double = 0, flip: Bool = false, opacity: Double = 1, exactly: Bool = false) {
            guard big > 2, opacity > 0 else { return }
            var c = moved(p, angle: angle, scale: big / 118, opacity: opacity)
            if flip { c.scaleBy(x: -1, y: 1) }
            // The main character turns up more than anyone else.
            let extras = faces.count - 1, who = extras == 0 ? 0 : extras == 1 ? (i % 3 == 2 ? 1 : 0) : (i % 2 == 0 ? 0 : 1 + i / 2 % extras)
            c.draw(faces[exactly ? i % faces.count : who], at: .zero)
        }
        let out = 1 - smooth(part(length - 0.8, length))
        var bounce = 0.0
        switch scene.move {
        case .rise:
            for i in 0..<13 {
                let start = 0.2 + chance(i, k) * 1.3, big = 130 + 120 * chance(i, k + 1), up = spring(part(start, start + 1.4) * 1.3) * out
                draw(i, CGPoint(x: (Double(i) * 5).truncatingRemainder(dividingBy: 13) / 12 * W * 0.92 + W * 0.04, y: H + big * 0.7 - up * big * 1.12 + sin(t * 4 + Double(i)) * 9), big, angle: sin(t * 3.4 + Double(i)) * 0.16)
            }
        case .march:
            for i in 0..<13 {
                let big = 105 + 75 * chance(i, k), row = Double(i % 3), speed = W / (3 + 0.5 * chance(i, k + 1)), x = W + 120 + Double(i) * W * 0.09 - t * speed * 1.12
                draw(i, CGPoint(x: x, y: H * (0.6 + 0.15 * row) - abs(sin(t * 7 + Double(i))) * 34), big, angle: sin(t * 7 + Double(i)) * 0.13)
            }
        case .rain:
            for i in 0..<64 {
                let y = -100 + (t - chance(i, k) * 3.1) * (H / 2) * (0.8 + 0.5 * chance(i, k + 1))
                if y > -100 { draw(i, CGPoint(x: chance(i, k + 2) * W, y: y), 48 + 66 * chance(i, k + 3), angle: t * 2.4 * (chance(i, k + 4) - 0.5) * 2) }
            }
        case .fly:
            for i in 0..<13 {
                let x = part(0.15 + chance(i, k) * 2, 2.9 + chance(i, k) * 2.2), wave = sin(x * 8 + Double(i))
                if x > 0, x < 1 { draw(i, CGPoint(x: mix(W + 130, -130, x), y: H * (0.17 + 0.6 * chance(i, k + 1)) + wave * 75), 95 + 95 * chance(i, k + 2), angle: cos(x * 8 + Double(i)) * 0.25) }
            }
        case .pop:
            for i in 0..<26 {
                let start = 0.15 + Double(i) * 0.15, big = 90 + 115 * chance(i, k + 2)
                draw(i, CGPoint(x: W * (0.06 + 0.88 * chance(i, k)), y: H * (0.2 + 0.7 * chance(i, k + 1))), big * spring(part(start, start + 1.1) * 1.1) * (1 - pow(part(start + 1.2, start + 1.5), 2)), angle: sin(t * 8 + Double(i)) * 0.15)
            }
        case .burst:
            for i in 0..<84 {
                let age = t - 0.25 - Double(i / 14) * 0.65
                guard age > 0 else { continue }
                if i % 14 == 0 { glow(home, 260, .yellow, 0.6 * (1 - clamp(age / 0.3))); bounce = max(bounce, 1 - clamp(age / 0.35)) }
                draw(i, CGPoint(x: home.x + (chance(i, k) - 0.5) * 1500 * age, y: home.y + (60 - 330 * chance(i, k + 1)) * age + 420 * age * age), (60 + 70 * chance(i, k + 2)) * clamp(age / 0.2), angle: age * 5 * (chance(i, k + 3) - 0.5))
            }
        case .swarm:
            for i in 0..<30 {
                let far = (0.1 + 0.34 * chance(i, k)) * spring(part(Double(i) * 0.03, 1.5 + Double(i) * 0.03)) * (1 + 2.6 * pow(part(4.3, 5.4), 2)), a = chance(i, k + 1) * 2 * .pi + t * (1.4 + 1.3 * chance(i, k + 2))
                draw(i, CGPoint(x: W / 2 + cos(a) * far * W, y: H * 0.53 + sin(a) * far * H * 1.1 + sin(t * 6 + Double(i)) * 10), 58 + 58 * chance(i, k + 3), angle: sin(t * 5 + Double(i)) * 0.2, flip: sin(a) < 0)
            }
        case .float:
            for i in 0..<30 {
                let y = H + 90 - (t - chance(i, k) * 2.4) * H * (0.28 + 0.2 * chance(i, k + 1))
                if y < H + 90 { draw(i, CGPoint(x: chance(i, k + 2) * W + sin(t * 1.7 + Double(i)) * 42, y: y), 62 + 86 * chance(i, k + 3), angle: sin(t * 1.7 + Double(i)) * 0.2, opacity: out) }
            }
        case .chase:
            // Everyone else runs across, then back the other way, with the main character after them.
            for lap in 0..<3 {
                let from = Double(lap) * 1.7, y = H * [0.72, 0.36, 0.62][lap], way = lap % 2 == 0 ? -1.0 : 1
                for i in 0..<6 {
                    let x = (t - from - (i == 0 ? 0.92 : Double(i) * 0.13)) / 1.75
                    guard x > 0, x < 1.05 else { continue }
                    draw(i == 0 ? 0 : 1 + (i % max(faces.count - 1, 1)), CGPoint(x: way < 0 ? mix(W + 120, -140, x) : mix(-120, W + 140, x), y: y - abs(sin(t * 11 + Double(i))) * 30), i == 0 ? 175 : 105, angle: sin(t * 11 + Double(i)) * 0.12, flip: way > 0, exactly: true)
                }
            }
        case .bounce:
            for i in 0..<17 {
                let start = chance(i, k) * 1.3, age = max(t - start, 0), big = 85 + 80 * chance(i, k + 1), hop = abs(cos(age * (3.1 + chance(i, k + 2)))) * exp(-age * 0.13)
                if t > start { draw(i, CGPoint(x: W * (0.05 + 0.9 * chance(i, k + 3)) + (chance(i, k + 4) - 0.5) * 90 * age, y: H - big * 0.5 - hop * H * (0.45 + 0.35 * chance(i, k + 5)) - (1 - clamp(age / 0.4)) * H * 0.7 + (1 - out) * big * 1.4), big, angle: sin(age * 3 + Double(i)) * 0.3) }
            }
        }
        place(CGPoint(x: home.x, y: home.y + 8 * bounce), scale: 1 + 0.14 * bounce + 0.06 * sin(part(0, 0.4) * .pi))
    }

    private func sky(_ sky: Fresh.Sky) {
        let bottom = CGPoint(x: W / 2, y: H)
        func wash(_ top: Color, _ low: Color) { context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [top.opacity(fade), low.opacity(fade)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: H))) }
        switch sky {
        case .none: break
        case .night: wash(Color(red: 0.02, green: 0.03, blue: 0.15).opacity(0.7), Color(red: 0.12, green: 0.08, blue: 0.3).opacity(0.5)); stars(90)
        case .space: wash(.black.opacity(0.85), Color(red: 0.12, green: 0.02, blue: 0.25).opacity(0.75)); stars(220)
        case .eerie: dim(Color(red: 0.02, green: 0.06, blue: 0.08), 0.6 * fade); fog(Color(red: 0.35, green: 0.9, blue: 0.4), H, 0.55)
        case .fire:
            wash(Color(red: 0.2, green: 0.02, blue: 0).opacity(0.45), Color(red: 1, green: 0.3, blue: 0).opacity(0.5))
            glow(bottom, W * 0.6, .orange, 0.5 * fade)
            for i in 0..<70 { let y = H - (t * (90 + 160 * chance(i, 350)) + chance(i, 351) * H).truncatingRemainder(dividingBy: H); dot(CGPoint(x: chance(i, 352) * W + sin(t * 3 + Double(i)) * 20, y: y), 1.5 + 2.5 * chance(i, 353), .yellow.opacity(0.85 * fade * y / H)) }
        case .ocean:
            wash(Color(red: 0.1, green: 0.55, blue: 0.8).opacity(0.4), Color(red: 0, green: 0.12, blue: 0.4).opacity(0.72))
            for i in 0..<46 { let y = H - (t * (70 + 110 * chance(i, 355)) + chance(i, 356) * H).truncatingRemainder(dividingBy: H); context.stroke(circle(CGPoint(x: chance(i, 357) * W + sin(t * 2 + Double(i)) * 12, y: y), 3 + 9 * chance(i, 358)), with: .color(.white.opacity(0.5 * fade)), lineWidth: 1.8) }
        case .gold: glow(CGPoint(x: W / 2, y: 0), W * 0.75, Color(red: 1, green: 0.8, blue: 0.3), 0.5 * fade)
        case .pink: wash(Color(red: 1, green: 0.5, blue: 0.8).opacity(0.32), Color(red: 0.6, green: 0.4, blue: 1).opacity(0.32))
        case .storm: dim(Color(red: 0.03, green: 0.05, blue: 0.12), 0.6 * fade); rain(130)
        case .snow:
            dim(Color(red: 0.25, green: 0.4, blue: 0.65), 0.3 * fade)
            for i in 0..<110 { let y = (chance(i, 360) * H + t * (100 + 120 * chance(i, 361))).truncatingRemainder(dividingBy: H); dot(CGPoint(x: chance(i, 362) * W + sin(t + Double(i)) * 25, y: y), 2 + 3 * chance(i, 363), .white.opacity(0.85 * fade)) }
        }
    }
}

private extension GraphicsContext {
    /// Light and dark lines side by side, like the edge of broken glass.
    func translateCrack(_ lines: Path, _ strength: Double) {
        stroke(lines.offsetBy(dx: 1.8, dy: 1.8), with: .color(.black.opacity(0.5 * strength)), lineWidth: 2.4)
        stroke(lines, with: .color(.white.opacity(0.92 * strength)), lineWidth: 1.8)
    }
}
