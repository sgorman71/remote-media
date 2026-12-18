import AppKit
import Foundation

// Original vector artwork; reproducible using only the macOS SDK.
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for size in [16, 32, 64, 128, 256, 512, 1024] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let transform = NSAffineTransform()
    transform.scale(by: CGFloat(size) / 1024)
    transform.concat()
    let background = NSBezierPath(roundedRect: NSRect(x: 36, y: 36, width: 952, height: 952), xRadius: 214, yRadius: 214)
    NSGradient(starting: NSColor(calibratedWhite: 0.18, alpha: 1), ending: NSColor(calibratedWhite: 0.035, alpha: 1))!
        .draw(in: background, angle: -90)
    let panel = NSBezierPath(roundedRect: NSRect(x: 170, y: 195, width: 400, height: 635), xRadius: 70, yRadius: 70)
    NSColor(calibratedRed: 0.16, green: 0.68, blue: 0.92, alpha: 1).setFill(); panel.fill()
    let speaker = NSBezierPath(ovalIn: NSRect(x: 227, y: 250, width: 286, height: 286))
    NSColor(calibratedWhite: 0.065, alpha: 1).setFill(); speaker.fill()
    NSColor.white.withAlphaComponent(0.9).setStroke()
    let ring = NSBezierPath(ovalIn: NSRect(x: 273, y: 296, width: 194, height: 194)); ring.lineWidth = 14; ring.stroke()
    NSColor.white.setFill(); NSBezierPath(ovalIn: NSRect(x: 328, y: 650, width: 86, height: 86)).fill()
    let remote = NSBezierPath(roundedRect: NSRect(x: 598, y: 275, width: 235, height: 470), xRadius: 90, yRadius: 90)
    NSColor(calibratedWhite: 0.94, alpha: 1).setFill(); remote.fill()
    NSColor(calibratedWhite: 0.09, alpha: 1).setFill()
    let play = NSBezierPath(); play.move(to: NSPoint(x: 676, y: 502)); play.line(to: NSPoint(x: 676, y: 609)); play.line(to: NSPoint(x: 759, y: 555)); play.close(); play.fill()
    NSBezierPath(roundedRect: NSRect(x: 664, y: 391, width: 104, height: 18), xRadius: 9, yRadius: 9).fill()
    NSBezierPath(roundedRect: NSRect(x: 707, y: 348, width: 18, height: 104), xRadius: 9, yRadius: 9).fill()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent("\(size).png"))
}
