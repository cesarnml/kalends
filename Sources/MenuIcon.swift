// The two menu bar icons, drawn in code so they stay sharp at every size.
import AppKit

enum MenuIcon {
    static func image(_ style: IconStyle, _ date: Date, _ calendar: Calendar) -> NSImage {
        let number = "\(calendar.component(.day, from: date))"
        // "Fri", capitalized the way macOS writes it.
        let weekday = calendar.shortStandaloneWeekdaySymbols[calendar.component(.weekday, from: date) - 1]
        let image = NSImage(size: NSSize(width: style == .classic ? 20 : 19, height: 19), flipped: false) { rect in
            style == .classic ? classic(number, rect) : modern(number, weekday, rect)
            return true
        }
        image.accessibilityDescription = "Kalends, \(date.formatted(date: .complete, time: .omitted))"
        return image
    }

    private static let red = NSColor(srgbRed: 0.86, green: 0.2, blue: 0.16, alpha: 1)

    /// A page of a wall calendar: red top, two rings, the day.
    private static func classic(_ number: String, _ rect: NSRect) {
        let page = NSRect(x: 1, y: 0.5, width: 18, height: 16)
        let shape = NSBezierPath(roundedRect: page, xRadius: 1.8, yRadius: 1.8)
        NSGraphicsContext.saveGraphicsState()
        shape.addClip()
        NSColor.white.setFill(); page.fill()
        red.setFill(); NSRect(x: page.minX, y: page.maxY - 4.5, width: page.width, height: 4.5).fill()
        NSColor.black.withAlphaComponent(0.2).setFill(); NSRect(x: page.minX, y: page.maxY - 5, width: page.width, height: 0.5).fill()
        NSGraphicsContext.restoreGraphicsState()
        NSColor.black.withAlphaComponent(0.3).setStroke(); shape.lineWidth = 0.5; shape.stroke()
        for x in [5.5, 14.5] {
            let ring = NSBezierPath(roundedRect: NSRect(x: x - 0.9, y: 13.6, width: 1.8, height: 4.9), xRadius: 0.9, yRadius: 0.9)
            NSColor(white: 0.93, alpha: 1).setFill(); ring.fill()
            NSColor.black.withAlphaComponent(0.55).setStroke(); ring.lineWidth = 0.5; ring.stroke()
        }
        draw(number, .systemFont(ofSize: 10.5, weight: .bold), .black, centeredIn: NSRect(x: page.minX, y: page.minY, width: page.width, height: 11.2))
    }

    /// The Calendar icon in the Dock: a small red weekday over a big number.
    private static func modern(_ number: String, _ weekday: String, _ rect: NSRect) {
        let tile = NSRect(x: 0.5, y: 0.5, width: 18, height: 18)
        let shape = NSBezierPath(roundedRect: tile, xRadius: 4.3, yRadius: 4.3)
        NSColor.white.setFill(); shape.fill()
        NSColor.black.withAlphaComponent(0.18).setStroke(); shape.lineWidth = 0.5; shape.stroke()
        var size: CGFloat = 6.4
        // Some languages have longer short names.
        while size > 4, weekday.size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: .semibold)]).width > 15.5 { size -= 0.3 }
        draw(weekday, .systemFont(ofSize: size, weight: .semibold), red, centeredIn: NSRect(x: 0.5, y: 11.6, width: 18, height: 5.6))
        draw(number, .systemFont(ofSize: 12, weight: .regular), .black, centeredIn: NSRect(x: 0.5, y: 1.3, width: 18, height: 10.2))
    }

    /// Centers what is drawn (capitals and digits), not the line of text, which has room for tails below.
    private static func draw(_ text: String, _ font: NSFont, _ color: NSColor, centeredIn rect: NSRect) {
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let width = text.size(withAttributes: attributes).width
        text.draw(at: NSPoint(x: rect.midX - width / 2, y: rect.midY - font.capHeight / 2 + font.descender), withAttributes: attributes)
    }
}
