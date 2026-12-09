// Renders Support/AppIcon.icns — an original warm "liquid glass" mark.
// Usage: swift scripts/make-icon.swift
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let iconset = root.appendingPathComponent("build/AppIcon.iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let k = CGFloat(px) / 1024
    ctx.scaleBy(x: k, y: k)

    // macOS icon grid: 824×824 body with a soft drop shadow.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.black.setFill()
    shape.fill()
    ctx.restoreGState()

    ctx.saveGState()
    shape.addClip()
    // Warm sunrise gradient.
    NSGradient(colors: [
        NSColor(srgbRed: 1.00, green: 0.86, blue: 0.24, alpha: 1),
        NSColor(srgbRed: 1.00, green: 0.62, blue: 0.10, alpha: 1),
        NSColor(srgbRed: 0.96, green: 0.30, blue: 0.20, alpha: 1),
    ])!.draw(in: body, angle: -60)
    // Soft light blob top-left.
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.55), NSColor.white.withAlphaComponent(0)])!
        .draw(fromCenter: CGPoint(x: 330, y: 760), radius: 0, toCenter: CGPoint(x: 330, y: 760), radius: 460, options: [])

    // Concentric "wave" rings.
    let c = CGPoint(x: 512, y: 512)
    for (i, r) in [380.0, 315.0, 250.0].enumerated() {
        let ring = NSBezierPath(ovalIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        ring.lineWidth = 10
        NSColor.white.withAlphaComponent(0.14 + Double(i) * 0.07).setStroke()
        ring.stroke()
    }

    // Glass disc.
    let disc = CGRect(x: c.x - 195, y: c.y - 195, width: 390, height: 390)
    let discPath = NSBezierPath(ovalIn: disc)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: NSColor.black.withAlphaComponent(0.25).cgColor)
    NSColor.white.withAlphaComponent(0.28).setFill()
    discPath.fill()
    ctx.restoreGState()
    ctx.saveGState()
    discPath.addClip()
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.55), NSColor.white.withAlphaComponent(0.0)])!
        .draw(in: CGRect(x: disc.minX, y: disc.midY, width: disc.width, height: disc.height / 2), angle: -90)
    ctx.restoreGState()
    discPath.lineWidth = 4
    NSColor.white.withAlphaComponent(0.7).setStroke()
    discPath.stroke()

    // Note glyph.
    let cfg = NSImage.SymbolConfiguration(pointSize: 230, weight: .bold)
        .applying(.init(paletteColors: [.white]))
    if let note = NSImage(systemSymbolName: "music.note", accessibilityDescription: nil)?.withSymbolConfiguration(cfg) {
        let s = note.size
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 14, color: NSColor(srgbRed: 0.6, green: 0.2, blue: 0, alpha: 0.45).cgColor)
        note.draw(in: CGRect(x: c.x - s.width / 2 - 8, y: c.y - s.height / 2, width: s.width, height: s.height))
        ctx.restoreGState()
    }

    // Inner rim highlight.
    ctx.restoreGState()
    let rim = NSBezierPath(roundedRect: body.insetBy(dx: 2, dy: 2), xRadius: 184, yRadius: 184)
    rim.lineWidth = 4
    NSColor.white.withAlphaComponent(0.35).setStroke()
    rim.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

// Render once at full size, then downscale: drawing the SF Symbol into a tiny scaled
// context rasterised it at low resolution and it came out as a blurry bar.
let masterData = render(1024)
let master = NSBitmapImageRep(data: masterData)!

func downscale(_ px: Int) -> Data {
    if px == 1024 { return masterData }
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    ctx.imageInterpolation = .high
    NSGraphicsContext.current = ctx
    master.draw(in: CGRect(x: 0, y: 0, width: px, height: px), from: .zero, operation: .copy,
                fraction: 1, respectFlipped: false, hints: nil)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    try downscale(size).write(to: iconset.appendingPathComponent("icon_\(size)x\(size).png"))
    try downscale(size * 2).write(to: iconset.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
try masterData.write(to: root.appendingPathComponent("Support/AppIcon.png"))

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Support/AppIcon.icns").path]
try p.run()
p.waitUntilExit()
print(p.terminationStatus == 0 ? "Support/AppIcon.icns готов" : "iconutil завершился с ошибкой")
