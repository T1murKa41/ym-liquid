// Renders the DMG window background (600×400, plus @2x) into build/dmg-background.tiff.
// Usage: swift scripts/make-dmg-background.swift
import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().deletingLastPathComponent()
let out = root.appendingPathComponent("build")
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

let W: CGFloat = 600, H: CGFloat = 400
// Icon centres in Finder (top-left origin) — keep in sync with make-dmg.sh.
let appX: CGFloat = 160, appsX: CGFloat = 440, iconY: CGFloat = 215

func render(scale: CGFloat) -> Data {
    let px = Int(W * scale), py = Int(H * scale)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: py, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: W, height: H)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    func y(_ top: CGFloat) -> CGFloat { H - top }   // top-left → bottom-left

    // Soft warm backdrop.
    let full = CGRect(x: 0, y: 0, width: W, height: H)
    NSGradient(colors: [
        NSColor(srgbRed: 1.00, green: 0.97, blue: 0.90, alpha: 1),
        NSColor(srgbRed: 1.00, green: 0.90, blue: 0.78, alpha: 1),
    ])!.draw(in: full, angle: -90)

    // Glowing blobs in the icon's colours.
    func blob(_ x: CGFloat, _ top: CGFloat, _ r: CGFloat, _ c: NSColor) {
        NSGradient(colors: [c, c.withAlphaComponent(0)])!
            .draw(fromCenter: CGPoint(x: x, y: y(top)), radius: 0, toCenter: CGPoint(x: x, y: y(top)), radius: r, options: [])
    }
    blob(90, 60, 260, NSColor(srgbRed: 1.0, green: 0.82, blue: 0.25, alpha: 0.55))
    blob(560, 360, 280, NSColor(srgbRed: 1.0, green: 0.45, blue: 0.25, alpha: 0.35))
    blob(520, 40, 200, NSColor(srgbRed: 1.0, green: 0.62, blue: 0.15, alpha: 0.30))

    // Wave rings behind the app icon.
    for (i, r) in [70.0, 100.0, 130.0].enumerated() {
        let ring = NSBezierPath(ovalIn: CGRect(x: appX - r, y: y(iconY) - r, width: 2 * r, height: 2 * r))
        ring.lineWidth = 1.5
        NSColor(srgbRed: 1.0, green: 0.55, blue: 0.15, alpha: 0.22 - Double(i) * 0.06).setStroke()
        ring.stroke()
    }

    // Glass plates under both icons.
    for x in [appX, appsX] {
        let plate = NSBezierPath(roundedRect: CGRect(x: x - 78, y: y(iconY) - 92, width: 156, height: 164), xRadius: 30, yRadius: 30)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 22, color: NSColor(srgbRed: 0.6, green: 0.3, blue: 0, alpha: 0.18).cgColor)
        NSColor.white.withAlphaComponent(0.45).setFill()
        plate.fill()
        ctx.restoreGState()
        plate.lineWidth = 1
        NSColor.white.withAlphaComponent(0.9).setStroke()
        plate.stroke()
    }

    // Curved dashed arrow from the app to Applications.
    let start = CGPoint(x: appX + 92, y: y(iconY - 10))
    let end = CGPoint(x: appsX - 96, y: y(iconY - 10))
    let arrow = NSBezierPath()
    arrow.move(to: start)
    arrow.curve(to: end, controlPoint1: CGPoint(x: start.x + 30, y: start.y + 40), controlPoint2: CGPoint(x: end.x - 30, y: end.y + 40))
    arrow.lineWidth = 4
    arrow.lineCapStyle = .round
    arrow.setLineDash([2, 11], count: 2, phase: 0)
    let orange = NSColor(srgbRed: 0.98, green: 0.45, blue: 0.12, alpha: 0.9)
    orange.setStroke()
    arrow.stroke()
    let head = NSBezierPath()
    head.move(to: CGPoint(x: end.x - 13, y: end.y + 12))
    head.line(to: end)
    head.line(to: CGPoint(x: end.x - 16, y: end.y - 5))
    head.lineWidth = 4
    head.lineCapStyle = .round
    head.lineJoinStyle = .round
    head.stroke()

    // Text.
    func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, top: CGFloat) {
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
        let attr = NSAttributedString(string: s, attributes: [.font: rounded, .foregroundColor: color, .kern: size > 20 ? -0.4 : 0])
        let sz = attr.size()
        attr.draw(at: CGPoint(x: (W - sz.width) / 2, y: y(top) - sz.height))
    }
    let ink = NSColor(srgbRed: 0.30, green: 0.16, blue: 0.05, alpha: 1)
    text("YM Liquid", 30, .bold, ink, top: 34)
    text("Неофициальный клиент Яндекс Музыки", 13, .medium, ink.withAlphaComponent(0.6), top: 72)
    text("Перетащите приложение в папку «Программы»", 13, .semibold, ink.withAlphaComponent(0.75), top: 342)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let one = out.appendingPathComponent("dmg-bg.png")
let two = out.appendingPathComponent("dmg-bg@2x.png")
try render(scale: 1).write(to: one)
try render(scale: 2).write(to: two)

let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/tiffutil")
p.arguments = ["-cathidpicheck", one.path, two.path, "-out", out.appendingPathComponent("dmg-background.tiff").path]
try p.run()
p.waitUntilExit()
print(p.terminationStatus == 0 ? "build/dmg-background.tiff готов" : "tiffutil завершился с ошибкой")
