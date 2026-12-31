import JarvisCore
import SwiftUI

/// How a character is standing at one moment. `x` and `y` are between its feet.
struct Pose {
    var x = 0.0, y = 0.0, tall = 200.0, facing = 1.0
    var turn = 0.0, squash = 0.0, opacity = 1.0
    /// 0 is shut and 1 is wide open.
    var jaw = 0.0
    /// 0 is hanging down and 1 is straight up.
    var left = 0.15, right = 0.15
    /// How far through its stride it is, and how much it's striding.
    var step = 0.0, stride = 0.0
    var flap = 0.0, isShown = true, isDizzy = false
    var scale: Double { tall / 200 }
}

/// Draws one character. Everything is measured as if it were 200 tall, facing right, with its feet at zero.
struct Puppet {
    var c: GraphicsContext
    let who: Player, pose: Pose, t: Double, i: Int
    let face: GraphicsContext.ResolvedText?
    let base: Color, dark: Color, light: Color
    private let ink = Color(red: 0.1, green: 0.08, blue: 0.14), cream = Color(red: 1, green: 0.96, blue: 0.86)
    private var skin: Color { [Color(red: 1, green: 0.82, blue: 0.67), Color(red: 0.86, green: 0.62, blue: 0.44), Color(red: 0.55, green: 0.36, blue: 0.24), Color(red: 0.95, green: 0.74, blue: 0.56)][i % 4] }

    init(_ context: GraphicsContext, _ who: Player, _ pose: Pose, t: Double, i: Int, face: GraphicsContext.ResolvedText?) {
        c = context
        c.translateBy(x: pose.x, y: pose.y)
        // Turns about its middle, so falling and flipping look right.
        let middle = who.body == .fish ? 90.0 * pose.scale : 0
        c.translateBy(x: 0, y: -middle); c.rotate(by: .radians(pose.turn)); c.translateBy(x: 0, y: middle)
        c.scaleBy(x: pose.scale * pose.facing * (1 + pose.squash), y: pose.scale * (1 - pose.squash))
        c.opacity = pose.opacity
        (self.who, self.pose, self.t, self.i, self.face) = (who, pose, t, i, face)
        let (h, s, b): (Double, Double, Double) = switch who.colour {
        case .red: (0.99, 0.75, 0.86)
        case .orange: (0.07, 0.72, 0.96)
        case .yellow: (0.13, 0.68, 0.98)
        case .green: (0.36, 0.6, 0.68)
        case .teal: (0.49, 0.62, 0.72)
        case .blue: (0.6, 0.65, 0.88)
        case .purple: (0.76, 0.55, 0.74)
        case .pink: (0.94, 0.4, 0.98)
        case .brown: (0.07, 0.55, 0.62)
        case .grey: (0.6, 0.1, 0.66)
        case .black: (0.66, 0.25, 0.26)
        case .white: (0.6, 0.03, 0.97)
        }
        let hue = (h + (i > 0 ? sin(Double(i) * 2.4) * 0.022 : 0) + 1).truncatingRemainder(dividingBy: 1)
        base = Color(hue: hue, saturation: s, brightness: b)
        dark = Color(hue: hue, saturation: min(s * 1.12 + 0.03, 1), brightness: b * 0.72)
        light = Color(hue: hue, saturation: s * 0.38, brightness: min(b * 1.25 + 0.1, 1))
    }

    /// Where its mouth is, before scaling.
    static func mouth(_ body: Player.Body) -> CGPoint {
        switch body {
        case .person: CGPoint(x: 16, y: -148)
        case .beast: CGPoint(x: 96, y: -112)
        case .dino: CGPoint(x: 104, y: -150)
        case .bird: CGPoint(x: 52, y: -136)
        case .fish: CGPoint(x: 96, y: -82)
        case .octopus: CGPoint(x: 0, y: -98)
        case .snake: CGPoint(x: 70, y: -142)
        case .bug: CGPoint(x: 70, y: -58)
        case .thing: CGPoint(x: 0, y: -92)
        }
    }

    func draw() {
        switch who.body {
        case .person: person()
        case .beast: beast()
        case .dino: dino()
        case .bird: bird()
        case .fish: fish()
        case .octopus: octopus()
        case .snake: snake()
        case .bug: bug()
        case .thing: thing()
        }
        if pose.isDizzy {
            let top = who.body == .bug || who.body == .fish ? -130.0 : -205
            for k in 0..<4 { let a = t * 6 + Double(k) * .pi / 2; star(CGPoint(x: cos(a) * 46, y: top + sin(a) * 13), 9, .yellow) }
        }
    }

    // MARK: Tools

