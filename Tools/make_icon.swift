// Draws the Clack app icon (the keycap pet on a keyboard-case tile) and writes an .iconset.
// Usage: swift Tools/make_icon.swift <output.iconset>
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Clack.iconset"
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)

func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

func draw(size: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let k = CGFloat(size) / 1024
    ctx.scaleBy(x: k, y: k)
    // Flip so y grows downward, like the pet's SVG coordinates.
    ctx.translateBy(x: 0, y: 1024); ctx.scaleBy(x: 1, y: -1)

    // Tile: macOS icon grid (824 pt squircle inside 1024 canvas)
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: color(0x3B5BE0), ending: color(0x1E2F86))!.draw(in: tile, angle: -90)

    // Pet: 160 x 170 design units, scaled into the tile
    ctx.saveGState()
    let s: CGFloat = 3.9
    ctx.translateBy(x: 512 - 80 * s, y: 512 - 95 * s)
    ctx.scaleBy(x: s, y: s)
    let ink = color(0x2B220D), top = color(0xF6C843), side = color(0xD6A21C)
    color(0x000000, 0.22).setFill(); NSBezierPath(ovalIn: NSRect(x: 30, y: 152, width: 100, height: 14)).fill()
    side.setFill()
    NSBezierPath(roundedRect: NSRect(x: 50, y: 144, width: 20, height: 14), xRadius: 7, yRadius: 7).fill()
    NSBezierPath(roundedRect: NSRect(x: 90, y: 144, width: 20, height: 14), xRadius: 7, yRadius: 7).fill()
    NSBezierPath(roundedRect: NSRect(x: 22, y: 46, width: 116, height: 104), xRadius: 24, yRadius: 24).fill()
    top.setFill(); NSBezierPath(roundedRect: NSRect(x: 33, y: 50, width: 94, height: 82), xRadius: 18, yRadius: 18).fill()
    ink.setFill()
    NSBezierPath(ovalIn: NSRect(x: 58, y: 77, width: 12, height: 12)).fill()
    NSBezierPath(ovalIn: NSRect(x: 90, y: 77, width: 12, height: 12)).fill()
    color(0xFF6B6B, 0.4).setFill()
    NSBezierPath(ovalIn: NSRect(x: 45, y: 93, width: 14, height: 12)).fill()
    NSBezierPath(ovalIn: NSRect(x: 101, y: 93, width: 14, height: 12)).fill()
    let smile = NSBezierPath()
    smile.move(to: NSPoint(x: 67, y: 101))
    smile.curve(to: NSPoint(x: 93, y: 101), controlPoint1: NSPoint(x: 72, y: 112), controlPoint2: NSPoint(x: 88, y: 112))
    smile.lineWidth = 5; smile.lineCapStyle = .round; ink.setStroke(); smile.stroke()
    // sound waves
    color(0xFFFFFF, 0.85).setStroke()
    for (i, r) in [CGFloat(14), 26].enumerated() {
        let w = NSBezierPath()
        w.appendArc(withCenter: NSPoint(x: 140, y: 40), radius: r, startAngle: -60, endAngle: 30)
        w.lineWidth = 6 - CGFloat(i); w.lineCapStyle = .round; w.stroke()
    }
    ctx.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

for (name, px) in [("16x16", 16), ("16x16@2x", 32), ("32x32", 32), ("32x32@2x", 64), ("128x128", 128),
                   ("128x128@2x", 256), ("256x256", 256), ("256x256@2x", 512), ("512x512", 512), ("512x512@2x", 1024)] {
    let data = draw(size: px).representation(using: .png, properties: [:])!
    try! data.write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}
print("Wrote \(out)")
