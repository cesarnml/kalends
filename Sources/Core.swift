// Dates, weeks and clocks. No screens and no calendar access here, so all of it can be tested.
import Foundation

enum Grid {
    static func calendar(firstWeekday: Int? = nil, timeZone: TimeZone = .autoupdatingCurrent) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = .autoupdatingCurrent
        calendar.timeZone = timeZone
        calendar.firstWeekday = firstWeekday ?? Calendar.autoupdatingCurrent.firstWeekday
        return calendar
    }

    /// The first day of the week that `date` is in.
    static func weekStart(_ date: Date, _ calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let back = (calendar.component(.weekday, from: day) - calendar.firstWeekday + 7) % 7
        return add(-back, to: day, calendar)
    }

    static func add(_ days: Int, to date: Date, _ calendar: Calendar) -> Date {
        calendar.startOfDay(for: calendar.date(byAdding: .day, value: days, to: date) ?? date)
    }

    static func monthStart(_ date: Date, _ calendar: Calendar) -> Date {
        calendar.startOfDay(for: calendar.dateInterval(of: .month, for: date)?.start ?? date)
    }

    /// Six weeks, always, so the calendar keeps its height from month to month.
    static func month(_ date: Date, _ calendar: Calendar) -> [Date] {
        run(42, from: weekStart(monthStart(date, calendar), calendar), calendar)
    }

    /// The week `date` is in and the one after.
    static func twoWeeks(_ date: Date, _ calendar: Calendar) -> [Date] {
        run(14, from: weekStart(date, calendar), calendar)
    }

    private static func run(_ count: Int, from start: Date, _ calendar: Calendar) -> [Date] {
        (0..<count).map { add($0, to: start, calendar) }
    }

    /// The ISO week number. A week belongs to the year its Thursday is in, and any seven days hold exactly one Thursday,
    /// so this works whichever day the week starts on.
    static func weekNumber(_ week: [Date], _ calendar: Calendar) -> Int {
        guard let thursday = week.first(where: { calendar.component(.weekday, from: $0) == 5 }) else { return 0 }
        return ((calendar.ordinality(of: .day, in: .year, for: thursday) ?? 1) - 1) / 7 + 1
    }

    /// The days an event touches. One that ends at midnight doesn't touch the day that starts then.
    static func days(from start: Date, to end: Date, _ calendar: Calendar) -> [Date] {
        var day = calendar.startOfDay(for: start), days = [day]
        while true {
            day = add(1, to: day, calendar)
            guard day < end, days.count < 400 else { return days }
            days.append(day)
        }
    }
}

// MARK: - World clocks

struct City: Codable, Hashable, Identifiable {
    var name: String
    var zone: String
    /// For the weather.
    var latitude: Double?
    var longitude: Double?

    var id: String { "\(name)|\(zone)" }
    var timeZone: TimeZone { TimeZone(identifier: zone) ?? .gmt }
    var place: (latitude: Double, longitude: Double)? {
        if let latitude, let longitude { return (latitude, longitude) }
        return nil
    }
    var isUTC: Bool { zone == "UTC" }

    /// As many as fit beside the calendar with room left for events.
    static let most = 8
    static let utc = City(name: "UTC", zone: "UTC")
    /// The city macOS's own time zone is named after comes first, for its weather.
    static func starters(home: String = TimeZone.autoupdatingCurrent.identifier) -> [City] {
        (home.contains("/") && !others.contains { $0.zone == home } ? [ofZone(home)] : []) + others
    }
    private static let others = [
        utc,
        City(name: "London", zone: "Europe/London", latitude: 51.5074, longitude: -0.1278),
        City(name: "Munich", zone: "Europe/Berlin", latitude: 48.1374, longitude: 11.5755),
        City(name: "New York", zone: "America/New_York", latitude: 40.7128, longitude: -74.0060),
    ]

    /// "Asia/Ho_Chi_Minh" is "Ho Chi Minh".
    static func name(ofZone id: String) -> String {
        (id.split(separator: "/").last.map(String.init) ?? id).replacingOccurrences(of: "_", with: " ")
    }

    static func ofZone(_ id: String) -> City {
        let place = places[id]
        return City(name: name(ofZone: id), zone: id, latitude: place?.0, longitude: place?.1)
    }

    /// macOS's list of time zones says where each one's city is, such as "+1345+10031" for Bangkok.
    private static let places: [String: (Double, Double)] = {
        let text = (try? String(contentsOfFile: "/usr/share/zoneinfo/zone.tab", encoding: .utf8)) ?? ""
        var places: [String: (Double, Double)] = [:]
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            let parts = line.split(separator: "\t")
            guard parts.count >= 3, let split = parts[1].dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }),
                  let latitude = degrees(parts[1][..<split], whole: 2), let longitude = degrees(parts[1][split...], whole: 3) else { continue }
            places[String(parts[2])] = (latitude, longitude)
        }
        return places
    }()

    /// "+1345" is 13 degrees and 45 minutes. Seconds may follow.
    private static func degrees(_ text: Substring, whole: Int) -> Double? {
        let digits = text.dropFirst()
        guard let degrees = Double(digits.prefix(whole)), let minutes = Double(digits.dropFirst(whole).prefix(2)) else { return nil }
        let size = degrees + minutes / 60 + (Double(digits.dropFirst(whole + 2)) ?? 0) / 3600
        return text.hasPrefix("-") ? -size : size
    }

    /// Cities macOS knows without going online: one or two for each time zone.
    static func offline(matching text: String) -> [City] {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return [] }
        let places = TimeZone.knownTimeZoneIdentifiers.filter { $0.contains("/") }.map(ofZone)
        let names = ([utc] + places).filter { $0.name.range(of: text, options: [.caseInsensitive, .diacriticInsensitive, .anchored]) != nil }
        return Array(names.prefix(6))
    }
}

struct ClockReading: Equatable {
    var time: String
    /// "Thu", when it's another day there.
    var day: String?
    var gap: String
    /// The gap on the chosen day, when clocks change before then and it will be different.
    var gapThen: String?
    /// A weekday between 8 AM and 6 PM there. UTC isn't a place, so it's always awake.
    var awake: Bool

    init(_ city: City, now: Date, chosen: Date, home: TimeZone, locale: Locale = .autoupdatingCurrent) {
        let there = Grid.calendar(timeZone: city.timeZone), here = Grid.calendar(timeZone: home)
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = city.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        time = formatter.string(from: now)

        let a = there.dateComponents([.year, .month, .day], from: now), b = here.dateComponents([.year, .month, .day], from: now)
        if a != b { formatter.setLocalizedDateFormatFromTemplate("EEE"); day = formatter.string(from: now) }

        gap = Self.gap(at: now, city.timeZone, home)
        if !here.isDate(chosen, inSameDayAs: now) {
            let noon = here.date(bySettingHour: 12, minute: 0, second: 0, of: chosen) ?? chosen
            let then = Self.gap(at: noon, city.timeZone, home)
            if then != gap { gapThen = then }
        }
        let hour = there.component(.hour, from: now)
        awake = city.isUTC || ((8..<18).contains(hour) && !there.isDateInWeekend(now))
    }

    static func gap(at date: Date, _ zone: TimeZone, _ home: TimeZone) -> String {
        let minutes = (zone.secondsFromGMT(for: date) - home.secondsFromGMT(for: date)) / 60
        guard minutes != 0 else { return "same" }
        let size = abs(minutes), rest = size % 60
        return (minutes < 0 ? "−" : "+") + "\(size / 60)" + (rest == 0 ? "" : ":" + (rest < 10 ? "0" : "") + "\(rest)") + "h"
    }
}