    private func P(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
    private func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ colour: Color, turn: Double = 0) {
        var d = c; d.translateBy(x: x, y: y); d.rotate(by: .radians(turn))
        d.fill(Path(ellipseIn: CGRect(x: -w / 2, y: -h / 2, width: w, height: h)), with: .color(colour))
    }
    /// An oval that's darker underneath, so it looks round.
    private func ball(_ x: Double, _ y: Double, _ w: Double, _ h: Double, turn: Double = 0) {
        var d = c; d.translateBy(x: x, y: y); d.rotate(by: .radians(turn))
        d.fill(Path(ellipseIn: CGRect(x: -w / 2, y: -h / 2, width: w, height: h)), with: .linearGradient(Gradient(colors: [base, base, dark]), startPoint: P(0, -h / 2), endPoint: P(0, h / 2)))
    }
    private func poly(_ points: [CGPoint], _ colour: Color, in d: GraphicsContext? = nil) { (d ?? c).fill(Path { $0.addLines(points); $0.closeSubpath() }, with: .color(colour)) }
    private func line(_ points: [CGPoint], _ width: Double, _ colour: Color, in d: GraphicsContext? = nil) {
        (d ?? c).stroke(Path { $0.addLines(points) }, with: .color(colour), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
    private func curve(_ a: CGPoint, _ control: CGPoint, _ b: CGPoint, _ width: Double, _ colour: Color) {
        c.stroke(Path { $0.move(to: a); $0.addQuadCurve(to: b, control: control) }, with: .color(colour), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
    private func star(_ p: CGPoint, _ r: Double, _ colour: Color) {
        poly((0..<10).map { k in let a = Double(k) * .pi / 5 - .pi / 2, far = k % 2 == 0 ? r : r * 0.45; return P(p.x + cos(a) * far, p.y + sin(a) * far) }, colour)
    }
    /// A leg that swings with its stride and bends at the knee.
    private func leg(_ x: Double, _ top: Double, _ width: Double, _ colour: Color, phase: Double, shoe: Color? = nil, reach: Double = 26) {
        let swing = sin(pose.step + phase) * pose.stride, lift = max(cos(pose.step + phase), 0) * pose.stride * 16
        let foot = P(x + swing * reach, -width * 0.4 - lift), knee = P((x + foot.x) / 2 + 5 + lift * 0.5, (top + foot.y) / 2)
        line([P(x, top), knee, foot], width, colour)
        if let shoe { oval(foot.x + width * 0.35, foot.y + width * 0.1, width * 1.7, width * 0.85, shoe) }
    }
    /// An arm from the shoulder. `up` is 0 hanging and 1 straight up. Returns where the hand is.
    @discardableResult private func arm(_ shoulder: CGPoint, side: Double, up: Double, _ long: Double, _ width: Double, _ sleeve: Color, hand: Color) -> CGPoint {
        let a = mix(0.35, .pi - 0.3, up), bend = mix(0.5, 0.15, up)
        let elbow = P(shoulder.x + side * sin(a) * long * 0.5, shoulder.y + cos(a) * long * 0.5), end = P(elbow.x + side * sin(a - bend * side) * long * 0.5, elbow.y + cos(a - bend * side) * long * 0.5)
        line([shoulder, elbow, end], width, sleeve)
        oval(end.x, end.y, width * 1.2, width * 1.2, hand)
        return end
    }
    private func mix(_ a: Double, _ b: Double, _ x: Double) -> Double { a + (b - a) * x }

    /// A pair of eyes that blink. Fierce ones get eyebrows.
    private func eyes(_ x: Double, _ y: Double, gap: Double, _ r: Double, isFierce: Bool = false) {
        let isBlinking = (t + Double(i) * 0.7).truncatingRemainder(dividingBy: 2.3) < 0.11
        for (k, side) in [-1.0, 1].enumerated() {
            let p = P(x + side * gap / 2, y)
            if isBlinking { line([P(p.x - r * 0.8, p.y), P(p.x + r * 0.8, p.y)], r * 0.35, ink); continue }
            oval(p.x, p.y, r * 2, r * 2.15, .white)
            oval(p.x + r * 0.28 + sin(t * 1.7) * r * 0.12, p.y + r * 0.1, r * 1.05, r * 1.15, ink)
            oval(p.x + r * 0.5, p.y - r * 0.25, r * 0.36, r * 0.36, .white)
            if isFierce { line([P(p.x - r * 1.1, p.y - r * (k == 0 ? 1.7 : 0.9)), P(p.x + r * 1.1, p.y - r * (k == 0 ? 0.9 : 1.7))], r * 0.45, ink) }
        }
        if who.has(.sunglasses) {
            let w = r * 2.5
            line([P(x - gap / 2, y - r * 0.4), P(x + gap / 2, y - r * 0.4)], r * 0.4, ink)
            for side in [-1.0, 1] { c.fill(Path(roundedRect: CGRect(x: x + side * gap / 2 - w / 2, y: y - r, width: w, height: r * 1.9), cornerRadius: r * 0.6), with: .color(ink)) }
            for side in [-1.0, 1] { line([P(x + side * gap / 2 - r * 0.5, y - r * 0.45), P(x + side * gap / 2 + r * 0.1, y - r * 0.55)], r * 0.25, .white.opacity(0.6)) }
        }
    }
    /// A smile when shut, and a shout when open.
    private func mouth(_ x: Double, _ y: Double, _ width: Double) {
        if pose.jaw < 0.12 { curve(P(x - width / 2, y - 2), P(x, y + width * 0.32), P(x + width / 2, y - 2), 3.4, ink) }
        else {
            let h = width * (0.25 + 0.75 * pose.jaw)
            oval(x, y + h * 0.25, width, h, Color(red: 0.35, green: 0.05, blue: 0.1)); oval(x, y + h * 0.52, width * 0.55, h * 0.36, Color(red: 0.95, green: 0.4, blue: 0.45))
        }
        if who.has(.fangs) { for side in [-1.0, 1] { poly([P(x + side * width * 0.32 - 4, y - 1), P(x + side * width * 0.32 + 4, y - 1), P(x + side * width * 0.32, y + 11)], .white) } }
    }
    private func hat(_ x: Double, _ y: Double, _ r: Double) {
        if who.has(.wizardHat) {
            poly([P(x - r * 1.05, y), P(x + r * 1.05, y), P(x + r * 0.2, y - r * 1.5), P(x - r * 0.5, y - r * 2.1)], dark); oval(x, y, r * 3, r * 0.62, base)
            star(P(x, y - r * 0.8), r * 0.24, .yellow); star(P(x - r * 0.25, y - r * 1.4), r * 0.15, .yellow)
        }
        if who.has(.pirateHat) {
            c.fill(Path { $0.move(to: P(x - r * 1.45, y + r * 0.1)); $0.addQuadCurve(to: P(x + r * 1.45, y + r * 0.1), control: P(x, y - r * 0.4)); $0.addQuadCurve(to: P(x, y - r * 1.25), control: P(x + r * 0.9, y - r * 1.05)); $0.addQuadCurve(to: P(x - r * 1.45, y + r * 0.1), control: P(x - r * 0.9, y - r * 1.05)) }, with: .color(ink))
            oval(x, y - r * 0.6, r * 0.5, r * 0.46, .white); line([P(x - r * 0.4, y - r * 0.2), P(x + r * 0.4, y - r * 0.4)], r * 0.1, .white); line([P(x + r * 0.4, y - r * 0.2), P(x - r * 0.4, y - r * 0.4)], r * 0.1, .white)
        }
        if who.has(.santaHat) {
            c.fill(Path { $0.move(to: P(x - r, y)); $0.addQuadCurve(to: P(x - r * 1.5, y - r * 0.7), control: P(x - r * 0.2, y - r * 2)); $0.addQuadCurve(to: P(x + r, y), control: P(x + r * 0.6, y - r * 1.8)) }, with: .color(Color(red: 0.85, green: 0.12, blue: 0.15)))
            c.fill(Path(roundedRect: CGRect(x: x - r * 1.1, y: y - r * 0.22, width: r * 2.2, height: r * 0.44), cornerRadius: r * 0.2), with: .color(.white)); oval(x - r * 1.5, y - r * 0.6, r * 0.5, r * 0.5, .white)
        }
        if who.has(.topHat) {
            c.fill(Path(roundedRect: CGRect(x: x - r * 0.75, y: y - r * 1.3, width: r * 1.5, height: r * 1.3), cornerRadius: 3), with: .color(ink)); oval(x, y, r * 2.4, r * 0.4, ink)
            c.fill(Path(CGRect(x: x - r * 0.75, y: y - r * 0.42, width: r * 1.5, height: r * 0.24)), with: .color(.red))
        }
        if who.has(.crown) {
            poly([P(x - r * 0.85, y + 2), P(x - r * 0.95, y - r * 0.85), P(x - r * 0.42, y - r * 0.4), P(x, y - r), P(x + r * 0.42, y - r * 0.4), P(x + r * 0.95, y - r * 0.85), P(x + r * 0.85, y + 2)], Color(red: 1, green: 0.78, blue: 0.2))
            for k in -1...1 { oval(x + Double(k) * r * 0.45, y - r * 0.18, r * 0.2, r * 0.2, k == 0 ? .red : .blue) }
        }
        if who.has(.antenna) { for side in [-1.0, 1] { let tip = P(x + side * r * 0.75 + sin(t * 9 + side) * 3, y - r * 1.05); line([P(x + side * r * 0.35, y + 4), tip], 4, dark); oval(tip.x, tip.y, 13, 13, sin(t * 12) > 0 ? .red : .yellow) } }
        if who.has(.horns) { for side in [-1.0, 1] { c.fill(Path { $0.move(to: P(x + side * r * 0.35, y + 6)); $0.addQuadCurve(to: P(x + side * r * 1.15, y - r * 0.95), control: P(x + side * r * 1.25, y)); $0.addQuadCurve(to: P(x + side * r * 0.85, y + 9), control: P(x + side * r * 0.75, y - r * 0.05)) }, with: .color(cream)) } }
        if who.has(.unicornHorn) { poly([P(x - r * 0.05, y + 4), P(x + r * 0.42, y + 6), P(x + r * 0.7, y - r * 1.5)], Color(red: 1, green: 0.8, blue: 0.35)); for k in 1...3 { let f = Double(k) / 4; line([P(x + r * mix(0, 0.65, f), y - r * 1.4 * f), P(x + r * mix(0.42, 0.7, f), y + 5 - r * 1.45 * f)], 2.4, .orange) } }
    }
    /// Bat or dragon wings, one behind the other.
    private func wing(_ x: Double, _ y: Double, _ size: Double, isFar: Bool) {
        let beat = sin(pose.flap + (isFar ? 0.4 : 0)), tip = P(x - size * 0.75, y - size * (0.25 + 0.75 * beat)), colour = isFar ? dark : base
        let low = [P(x - size * 1.05, y - size * (0.55 * beat - 0.15)), P(x - size * 0.8, y + size * (0.35 - 0.3 * beat)), P(x - size * 0.4, y + size * (0.45 - 0.15 * beat)), P(x + size * 0.05, y + size * 0.2)]
        c.fill(Path { path in
            path.move(to: P(x, y)); path.addLine(to: tip)
            var last = tip
            for p in low { path.addQuadCurve(to: p, control: P((last.x + p.x) / 2 + size * 0.1, (last.y + p.y) / 2 - size * 0.06)); last = p }
            path.closeSubpath()
        }, with: .linearGradient(Gradient(colors: [colour, light]), startPoint: P(x, y), endPoint: low[0]))
        for p in [tip, low[0], low[1], low[2]] { line([P(x, y), p], 3.4, dark) }
    }
    private func stripes(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ colour: Color) {
        var d = c; d.clip(to: Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)))
        for k in -2...2 { let at = x + Double(k) * w * 0.19; d.stroke(Path { $0.move(to: P(at + 6, y - h * 0.55)); $0.addQuadCurve(to: P(at, y + h * 0.1), control: P(at - 10, y - h * 0.2)) }, with: .color(colour), style: StrokeStyle(lineWidth: w * 0.055, lineCap: .round)) }
    }
    private func spots(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ colour: Color) {
        var d = c; d.clip(to: Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)))
        for (a, b, r) in [(-0.3, -0.25, 0.24), (0.08, -0.38, 0.17), (0.26, 0.02, 0.22), (-0.08, 0.18, 0.15), (-0.42, 0.2, 0.17)] { d.fill(Path(ellipseIn: CGRect(x: x + a * w - r * w / 2, y: y + b * h - r * w / 2, width: r * w, height: r * w * 0.86)), with: .color(colour)) }
    }

