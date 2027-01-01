// What the user has chosen, kept in UserDefaults.
import AppKit
import Carbon

enum IconStyle: String, CaseIterable {
    case classic, modern, classicMono, modernMono
    var isModern: Bool { self == .modern || self == .modernMono }
    var isMono: Bool { self == .classicMono || self == .modernMono }
    var title: String { (isModern ? "Weekday and number" : "Classic") + (isMono ? ", monochrome" : "") }
}
enum Paper: String, CaseIterable { case white, dark, system }
/// How the chosen day stands out. Brushed is the original's.
enum DayStyle: String, CaseIterable {
    case solid, outline, brushed
    var title: String { rawValue.capitalized }
}

struct Shortcut: Codable, Equatable {
    var code: Int
    /// NSEvent modifier flags.
    var modifiers: UInt
    /// What the key prints, such as "K".
    var key: String

    static let original = Shortcut(code: kVK_ANSI_K, modifiers: NSEvent.ModifierFlags([.shift, .command]).rawValue, key: "K")

    var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }
    var title: String {
        (flags.contains(.control) ? "⌃" : "") + (flags.contains(.option) ? "⌥" : "")
            + (flags.contains(.shift) ? "⇧" : "") + (flags.contains(.command) ? "⌘" : "") + key
    }
    var carbonModifiers: UInt32 {
        UInt32((flags.contains(.control) ? controlKey : 0) | (flags.contains(.option) ? optionKey : 0)
            | (flags.contains(.shift) ? shiftKey : 0) | (flags.contains(.command) ? cmdKey : 0))
    }
}

final class Preferences: ObservableObject {
    static let scales: ClosedRange<Double> = 0.85...2.2
    private let store: UserDefaults

    @Published var icon: IconStyle { didSet { store.set(icon.rawValue, forKey: "icon") } }
    @Published var paper: Paper { didSet { store.set(paper.rawValue, forKey: "paper") } }
    @Published var theme: ThemeName { didSet { store.set(theme.rawValue, forKey: "theme") } }
    @Published var dayStyle: DayStyle { didSet { store.set(dayStyle.rawValue, forKey: "dayStyle") } }
    @Published var showsWeather: Bool { didSet { store.set(showsWeather, forKey: "weather") } }
    @Published var unit: TemperatureUnit { didSet { store.set(unit.rawValue, forKey: "unit") } }
    /// The calendar the last typed event went to.
    @Published var addsTo: String? { didSet { store.set(addsTo, forKey: "addsTo") } }
    /// 1 is Sunday, as in Calendar. 0 follows macOS.
    @Published var firstWeekday: Int { didSet { store.set(firstWeekday, forKey: "firstWeekday") } }
    @Published var compact: Bool { didSet { store.set(compact, forKey: "compact") } }
    @Published var scale: Double { didSet { store.set(scale, forKey: "scale") } }
    /// The most this screen has room for. Not saved, so a small screen doesn't shrink the calendar on a big one.
    @Published var roomFor = scales.upperBound
    /// The scale to draw at.
    var size: Double { min(scale, roomFor) }
    @Published var hiddenCalendars: Set<String> { didSet { store.set(Array(hiddenCalendars), forKey: "hiddenCalendars") } }
    @Published var cities: [City] { didSet { save(cities, "cities") } }
    /// Nil when the user has cleared it.
    @Published var shortcut: Shortcut? { didSet { save(shortcut, "shortcut") } }

    init(_ store: UserDefaults = .standard) {
        self.store = store
        func load<T: Decodable>(_ key: String) -> T? { store.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
        icon = IconStyle(rawValue: store.string(forKey: "icon") ?? "") ?? .classic
        paper = Paper(rawValue: store.string(forKey: "paper") ?? "") ?? .white
        theme = ThemeName(rawValue: store.string(forKey: "theme") ?? "") ?? .red
        dayStyle = DayStyle(rawValue: store.string(forKey: "dayStyle") ?? "") ?? .solid
        showsWeather = store.object(forKey: "weather") as? Bool ?? true
        unit = TemperatureUnit(rawValue: store.string(forKey: "unit") ?? "") ?? .system
        addsTo = store.string(forKey: "addsTo")
        firstWeekday = (0...7).contains(store.integer(forKey: "firstWeekday")) ? store.integer(forKey: "firstWeekday") : 0
        compact = store.bool(forKey: "compact")
        let scale = store.double(forKey: "scale")
        self.scale = Self.scales.contains(scale) ? scale : 1
        hiddenCalendars = Set(store.stringArray(forKey: "hiddenCalendars") ?? [])
        cities = load("cities") ?? City.starters()
        // "null" is a cleared shortcut. Nothing saved means it was never changed.
        shortcut = store.data(forKey: "shortcut") == nil ? .original : load("shortcut")
    }

    private func save<T: Encodable>(_ value: T, _ key: String) { store.set(try? JSONEncoder().encode(value), forKey: key) }

    var calendar: Calendar { Grid.calendar(firstWeekday: firstWeekday == 0 ? nil : firstWeekday) }
}
