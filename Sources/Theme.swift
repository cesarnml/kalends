// A theme colors the whole calendar, every month of it. Red is the original.
import SwiftUI

enum ThemeName: String, CaseIterable {
    case red, midnight, forest, ocean, grape, graphite, paper
    var title: String { rawValue.capitalized }
}

struct Theme {
    var header: [Color], headerText: Color
    var number: Color, today: Color
    var chosen: [Color], chosenEdge: Color, chosenNumber: Color, chosenToday: Color
    // The same in every theme, unless it says otherwise.
    var cell: Color, line: Color
    var outside: Color, outsideNumber: Color, outsideLine: Color
    var week: Color, weekNumber: Color
    var panel = Color(hex: 0x262626), panelTop = Color(hex: 0x2F2F2F), panelLine = Color(hex: 0x484848)
    var panelText = Color(hex: 0xEDEDED), panelFaint = Color(hex: 0xA6A6A6)
    var panelIsDark = true, headerIsDark = true
    /// How far along the brushed day's shading the flat color is.
    var flatness: CGFloat = 0.5

    /// A flat color from the brushed day's shading, strong enough to see on white and light enough to read on.
    var chosenFlat: Color {
        let (a, b) = (NSColor(chosen[0]), NSColor(chosen[1]))
        return Color(nsColor: a.blended(withFraction: flatness, of: b) ?? a)
    }

    /// Colors come in pairs: for white days, then for dark ones.
    private init(dark: Bool, header: (Int, Int), text: Int = 0xFFFFFF, number: (Int, Int), today: (Int, Int), chosen: (Int, Int), edge: Int, chosenNumber: Int, chosenToday: Int) {
        func pick(_ pair: (Int, Int)) -> Color { Color(hex: dark ? pair.1 : pair.0) }
        self.header = [Color(hex: header.0), Color(hex: header.1)]
        headerText = Color(hex: text)
        headerIsDark = text == 0xFFFFFF
        self.number = pick(number)
        self.today = pick(today)
        self.chosen = [Color(hex: chosen.0), Color(hex: chosen.1)]
        chosenEdge = Color(hex: edge)
        self.chosenNumber = Color(hex: chosenNumber)
        self.chosenToday = Color(hex: chosenToday)
        cell = pick((0xFFFFFF, 0x232323)); line = pick((0x3C3C3C, 0x4A4A4A))
        outside = pick((0xD9D9D9, 0x191919)); outsideNumber = pick((0xB4B4B4, 0x555555)); outsideLine = pick((0xFFFFFF, 0x232323))
        week = pick((0xE2E2E2, 0x2C2C2C)); weekNumber = pick((0x6E6E6E, 0x9A9A9A))
    }