    // MARK: Bodies

    private func person() {
        let isRobot = who.has(.antenna) || (who.colour == .grey && !who.has(.mask)), isBones = who.colour == .white && !who.has(.helmet) && !who.has(.cape) && !who.has(.beard), isSuited = who.has(.helmet) && !isRobot
        let trousers = isRobot ? dark : isBones || isSuited ? light : who.has(.santaHat) ? dark : Color(red: 0.2, green: 0.21, blue: 0.32), hand = isRobot ? dark : isBones ? base : isSuited ? Color.orange : who.has(.mask) ? dark : skin
        if who.has(.cape) {
            let blow = sin(t * 7) * 10 - pose.stride * 26
            c.fill(Path { $0.move(to: P(-20, -126)); $0.addLine(to: P(18, -126)); $0.addQuadCurve(to: P(26 + blow * 0.4, -16), control: P(40, -70)); $0.addQuadCurve(to: P(-52 + blow, -20), control: P(-12, -2 + blow * 0.3)); $0.addQuadCurve(to: P(-20, -126), control: P(-46, -70)) }, with: .color(who.has(.fangs) || who.colour == .black ? Color(red: 0.62, green: 0.06, blue: 0.14) : .red))
        }
        if who.has(.wings) { wing(-12, -112, 78, isFar: true); wing(-12, -112, 78, isFar: false) }
        let far = arm(P(20, -116), side: 1, up: pose.right, 66, 15, dark, hand: hand)
        if who.has(.sword) { weapon(far) }
        let thick = isBones ? 9.0 : 18
        leg(12, -62, thick, trousers, phase: .pi, shoe: isBones ? base : ink); leg(-12, -62, thick, trousers, phase: 0, shoe: isBones ? base : ink)
        if isBones {
            line([P(0, -60), P(0, -128)], 9, base); line([P(-15, -60), P(15, -60)], 12, base)
            for k in 0..<4 { let y = -122 + Double(k) * 13, w = 27 - Double(k) * 3; curve(P(-w, y), P(0, y + 9), P(w, y), 6, base) }
        } else {
            c.fill(Path(roundedRect: CGRect(x: -29, y: -130, width: 58, height: 76), cornerRadius: isRobot ? 9 : 22), with: .linearGradient(Gradient(colors: [base, dark]), startPoint: P(0, -140), endPoint: P(0, -40)))
            if isRobot { c.fill(Path(roundedRect: CGRect(x: -17, y: -114, width: 34, height: 26), cornerRadius: 5), with: .color(ink)); for k in 0..<3 { oval(-9 + Double(k) * 9, -101, 6, 6, [Color.red, .yellow, .green][(k + Int(t * 5)) % 3]) } }
            else if isSuited { c.fill(Path(roundedRect: CGRect(x: -15, y: -108, width: 30, height: 20), cornerRadius: 4), with: .color(Color(red: 0.3, green: 0.45, blue: 0.8))) }
            else { line([P(-26, -66), P(26, -66)], 8, who.has(.santaHat) || who.has(.pirateHat) ? ink : dark); oval(3, -66, 12, 12, .yellow) }
            if who.has(.redNose) { for k in 0..<3 { oval(0, -116 + Double(k) * 17, 11, 11, [Color.red, .blue, .green][k]) } }
        }
        let near = arm(P(-22, -116), side: -1, up: pose.left, 66, isBones ? 8 : 15, isBones ? base : base, hand: hand)
        if who.has(.wand) { line([near, P(near.x - 14, near.y - 38)], 5, Color(red: 0.4, green: 0.25, blue: 0.15)); star(P(near.x - 16, near.y - 44), 12 + sin(t * 14) * 3, .yellow) }

        // The head bobs a little behind the body.
        let hx = 3.0, hy = -163 + sin(pose.step * 2) * pose.stride * 2, tone = isRobot ? base : isBones ? base : who.has(.fangs) ? Color(red: 0.88, green: 0.9, blue: 0.88) : skin
        if isRobot { c.fill(Path(roundedRect: CGRect(x: hx - 34, y: hy - 30, width: 68, height: 58), cornerRadius: 12), with: .linearGradient(Gradient(colors: [light, base]), startPoint: P(0, hy - 30), endPoint: P(0, hy + 28))) }
        else { oval(hx, hy, 70, 70, who.has(.mask) && !who.has(.cape) ? base : tone) }
        let hasHair = !isRobot && !isBones && !isSuited && !(who.has(.mask) && !who.has(.cape))
        if hasHair { let hair = who.has(.redNose) ? Color.red : who.has(.beard) ? (who.has(.pirateHat) ? Color(red: 0.3, green: 0.17, blue: 0.1) : Color(white: 0.93)) : [ink, Color(red: 0.35, green: 0.2, blue: 0.1), Color(red: 0.75, green: 0.5, blue: 0.2)][i % 3]
            if who.has(.redNose) { for side in [-1.0, 1] { oval(hx + side * 36, hy - 6, 34, 38, hair) } }
            else { c.fill(Path { $0.move(to: P(hx - 36, hy + 2)); $0.addQuadCurve(to: P(hx + 34, hy - 14), control: P(hx - 22, hy - 62)); $0.addQuadCurve(to: P(hx - 20, hy - 16), control: P(hx + 4, hy - 14)); $0.addQuadCurve(to: P(hx - 36, hy + 2), control: P(hx - 28, hy - 8)) }, with: .color(hair)) }
        }
        if who.has(.mask) {
            if who.has(.cape) { c.fill(Path(roundedRect: CGRect(x: hx - 34, y: hy - 17, width: 70, height: 23), cornerRadius: 10), with: .color(dark)) }
            else { c.fill(Path(roundedRect: CGRect(x: hx - 24, y: hy - 15, width: 57, height: 21), cornerRadius: 9), with: .color(skin)); line([P(hx - 34, hy - 18), P(hx + 33, hy - 20)], 7, .red); line([P(hx - 34, hy - 18), P(hx - 60, hy - 12 + sin(t * 9) * 7)], 7, .red) }
        }
        if isBones { for side in [-1.0, 1] { oval(hx + 8 + side * 13, hy - 3, 19, 22, ink); oval(hx + 8 + side * 13, hy - 2, 5, 5, .red.opacity(0.9)) }; poly([P(hx + 5, hy + 14), P(hx + 11, hy + 14), P(hx + 8, hy + 7)], ink)
            let drop = pose.jaw * 13; c.fill(Path(roundedRect: CGRect(x: hx - 13, y: hy + 20, width: 40, height: 11 + drop), cornerRadius: 4), with: .color(ink)); for k in 0..<4 { c.fill(Path(CGRect(x: hx - 10 + Double(k) * 9, y: hy + 20, width: 7, height: 6)), with: .color(base)) } }
        else {
            eyes(hx + 9, hy - 4, gap: 25, isRobot ? 9 : 7.5, isFierce: who.has(.sword) || who.has(.horns))
            if who.has(.beard) {
                let hair = who.has(.pirateHat) ? Color(red: 0.3, green: 0.17, blue: 0.1) : Color(white: 0.96)
                c.fill(Path { $0.move(to: P(hx - 32, hy + 4)); $0.addQuadCurve(to: P(hx + 38, hy + 4), control: P(hx + 4, hy + 10)); $0.addQuadCurve(to: P(hx + 4, hy + (who.has(.wizardHat) ? 96 : 60)), control: P(hx + 40, hy + 40)); $0.addQuadCurve(to: P(hx - 32, hy + 4), control: P(hx - 34, hy + 40)) }, with: .color(hair))
            }
            if !who.has(.mask) || who.has(.cape) { mouth(hx + 11, hy + 17, 24) }
            oval(hx + 13, hy + 7, who.has(.redNose) ? 19 : 9, who.has(.redNose) ? 19 : 7, who.has(.redNose) ? .red : isRobot ? dark : tone); if !isRobot, !who.has(.redNose) { oval(hx + 13, hy + 7, 9, 6, .black.opacity(0.1)) }
        }
        if isSuited { oval(hx, hy, 96, 96, Color(red: 0.6, green: 0.85, blue: 1).opacity(0.25)); c.stroke(Path(ellipseIn: CGRect(x: hx - 48, y: hy - 48, width: 96, height: 96)), with: .color(.white), lineWidth: 7); curve(P(hx - 30, hy - 16), P(hx - 24, hy - 34), P(hx - 6, hy - 38), 6, .white.opacity(0.8)) }
        hat(hx, hy - 27, 32)
    }

