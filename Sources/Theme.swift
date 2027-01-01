// A theme colors the whole calendar. Red is the first; the rest go in the same list.
import SwiftUI

struct Theme {
    var header: [Color], headerText: Color
    var cell: Color, number: Color, line: Color
    var outside: Color, outsideNumber: Color, outsideLine: Color
    var week: Color, weekNumber: Color
    var today: Color
    var chosen: [Color], chosenEdge: Color, chosenNumber: Color, chosenToday: Color
    var panel: Color, panelTop: Color, panelLine: Color, panelText: Color, panelFaint: Color

    static func red(dark: Bool) -> Theme {
        Theme(
            header: [Color(hex: 0xA32626), Color(hex: 0x8E2020)], headerText: .white,
            cell: Color(hex: dark ? 0x232323 : 0xFFFFFF), number: Color(hex: dark ? 0xA9C4C0 : 0x56706E), line: Color(hex: dark ? 0x4A4A4A : 0x3C3C3C),
            outside: Color(hex: dark ? 0x191919 : 0xD9D9D9), outsideNumber: Color(hex: dark ? 0x555555 : 0xB4B4B4), outsideLine: Color(hex: dark ? 0x232323 : 0xFFFFFF),
            week: Color(hex: dark ? 0x2C2C2C : 0xE2E2E2), weekNumber: Color(hex: dark ? 0x9A9A9A : 0x6E6E6E),
            today: Color(hex: dark ? 0xFF5A4D : 0xC4161C),
            chosen: [Color(hex: 0xF3C65B), Color(hex: 0xD9982C)], chosenEdge: Color(hex: 0x5E3D0A), chosenNumber: Color(hex: 0x3A3226), chosenToday: Color(hex: 0xB0120F),
            panel: Color(hex: 0x262626), panelTop: Color(hex: 0x2F2F2F), panelLine: Color(hex: 0x484848), panelText: Color(hex: 0xEDEDED), panelFaint: Color(hex: 0xA6A6A6))
    }
}

extension Color {
    init(hex: Int) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}
