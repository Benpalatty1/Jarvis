// Draws the app icon: swift icon/make-icon.swift icon/AppIcon.iconset && iconutil -c icns icon/AppIcon.iconset
import AppKit
let folder = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
for (points, scale) in [16, 32, 128, 256, 512].flatMap({ [($0, 1), ($0, 2)] }) {
    let s = CGFloat(points * scale)
    let picture = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s), pixelsHigh: Int(s), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
    let tile = NSBezierPath(roundedRect: NSRect(x: s * 0.098, y: s * 0.098, width: s * 0.804, height: s * 0.804), xRadius: s * 0.18, yRadius: s * 0.18)
    NSGradient(starting: NSColor(red: 0.18, green: 0.42, blue: 1, alpha: 1), ending: NSColor(red: 0.48, green: 0.3, blue: 1, alpha: 1))!.draw(in: tile, angle: -60)
    NSColor.white.setFill()
    for (i, height) in [0.14, 0.27, 0.42, 0.22, 0.34, 0.13].enumerated() {
        let w = s * 0.052, h = s * height
        NSBezierPath(roundedRect: NSRect(x: s / 2 + (CGFloat(i) - 2.5) * s * 0.092 - w / 2, y: s / 2 - h / 2, width: w, height: h), xRadius: w / 2, yRadius: w / 2).fill()
    }
    NSGraphicsContext.current = nil
    try! picture.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(folder)/icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"))
}