    private func weapon(_ hand: CGPoint) {
        let a = mix(0.5, -0.9, pose.right) + sin(t * 9) * 0.05, tip = P(hand.x + cos(a) * 74, hand.y + sin(a) * 74), guardAt = P(hand.x + cos(a) * 9, hand.y + sin(a) * 9)
        line([hand, tip], 8, Color(white: 0.55)); line([hand, tip], 4, Color(white: 0.95))
        line([P(guardAt.x - sin(a) * 13, guardAt.y + cos(a) * 13), P(guardAt.x + sin(a) * 13, guardAt.y - cos(a) * 13)], 6, Color(red: 0.95, green: 0.7, blue: 0.2))
    }

    private func beast() {
        let isPig = who.colour == .pink, isBig = who.has(.trunk), isDog = who.has(.spots) && !who.has(.horns), isApe = who.colour == .brown && who.extras.isEmpty
        if who.has(.wings) { wing(-4, -112, 74, isFar: true) }
        let wag = sin(t * 11) * 0.5
        if isPig { curve(P(-62, -92), P(-84, -112 + wag * 12), P(-72, -84), 6, dark) }
        else if who.has(.mane) { for (k, colour) in [Color.pink, .purple, .cyan].enumerated() { curve(P(-58, -98), P(-104, -108 + Double(k) * 9 + wag * 12), P(-92 + Double(k) * 7, -40), 12, colour) } }
        else { curve(P(-58, -94), P(-94, -92), P(-92 + wag * 18, -134), isBig ? 6 : 12, dark) }
        for (x, phase) in [(-34.0, 0.9), (42, .pi + 0.9)] { leg(x, -72, isBig ? 27 : 18, dark, phase: phase) }
        ball(-4, -88, isBig ? 148 : 132, isBig ? 98 : 78)
        oval(-2, -66, 88, 28, light.opacity(0.7))
        if who.has(.stripes) { stripes(-4, -88, 132, 78, dark) }
        if who.has(.spots) { spots(-4, -88, 132, 78, who.colour == .white ? ink : dark) }
        if who.has(.spikes) { for k in 0..<6 { let x = -52 + Double(k) * 18; poly([P(x - 9, -120), P(x + 9, -122), P(x - 3, -146)], cream) } }
        for (x, phase) in [(-46.0, Double.pi), (32, 0)] { leg(x, -70, isBig ? 28 : 19, base, phase: phase, shoe: isPig || who.has(.horns) || who.has(.mane) ? ink : nil) }
        if who.has(.wings) { wing(-4, -112, 74, isFar: false) }
        // The head.
        let hx = 66.0, hy = -132 - pose.jaw * 6, r = isBig ? 40.0 : 35
        if who.has(.mane) { for k in 0..<5 { let a = Double(k) / 4; oval(mix(28, 52, a) - 6, mix(-104, -168, a), 32, 30, [Color.pink, .purple, .cyan, .yellow, .pink][k]) } }
        if isBig { oval(hx - 26, hy + 2 + sin(t * 5) * 3, 56, 72, dark, turn: 0.2) }
        ball(hx, hy, r * 2.05, r * 1.95)
        if isApe { oval(hx + 5, hy + 5, r * 1.6, r * 1.4, light); for side in [-1.0, 1] { oval(hx + side * 34, hy, 21, 23, light) } }
        else if isDog { for side in [-1.0, 1] { oval(hx - 4 + side * 27, hy - 4, 20, 44, dark, turn: side * -0.35 + sin(pose.step) * 0.1) } }
        else if !isBig, !who.has(.horns) { for side in [-1.0, 1] { poly([P(hx + side * 30, hy - 14), P(hx + side * 8, hy - 30), P(hx + side * 27, hy - 52)], base); poly([P(hx + side * 26, hy - 20), P(hx + side * 13, hy - 30), P(hx + side * 25, hy - 43)], .pink.opacity(0.8)) } }
        if who.has(.trunk) {
            let lift = pose.jaw
            c.stroke(Path { $0.move(to: P(hx + 26, hy + 8)); $0.addCurve(to: P(hx + 58, mix(hy + 78, hy - 62, lift)), control1: P(hx + 62, hy + 16), control2: P(hx + 34 + 40 * lift, mix(hy + 62, hy + 4, lift))) }, with: .color(base), style: StrokeStyle(lineWidth: 21, lineCap: .round))
            poly([P(hx + 14, hy + 22), P(hx + 26, hy + 18), P(hx + 46, hy + 38)], cream)
            eyes(hx + 12, hy - 8, gap: 26, 7)
        } else {
            oval(hx + 20, hy + 13, isPig ? 34 : 44, isPig ? 27 : 31, isPig ? dark : light)
            if isPig { oval(hx + 14, hy + 13, 6, 10, ink); oval(hx + 26, hy + 13, 6, 10, ink) } else { oval(hx + 27, hy + 4, 15, 10, ink) }
            eyes(hx + 8, hy - 11, gap: 28, 8, isFierce: who.has(.fangs))
            mouth(hx + 20, hy + (isPig ? 30 : 20), 26)
        }
        if who.has(.stripes), !isBig { for side in [-1.0, 1] { for k in 0..<2 { line([P(hx + 20 + side * 14, hy + 13 + Double(k) * 6), P(hx + 20 + side * 40, hy + 8 + Double(k) * 10)], 2, .white.opacity(0.9)) } } }
        hat(hx - 2, hy - 28, 27)
    }