    static func named(_ name: ThemeName, dark: Bool) -> Theme {
        switch name {
        case .red:
            return Theme(dark: dark, header: (0xA32626, 0x8E2020), number: (0x56706E, 0xA9C4C0), today: (0xC4161C, 0xFF5A4D),
                         chosen: (0xF3C65B, 0xD9982C), edge: 0x5E3D0A, chosenNumber: 0x3A3226, chosenToday: 0xA3100D)
        case .midnight:  // moonlight on navy
            var t = Theme(dark: dark, header: (0x24386B, 0x172449), number: (0x4A5878, 0xAFBEDD), today: (0x2451C7, 0x86AAFF),
                          chosen: (0xE6ECF8, 0xB4C3E0), edge: 0x2B3A5E, chosenNumber: 0x26304A, chosenToday: 0x1C3FA8)
            (t.panel, t.panelTop, t.panelLine) = (Color(hex: 0x1A2136), Color(hex: 0x212A44), Color(hex: 0x3A4668))
            t.flatness = 1  // Any paler and it looks like a day of another month.
            return t
        case .forest:  // moss and old brass
            var t = Theme(dark: dark, header: (0x2F6B45, 0x214E32), number: (0x4F6A55, 0xAACBB1), today: (0xB04A12, 0xFF9A5C),
                          chosen: (0xDCD48A, 0xB3A64A), edge: 0x4A4415, chosenNumber: 0x33341C, chosenToday: 0x85340A)
            (t.panel, t.panelTop, t.panelLine) = (Color(hex: 0x1D2820), Color(hex: 0x25332A), Color(hex: 0x40523F))
            return t
        case .ocean:  // coral on teal
            var t = Theme(dark: dark, header: (0x14707C, 0x0E525C), number: (0x42686E, 0x9FCDD3), today: (0xC43D2B, 0xFF8674),
                          chosen: (0xFFB59B, 0xF08567), edge: 0x7A2E1B, chosenNumber: 0x40221A, chosenToday: 0x8A170A)
            (t.panel, t.panelTop, t.panelLine) = (Color(hex: 0x16272B), Color(hex: 0x1D3338), Color(hex: 0x365158))
            return t
        case .grape:  // pink on purple
            var t = Theme(dark: dark, header: (0x69398C, 0x4C2769), number: (0x6A5A78, 0xC9B6DB), today: (0xB01C74, 0xFF7CC4),
                          chosen: (0xF9C6E4, 0xE08FC0), edge: 0x6B2450, chosenNumber: 0x40203A, chosenToday: 0x8C0F58)
            (t.panel, t.panelTop, t.panelLine) = (Color(hex: 0x261D2E), Color(hex: 0x31263B), Color(hex: 0x50405F))
            return t
        case .graphite:  // no color but today's
            var t = Theme(dark: dark, header: (0x555759, 0x3B3D3F), number: (0x5C5E60, 0xC4C6C8), today: (0x0A62D0, 0x6CB0FF),
                         chosen: (0xEFF0F1, 0xBFC2C5), edge: 0x3F4244, chosenNumber: 0x2B2D2F, chosenToday: 0x0A4DA6)
            t.flatness = 1
            return t
        case .paper:  // ink on a desk pad, with the chosen day in red pencil
            var t = Theme(dark: dark, header: dark ? (0x54463A, 0x3D3229) : (0xF3EAD6, 0xE4D7BB), text: dark ? 0xFFFFFF : 0x4B3B28, number: (0x5B4D3C, 0xD8CBB2), today: (0xBE2B22, 0xFF7A68),
                          chosen: (0xF4B7A8, 0xE08C79), edge: 0x8C2E20, chosenNumber: 0x43231C, chosenToday: 0x86120A)
            if dark {
                (t.panel, t.panelTop, t.panelLine) = (Color(hex: 0x29231D), Color(hex: 0x352D25), Color(hex: 0x54483B))
            } else {
                (t.cell, t.outside, t.outsideNumber, t.outsideLine) = (Color(hex: 0xFFFCF4), Color(hex: 0xE9E1CF), Color(hex: 0xBFB297), Color(hex: 0xFFFCF4))
                (t.week, t.weekNumber, t.line) = (Color(hex: 0xEFE6D2), Color(hex: 0x7A6B53), Color(hex: 0x8A7A5E))
                (t.panel, t.panelTop, t.panelLine) = (Color(hex: 0xFBF5E7), Color(hex: 0xF0E6D0), Color(hex: 0xCDBE9F))
                (t.panelText, t.panelFaint, t.panelIsDark) = (Color(hex: 0x3D3122), Color(hex: 0x7A6A50), false)
            }
            return t
        }
    }
}

extension Color {
    init(hex: Int) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}

/// A theme in miniature, for Settings.
struct ThemeSwatch: View {
    let theme: Theme, style: DayStyle, chosen: Bool
    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: theme.header, startPoint: .top, endPoint: .bottom).frame(height: 10)
            ZStack(alignment: .topLeading) {
                theme.cell
                ChosenDay(theme: theme, style: style, s: 0.5).frame(width: 17, height: 14).padding(.top, 4).padding(.leading, 11)
            }
        }
        .frame(width: 39, height: 32)
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.black.opacity(0.3), lineWidth: 0.5))
        .padding(3)
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.accentColor, lineWidth: chosen ? 2 : 0))
    }
}
