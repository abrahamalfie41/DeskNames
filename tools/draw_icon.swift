// Draws Resources/AppIcon.png: a screen showing three desktops, with a name tag.
//
//   swiftc tools/draw_icon.swift -o work/draw_icon && work/draw_icon Resources/AppIcon.png
//
// Follows the macOS icon grid: an 824x824 rounded tile centred in a 1024x1024 canvas.
import AppKit

let size: CGFloat = 1024
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
func rgb(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
}
func rr(_ r: NSRect, _ radius: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius) }
func shadowed(_ blur: CGFloat, _ dy: CGFloat, _ color: NSColor, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let s = NSShadow(); s.shadowBlurRadius = blur; s.shadowOffset = NSSize(width: 0, height: -dy); s.shadowColor = color; s.set()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

// Tile: soft violet gradient with a faint top highlight.
let tilePath = rr(tile, 185)
shadowed(30, 14, rgb(0x1A1060, 0.35)) { rgb(0x4A3AD0).setFill(); tilePath.fill() }
NSGradient(colors: [rgb(0x7B6CFA), rgb(0x5A47E8), rgb(0x3F2FC4)])!.draw(in: tilePath, angle: -90)
NSGraphicsContext.saveGraphicsState(); tilePath.addClip()
NSGradient(starting: rgb(0xFFFFFF, 0.14), ending: rgb(0xFFFFFF, 0))!.draw(in: NSRect(x: 100, y: 600, width: 824, height: 324), angle: -90)
NSGraphicsContext.restoreGraphicsState()

// Display: a white-framed screen showing three desktops, the middle one current.
let bezel = NSRect(x: 512 - 300, y: 450, width: 600, height: 370)
shadowed(34, 16, rgb(0x1A1060, 0.30)) { rgb(0xFFFFFF).setFill(); rr(bezel, 60).fill() }
let screen = bezel.insetBy(dx: 30, dy: 30)
NSGradient(starting: rgb(0xEEEBFF), ending: rgb(0xDCD6FF))!.draw(in: rr(screen, 32), angle: -90)
for i in 0..<3 {
    let w: CGFloat = 140, h: CGFloat = 150, gap: CGFloat = 26
    let x = screen.midX - 1.5 * w - gap + CGFloat(i) * (w + gap)
    let r = NSRect(x: x, y: screen.midY - h / 2, width: w, height: h)
    (i == 1 ? rgb(0x5A47E8) : rgb(0x5A47E8, 0.22)).setFill()
    rr(r, 20).fill()
}

// Tag: hangs below the screen on a short string, hole on the right.
NSGraphicsContext.saveGraphicsState()
let t = NSAffineTransform(); t.translateX(by: 500, yBy: 282); t.rotate(byDegrees: 9); t.concat()
let w: CGFloat = 400, h: CGFloat = 170, tip: CGFloat = 78, corner: CGFloat = 34
let tag = NSBezierPath()
tag.move(to: NSPoint(x: w / 2 - tip, y: h / 2))
tag.line(to: NSPoint(x: -w / 2 + corner, y: h / 2))
tag.appendArc(withCenter: NSPoint(x: -w / 2 + corner, y: h / 2 - corner), radius: corner, startAngle: 90, endAngle: 180)
tag.line(to: NSPoint(x: -w / 2, y: -h / 2 + corner))
tag.appendArc(withCenter: NSPoint(x: -w / 2 + corner, y: -h / 2 + corner), radius: corner, startAngle: 180, endAngle: 270)
tag.line(to: NSPoint(x: w / 2 - tip, y: -h / 2))
tag.line(to: NSPoint(x: w / 2, y: 0))
tag.close()
shadowed(28, 14, rgb(0x1A1060, 0.35)) { rgb(0xFFC23D).setFill(); tag.fill() }
NSGradient(starting: rgb(0xFFD873), ending: rgb(0xFFB21F))!.draw(in: tag, angle: -90)
let hole = NSPoint(x: w / 2 - 64, y: 0)
rgb(0x4A3AD0).setFill(); NSBezierPath(ovalIn: NSRect(x: hole.x - 20, y: hole.y - 20, width: 40, height: 40)).fill()
rgb(0x8A5A00, 0.6).setFill()
rr(NSRect(x: -w / 2 + 52, y: 12, width: 200, height: 34), 17).fill()
rr(NSRect(x: -w / 2 + 52, y: -46, width: 128, height: 34), 17).fill()
// String from the hole up to the bottom edge of the screen frame.
let inverse = t.copy() as! NSAffineTransform; inverse.invert()
let a = inverse.transform(NSPoint(x: 676, y: bezel.minY + 8))
let string = NSBezierPath()
string.move(to: hole)
string.curve(to: a, controlPoint1: NSPoint(x: hole.x + 30, y: hole.y + 60), controlPoint2: NSPoint(x: a.x + 10, y: a.y - 50))
string.lineWidth = 14; string.lineCapStyle = .round
rgb(0xFFFFFF).setStroke(); string.stroke()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