    private func dino() {
        let hasWings = who.has(.wings), sway = sin(pose.step) * pose.stride * 6 + sin(t * 2.2) * 3
        if hasWings { wing(-14, -128, 118, isFar: true) }
        leg(20, -70, 32, dark, phase: .pi, shoe: dark)
        // Tail, body and neck in one sweep.
        c.fill(Path {
            $0.move(to: P(38, -150)); $0.addQuadCurve(to: P(-48, -112), control: P(-14, -156)); $0.addQuadCurve(to: P(-168, -30 - sway * 4), control: P(-88, -66))
            $0.addQuadCurve(to: P(-46, -34), control: P(-96, -14 - sway)); $0.addQuadCurve(to: P(46, -62), control: P(24, -22)); $0.addQuadCurve(to: P(66, -128), control: P(58, -96)); $0.closeSubpath()
        }, with: .linearGradient(Gradient(colors: [base, base, dark]), startPoint: P(0, -160), endPoint: P(0, -24)))
        c.fill(Path { $0.move(to: P(56, -126)); $0.addQuadCurve(to: P(4, -36), control: P(62, -56)); $0.addQuadCurve(to: P(38, -126), control: P(14, -86)); $0.closeSubpath() }, with: .color(light))
        for k in 0..<5 { let y = -116 + Double(k) * 15; curve(P(33 - Double(k) * 5, y), P(44 - Double(k) * 4, y + 5), P(53 - Double(k) * 3, y), 2.4, dark.opacity(0.35)) }
        if who.has(.stripes) { for k in 0..<5 { let x = -78 + Double(k) * 21, y = -84 - Double(k) * 12; curve(P(x, y - 4), P(x + 9, y + 12), P(x + 4, y + 30), 8, dark) } }
        if who.has(.spikes) || hasWings { for k in 0..<9 { let f = Double(k) / 8, x = mix(-140, 24, f), y = f < 0.55 ? mix(-52 - sway * 2, -112, f / 0.55) : mix(-112, -156, (f - 0.55) / 0.45), s = 10 + 9 * sin(f * .pi); poly([P(x - s * 0.7, y + 5), P(x + s * 0.7, y), P(x - s * 0.5, y - s * 1.5)], who.colour == .red ? .yellow : .orange) } }
        leg(-8, -68, 34, base, phase: 0, shoe: dark)
        for k in 0..<3 { oval(4 + sin(pose.step) * pose.stride * 26 + Double(k) * 9, -6 - max(cos(pose.step), 0) * pose.stride * 16, 8, 9, cream) }
        // Those silly little arms.
        for (k, up) in [pose.right, pose.left].enumerated() { let x = 46 - Double(k) * 14, a = mix(0.5, -1, up) + sin(t * 8 + Double(k)) * 0.12, hand = P(x + cos(a) * 32, -104 + sin(a) * 28); line([P(x, -108), P(x + 14, -96), hand], 11, k == 0 ? dark : base); for j in -1...1 { oval(hand.x + 5, hand.y + Double(j) * 5, 7, 5, cream) } }
        if hasWings { wing(-14, -128, 118, isFar: false) }
        // A big head with a jaw that really opens.
        var head = c; head.translateBy(x: 48, y: -156); head.rotate(by: .radians(-pose.jaw * 0.3 + sin(t * 2.6) * 0.03))
        var low = head; low.translateBy(x: -8, y: 8); low.rotate(by: .radians(0.06 + pose.jaw * 0.62))
        low.fill(Path(roundedRect: CGRect(x: -8, y: -8, width: 74, height: 23), cornerRadius: 11), with: .color(dark))
        if pose.jaw > 0.1 { low.fill(Path(roundedRect: CGRect(x: 6, y: -11, width: 50, height: 11), cornerRadius: 5), with: .color(Color(red: 0.92, green: 0.35, blue: 0.4))) }
        for k in 0..<5 { let x = 15 + Double(k) * 10; poly([P(x, -7), P(x + 8, -7), P(x + 4, -16)], .white, in: low) }
        head.fill(Path { $0.move(to: P(-30, 14)); $0.addQuadCurve(to: P(-6, -38), control: P(-38, -30)); $0.addQuadCurve(to: P(44, -20), control: P(16, -42)); $0.addQuadCurve(to: P(74, 6), control: P(78, -20)); $0.addQuadCurve(to: P(-30, 14), control: P(30, 16)) }, with: .linearGradient(Gradient(colors: [base, dark]), startPoint: P(0, -40), endPoint: P(0, 34)))
        for k in 0..<6 { let x = 10 + Double(k) * 10; poly([P(x, 7), P(x + 8, 6), P(x + 4, 17)], .white, in: head) }
        head.fill(Path(ellipseIn: CGRect(x: 58, y: -12, width: 8, height: 6)), with: .color(ink))
        var face = self; face.c = head
        face.eyes(10, -20, gap: 24, 9.5, isFierce: true)
        if who.has(.horns) { for x in [-20.0, -4] { head.fill(Path { $0.move(to: P(x - 7, -28)); $0.addQuadCurve(to: P(x - 34, -70), control: P(x - 14, -56)); $0.addQuadCurve(to: P(x + 9, -34), control: P(x + 4, -56)) }, with: .color(cream)) } }
        for extra in [Player.Extra.crown, .topHat, .santaHat, .pirateHat, .wizardHat] where who.has(extra) { face.hat(-2, -32, 25) ; break }
    }

