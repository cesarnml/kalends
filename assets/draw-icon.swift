// Draws the app icon: swift assets/draw-icon.swift assets/AppIcon.png
// A wall calendar on the kalends, the 1st. The corner that's about to be torn off is the gold of the chosen day.
import AppKit

let side = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
func text(_ string: String, _ font: NSFont, _ color: NSColor, _ x: CGFloat, _ y: CGFloat, kern: CGFloat = 0) {
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: kern]
    let width = string.size(withAttributes: attributes).width - kern
    string.draw(at: NSPoint(x: x - width / 2, y: y - font.capHeight / 2 + font.descender), withAttributes: attributes)
}
func shadow(_ blur: CGFloat, _ y: CGFloat, _ alpha: CGFloat) {
    let s = NSShadow(); s.shadowBlurRadius = blur; s.shadowOffset = NSSize(width: 0, height: y); s.shadowColor = .black.withAlphaComponent(alpha); s.set()
}

let page = NSRect(x: 100, y: 100, width: 824, height: 824)
let shape = NSBezierPath(roundedRect: page, xRadius: 186, yRadius: 186)
NSGraphicsContext.saveGraphicsState(); shadow(28, -12, 0.35); NSColor.white.setFill(); shape.fill(); NSGraphicsContext.restoreGraphicsState()
NSGraphicsContext.saveGraphicsState()
shape.addClip()
NSGradient(colors: [rgb(0xFFFFFF), rgb(0xECEAE6)])!.draw(in: page, angle: -90)
let head = NSRect(x: 100, y: 654, width: 824, height: 270)
NSGradient(colors: [rgb(0xC42D2D), rgb(0x8E1C1C)])!.draw(in: head, angle: -90)
rgb(0x000000, 0.22).setFill(); NSRect(x: 100, y: 646, width: 824, height: 8).fill()
rgb(0xFFFFFF, 0.25).setFill(); NSRect(x: 100, y: 918, width: 824, height: 6).fill()
text("KAL", NSFont(name: "LucidaGrande-Bold", size: 150) ?? .boldSystemFont(ofSize: 150), .white, 512, 756, kern: 14)
text("1", NSFont(name: "LucidaGrande-Bold", size: 470) ?? .boldSystemFont(ofSize: 470), rgb(0x3F5654), 500, 384)
// The turned corner
let fold: CGFloat = 250, x = page.maxX, y = page.minY
let under = NSBezierPath(); under.move(to: NSPoint(x: x - fold, y: y)); under.line(to: NSPoint(x: x, y: y)); under.line(to: NSPoint(x: x, y: y + fold)); under.close()
rgb(0xC9C5BE).setFill(); under.fill()
let flap = NSBezierPath(); flap.move(to: NSPoint(x: x - fold, y: y))
flap.curve(to: NSPoint(x: x - fold + 26, y: y + fold - 26), controlPoint1: NSPoint(x: x - fold + 30, y: y + 90), controlPoint2: NSPoint(x: x - fold + 34, y: y + 170))
flap.curve(to: NSPoint(x: x, y: y + fold), controlPoint1: NSPoint(x: x - 170, y: y + fold - 34), controlPoint2: NSPoint(x: x - 90, y: y + fold - 30)); flap.close()
NSGraphicsContext.saveGraphicsState(); shadow(30, 6, 0.45); rgb(0xE0A63A).setFill(); flap.fill(); NSGraphicsContext.restoreGraphicsState()
NSGradient(colors: [rgb(0xF8D57A), rgb(0xD6942A)])!.draw(in: flap, angle: -45)
NSGraphicsContext.restoreGraphicsState()
for ringX in [290.0, 734] {
    let ring = NSBezierPath(roundedRect: NSRect(x: ringX - 21, y: 838, width: 42, height: 128), xRadius: 21, yRadius: 21)
    NSGraphicsContext.saveGraphicsState(); shadow(10, -5, 0.5); rgb(0xDDDDDD).setFill(); ring.fill(); NSGraphicsContext.restoreGraphicsState()
    NSGradient(colors: [rgb(0xA8A8A8), rgb(0xFFFFFF), rgb(0xB5B5B5)])!.draw(in: ring, angle: 0)
}
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
