// Draws the 1024x1024 app icon to the path given as the first argument.
// Usage: swift icon/make_icon.swift icon/icon_1024.png

import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.dropFirst().first ?? "icon_1024.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

// Standard macOS icon grid: 824pt body centered on a 1024 canvas.
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

// Drop shadow + bezel.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
color(0x0c0c12).setFill()
bodyPath.fill()
ctx.restoreGState()
NSGradient(starting: color(0x23232f), ending: color(0x08080c))!.draw(in: bodyPath, angle: -90)

// Thin rim highlight.
color(0xffffff, 0.08).setStroke()
let rim = NSBezierPath(roundedRect: body.insetBy(dx: 2, dy: 2), xRadius: 183, yRadius: 183)
rim.lineWidth = 4
rim.stroke()

// "Screen" area inside the bezel.
let inset: CGFloat = 56
let screen = body.insetBy(dx: inset, dy: inset)
let menuBarHeight: CGFloat = 92

// Menu bar items (little pills on the black strip).
let barMidY = screen.maxY - menuBarHeight / 2
color(0xffffff, 0.85).setFill()
NSBezierPath(ovalIn: NSRect(x: screen.minX + 22, y: barMidY - 14, width: 28, height: 28)).fill()
color(0xffffff, 0.45).setFill()
for (x, w) in [(74.0, 78.0), (168.0, 58.0), (242.0, 66.0)] {
    NSBezierPath(roundedRect: NSRect(x: screen.minX + x, y: barMidY - 9, width: w, height: 18),
                 xRadius: 9, yRadius: 9).fill()
}
for x in [screen.maxX - 150, screen.maxX - 104, screen.maxX - 58] {
    NSBezierPath(roundedRect: NSRect(x: x, y: barMidY - 11, width: 30, height: 22),
                 xRadius: 7, yRadius: 7).fill()
}

// The app's content: all four corners rounded, starting below the menu bar.
let content = NSRect(x: screen.minX, y: screen.minY,
                     width: screen.width, height: screen.height - menuBarHeight)
let contentPath = NSBezierPath(roundedRect: content, xRadius: 96, yRadius: 96)
NSGradient(colors: [color(0x5b6cff), color(0x8a5cff), color(0xd46bff)],
           atLocations: [0, 0.55, 1], colorSpace: .sRGB)!.draw(in: contentPath, angle: -60)

// Soft wallpaper-like swoosh.
ctx.saveGState()
contentPath.addClip()
let swoosh = NSBezierPath()
swoosh.move(to: NSPoint(x: content.minX - 40, y: content.minY + 120))
swoosh.curve(to: NSPoint(x: content.maxX + 40, y: content.maxY - 60),
             controlPoint1: NSPoint(x: content.minX + 260, y: content.minY + 80),
             controlPoint2: NSPoint(x: content.maxX - 280, y: content.maxY - 260))
swoosh.lineWidth = 70
color(0xffffff, 0.16).setStroke()
swoosh.stroke()
swoosh.lineWidth = 10
color(0xffffff, 0.45).setStroke()
swoosh.stroke()
ctx.restoreGState()

// Small window inside the content, to read as "an app".
let win = NSRect(x: content.minX + 70, y: content.minY + 80, width: content.width - 140, height: content.height - 170)
let winPath = NSBezierPath(roundedRect: win, xRadius: 40, yRadius: 40)
color(0xffffff, 0.18).setFill()
winPath.fill()
for (i, c) in [0xff5f57, 0xfebc2e, 0x28c840].enumerated() {
    color(UInt32(c)).setFill()
    NSBezierPath(ovalIn: NSRect(x: win.minX + 34 + CGFloat(i) * 40, y: win.maxY - 56, width: 26, height: 26)).fill()
}

NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