    private func bird() {
        let isPenguin = who.colour == .black, foot = Color.orange
        for (x, phase) in [(-15.0, 0.0), (15, .pi)] { leg(x, -36, 8, foot, phase: phase, reach: 16); oval(x + 6 + sin(pose.step + phase) * pose.stride * 16, -4, 27, 10, foot) }
        let beat = pose.flap == 0 ? 0.15 + max(pose.left, pose.right) * 1.8 + sin(t * 5) * 0.08 : 1.2 + sin(pose.flap) * 1.1
        if isPenguin { oval(-40, -88, 24, 74, dark, turn: 0.2 + beat * 0.6) } else { poly([P(-44, -74), P(-92, -104), P(-88, -84), P(-96, -72), P(-50, -54)], dark) }
        ball(0, -80, 98, 106); oval(14, -70, 66, 82, isPenguin ? .white : light)
        var w = c; w.translateBy(x: isPenguin ? 34 : -4, y: -104); w.rotate(by: .radians(isPenguin ? -beat * 0.6 : beat))
        if isPenguin { w.fill(Path(ellipseIn: CGRect(x: -10, y: -4, width: 23, height: 74)), with: .color(base)) }
        else { w.fill(Path { $0.move(to: P(10, 0)); $0.addQuadCurve(to: P(-84, 14), control: P(-40, -26)); $0.addLine(to: P(-66, 22)); $0.addLine(to: P(-70, 36)); $0.addLine(to: P(-48, 34)); $0.addLine(to: P(-44, 48)); $0.addQuadCurve(to: P(10, 0), control: P(-2, 44)) }, with: .color(dark)) }
        ball(12, -150, 66, 64); if isPenguin { oval(22, -146, 46, 46, .white) }
        if who.colour == .white { for k in 0..<3 { oval(2 + Double(k) * 10, -184 + abs(Double(k) - 1) * 4, 15, 18, .red) } }
        let gape = pose.jaw * 12
        poly([P(36, -154), P(36, -140), P(66, -143 - gape * 0.7)], .orange); poly([P(36, -142), P(36, -132), P(58, -138 + gape)], Color(red: 0.88, green: 0.42, blue: 0.1))
        eyes(22, -158, gap: 22, 7.5); hat(10, -176, 27)
    }

    private func fish() {
        let swish = sin(t * 9) * 0.35, isShark = who.has(.fangs), isWhale = who.colour == .blue && !isShark
        var tail = c; tail.translateBy(x: -84, y: -90); tail.rotate(by: .radians(swish))
        tail.fill(Path { $0.move(to: P(14, -9)); $0.addQuadCurve(to: P(-58, -52), control: P(-24, -18)); $0.addQuadCurve(to: P(-58, 46), control: P(-28, 0)); $0.addQuadCurve(to: P(14, 9), control: P(-24, 16)) }, with: .color(dark))
        c.fill(Path { $0.move(to: P(-22, -122)); $0.addQuadCurve(to: P(-22, -182), control: P(-4, -160)); $0.addQuadCurve(to: P(36, -122), control: P(22, -160)) }, with: .color(dark))
        c.fill(Path { $0.move(to: P(-98, -92)); $0.addQuadCurve(to: P(104, -96), control: P(20, isWhale ? -184 : -164)); $0.addQuadCurve(to: P(-98, -88), control: P(24, isWhale ? 6 : -14)) }, with: .linearGradient(Gradient(colors: [base, base, light, light]), startPoint: P(0, -136), endPoint: P(0, -46)))
        if who.has(.stripes) { stripes(6, -92, 170, 84, .white.opacity(0.85)) }
        if who.has(.spots) { spots(-6, -92, 150, 70, dark) }
        for k in 0..<3 where isShark { curve(P(30 - Double(k) * 9, -104), P(24 - Double(k) * 9, -92), P(30 - Double(k) * 9, -80), 3, dark) }
        var fin = c; fin.translateBy(x: 14, y: -66); fin.rotate(by: .radians(sin(t * 6) * 0.3))
        fin.fill(Path { $0.move(to: P(14, 0)); $0.addQuadCurve(to: P(-36, 40), control: P(6, 30)); $0.addQuadCurve(to: P(-14, 0), control: P(-20, 18)) }, with: .color(dark))
        if isShark {
            let gape = 9 + pose.jaw * 34
            c.fill(Path { $0.move(to: P(44, -78)); $0.addQuadCurve(to: P(98, -88), control: P(78, -76)); $0.addQuadCurve(to: P(48, -72), control: P(88, -84 + gape * 1.7)) }, with: .color(Color(red: 0.4, green: 0.05, blue: 0.1)))
            for k in 0..<6 { let x = 50 + Double(k) * 7.4; poly([P(x, -79 - Double(k)), P(x + 7, -80 - Double(k)), P(x + 3.5, -68 - Double(k))], .white) }
        } else { mouth(76, -76, 24) }
        eyes(58, -104, gap: 21, 8.5, isFierce: isShark)
        if isWhale { for k in 0..<7 { let f = (t * 1.3 + Double(k) / 7).truncatingRemainder(dividingBy: 1), side = k % 2 == 0 ? 1.0 : -1; oval(6 + side * f * 26, -140 - sin(f * .pi) * 52, 10, 12, .cyan.opacity(0.8 * (1 - f))) } }
        hat(40, -124, 26)
    }

    private func octopus() {
        for k in [0, 7, 1, 6, 2, 5, 3, 4] {
            let side = Double(k) - 3.5, isFar = k % 2 == 0, wave = t * 3 + Double(k) * 0.9, raise = k < 4 ? pose.left : pose.right, out = side * 17
            let a = P(side * 13, -92), b = P(out * 1.5, mix(-46, -120, raise) + sin(wave) * 10), d = P(out * 2.2 + cos(wave) * 14, mix(-6, -160, raise * abs(side) / 3.5) + sin(wave + 1) * 12)
            let path = Path { $0.move(to: a); $0.addCurve(to: d, control1: P(a.x + side * 4, -52), control2: b) }
            c.stroke(path, with: .color(isFar ? dark : base), style: StrokeStyle(lineWidth: 19, lineCap: .round)); c.stroke(path, with: .color(light.opacity(0.65)), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [1, 12]))
        }
        ball(0, -146, 116, 112); oval(-26, -176, 24, 15, .white.opacity(0.25), turn: -0.5)
        if who.has(.spots) { spots(0, -168, 108, 60, dark) }
        eyes(4, -132, gap: 40, 14, isFierce: who.has(.fangs)); mouth(4, -106, 30); hat(0, -190, 38)
    }

    private func snake() {
        let points = (0...40).map { k -> CGPoint in
            let f = Double(k) / 40, slither = sin(f * 13 - t * 7) * (pose.stride > 0 ? 17 : 9)
            return f < 0.68 ? P(-128 + f * 225, -14 - abs(slither) * 0.55) : P(25 + sin((f - 0.68) * 9 + t * 2) * 15, mix(-16, -142, (f - 0.68) / 0.32))
        }
        for k in 0..<40 { let f = Double(k) / 40; line([points[k], points[k + 1]], 8 + 25 * min(f * 3, 1), who.has(.stripes) && k / 3 % 2 == 0 ? dark : base) }
        let head = points[40]
        ball(head.x + 14, head.y - 8, 68, 48); oval(head.x + 24, head.y + 4, 44, 20, light)
        if Int(t * 5) % 3 != 0 { let x = head.x + 46, y = head.y + 4; line([P(x, y), P(x + 21, y), P(x + 31, y - 7)], 3, .red); line([P(x + 21, y), P(x + 31, y + 7)], 3, .red) }
        eyes(head.x + 18, head.y - 20, gap: 22, 8, isFierce: true)
        if pose.jaw > 0.12 { mouth(head.x + 32, head.y, 26); for side in [-1.0, 1] { poly([P(head.x + 28 + side * 8, head.y - 2), P(head.x + 34 + side * 8, head.y - 2), P(head.x + 31 + side * 8, head.y + 12)], .white) } }
        hat(head.x + 8, head.y - 28, 24)
    }

    private func bug() {
        let isCrab = who.colour == .red, isFlyer = who.has(.wings), isSpider = !isCrab && !isFlyer, legs = isFlyer ? 3 : 4
        for side in [-1.0, 1] { for k in 0..<legs {
            let x = -22 + Double(k) * 16, swing = sin(pose.step * 1.5 + Double(k) * 1.7 + side) * (4 + 8 * pose.stride), out = (Double(k) - Double(legs - 1) / 2) * 25 + side * (isSpider ? 14 : 6)
            let knee = P(x + out * 0.9, isFlyer ? -36 : -94 + side * 6), foot = P(x + out * 1.7 + swing, isFlyer ? -12 : -2 - max(swing, 0) * 0.5)
            line([P(x, -56), knee, foot], isFlyer ? 5 : 8, side < 0 ? dark : isSpider ? ink : base)
        } }
        if isFlyer { let beat = sin(t * 60) * 0.35; for k in 0..<2 { oval(-16 - Double(k) * 14, -112, 36, 70, .white.opacity(0.6), turn: -0.5 - Double(k) * 0.4 + beat) } }
        ball(-14, -62, 104, isCrab ? 62 : 76)
        if who.has(.stripes) { stripes(-14, -62, 104, 76, ink) }
        if who.has(.spots) { for (x, y) in [(-30.0, -78.0), (-8, -84), (-20, -58)] { oval(x, y, 13, 13, .red) } }
        if isCrab {
            for side in [-1.0, 1] {
                let up = side < 0 ? pose.left : pose.right, claw = P(-14 + side * 74, mix(-86, -146, up)), snap = 0.25 + 0.25 * sin(t * 10 + side)
                line([P(-14 + side * 40, -66), P(-14 + side * 72, -64), claw], 11, dark); oval(claw.x, claw.y, 38, 34, base)
                for j in [-1.0, 1] { var d = c; d.translateBy(x: claw.x, y: claw.y - 8); d.rotate(by: .radians(j * snap)); d.fill(Path { $0.move(to: P(j * 15, 0)); $0.addQuadCurve(to: P(j * 1, -36), control: P(j * 21, -26)); $0.addLine(to: P(j * 2, 0)) }, with: .color(base)) }
            }
            for side in [-1.0, 1] { line([P(-14 + side * 13, -88), P(-14 + side * 14, -106)], 5, dark) }
            eyes(-14, -112, gap: 28, 9); mouth(-14, -64, 28)
        } else {
            ball(46, -66, 52, 50); eyes(52, -72, gap: 21, 9)
            if isSpider { for k in 0..<4 { oval(37 + Double(k) * 9, -88 + abs(Double(k) - 1.5) * 2, 5.5, 5.5, .red) }; for side in [-1.0, 1] { poly([P(52 + side * 6 - 3, -52), P(52 + side * 6 + 4, -52), P(52 + side * 5, -38 + pose.jaw * 6)], .white) } }
            else { mouth(56, -55, 17); for side in [-1.0, 1] { curve(P(48 + side * 7, -88), P(52 + side * 12, -108), P(64 + side * 12, -110), 3.4, ink) } }
        }
        hat(isCrab ? -14 : 44, isCrab ? -122 : -88, 20)
    }

    /// Any object at all, brought to life.
    private func thing() {
        guard let face else { return }
        let first = who.face?.unicodeScalars.first?.value ?? 0, moves = who.has(.wheels) || who.has(.wings)
        let hasFace = (0x1F400...0x1F43F).contains(first) || (0x1F980...0x1F9AE).contains(first) || (0x1F600...0x1F64F).contains(first) || (0x1F910...0x1F92F).contains(first) || [0x1F98B, 0x1F4A9, 0x1F47B, 0x1F47D, 0x1F916, 0x1F47E, 0x1F383, 0x26C4, 0x2603, 0x1F31E, 0x1F31A].contains(first)
        let limb = who.colour == .white ? ink : dark, isFlutter = first == 0x1F98B, rise = moves || isFlutter ? 62.0 : 104
        if !moves, !isFlutter {
            leg(-20, -52, 11, limb, phase: 0, shoe: ink); leg(20, -52, 11, limb, phase: .pi, shoe: ink)
            arm(P(46, -96), side: 1, up: pose.right, 62, 10, limb, hand: .white)
        }
        var body = c; body.translateBy(x: 0, y: -rise + sin(t * (moves ? 26 : 3.2)) * 2)
        if moves { body.scaleBy(x: first == 0x2708 ? 1 : -1, y: 1) }  // Vehicles are drawn facing left.
        if isFlutter { body.scaleBy(x: 0.45 + 0.55 * abs(cos(t * 9 + Double(i))), y: 1) }
        body.draw(face, at: .zero)
        if !moves, !isFlutter {
            if !hasFace { eyes(4, -120, gap: 34, 13.5); mouth(4, -94, 30) } else if who.has(.sunglasses) { eyes(0, -118, gap: 34, 13) }
            arm(P(-46, -96), side: -1, up: pose.left, 62, 10, limb, hand: .white)
            hat(0, -158, 36)
        }
    }
}
