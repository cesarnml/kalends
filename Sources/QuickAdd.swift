// Turns a typed line, such as "Call with Luca Tue 3pm Munich", into an event. English only.
import Foundation

struct Draft: Equatable {
    var title: String
    var start: Date
    /// For an all-day event, the start of its last day.
    var end: Date
    var allDay: Bool
    /// Set when the time was typed as another city's.
    var city: City?
}

enum QuickAdd {
    static func read(_ text: String, chosen: Date, now: Date, cities: [City], calendar home: Calendar, locale: Locale = .autoupdatingCurrent) -> Draft? {
        var line = Line(text)
        let part = partOfDay(&line)
        let clock = time(&line, cities, part)
        if clock == nil, let wait = delay(&line) {
            let length = line.take(#"(?<!\S)for\s+"# + lengthPattern, if: { length($0) != nil }).flatMap(length)  // "Nap in 2 hours for 30 min"
            let title = line.title
            let start = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.up) * 60 + Double(wait) * 60)
            return title.isEmpty ? nil : Draft(title: title, start: start, end: start.addingTimeInterval(Double(length ?? 60) * 60), allDay: false)
        }
        let calendar = clock?.city.map { Grid.calendar(firstWeekday: home.firstWeekday, timeZone: $0.timeZone) } ?? home
        // "Tuesday 3pm New York" is New York's Tuesday.
        let today = calendar.startOfDay(for: now)
        let named = day(&line, today: today, calendar, monthFirst: monthFirst(locale))
        let title = line.title
        guard !title.isEmpty else { return nil }

        let parts = home.dateComponents([.year, .month, .day], from: chosen)
        var date = named?.date ?? calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day)) ?? chosen
        guard let clock else {
            let day = home.date(from: calendar.dateComponents([.year, .month, .day], from: date)) ?? date
            return Draft(title: title, start: day, end: day, allDay: true)
        }
        func at(_ minutes: Int) -> Date { calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: date) ?? date }
        // "Friday 3pm", typed on a Friday at 5, is next week's.
        if named?.weekday == true, date == today, at(clock.start) <= now { date = Grid.add(7, to: date, calendar) }
        let start = at(clock.start)
        var end = start.addingTimeInterval(Double(clock.length ?? 60) * 60)
        if let typed = clock.end {
            end = at(typed)
            if end <= start { end = calendar.date(byAdding: .day, value: 1, to: end) ?? end }  // 10pm to 1am
        }
        return Draft(title: title, start: start, end: end, allDay: false, city: clock.city)
    }

    // MARK: The line, with what's been understood taken out

    private struct Line {
        var text: String
        init(_ text: String) { self.text = text }

        /// The groups of the first match, which is then cut out of the line, or replaced. An empty group is nil.
        mutating func take(_ pattern: String, leaving: ([String?]) -> String = { _ in " " }, if good: ([String?]) -> Bool = { _ in true }) -> [String?]? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                let groups = (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
                guard good(groups), let range = Range(match.range, in: text) else { continue }
                text.replaceSubrange(range, with: leaving(groups))
                return groups
            }
            return nil
        }

        var title: String {
            text.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,;-–@"))
        }
    }

    // MARK: Time

    private struct Clock { var start: Int, end: Int?, length: Int?, city: City? }

    /// What people call time zones when they don't name a city. "PST" in June still means the time in Los Angeles: few people switch to "PDT".
    private static let zones: [String: String] = [
        "utc": "UTC", "gmt": "UTC", "bst": "Europe/London", "cet": "Europe/Berlin", "cest": "Europe/Berlin", "et": "America/New_York", "est": "America/New_York",
        "edt": "America/New_York", "ct": "America/Chicago", "cst": "America/Chicago", "cdt": "America/Chicago", "mst": "America/Denver", "mdt": "America/Denver",
        "pt": "America/Los_Angeles", "pst": "America/Los_Angeles", "pdt": "America/Los_Angeles",
    ]

    private enum Part {
        case morning, late
        init(_ word: String) { self = word.lowercased() == "morning" ? .morning : .late }
    }

    /// What "tonight" or "tomorrow morning" says about a time without am or pm. `sure` is false for a word that may just be in the title, as in "Movie night".
    private static func partOfDay(_ line: inout Line) -> (part: Part, sure: Bool)? {
        let next = #"(?=\s*(?:$|[,;@\d]|at\b|from\b))"#
        if let g = line.take(#"(?<!\S)this\s+(morning|afternoon|evening)"# + next, leaving: { _ in "today " }) { return (Part(g[1]!), true) }
        if let g = line.take(#"(?<!\S)in\s+the\s+(morning|afternoon|evening)(?=$|[\s,;])"#) { return (Part(g[1]!), true) }
        if let g = line.take("(?<!\\S)(today|tomorrow|tmrw?|\(weekday))\\s+(morning|afternoon|evening|night)" + next, leaving: { $0[1]! + " " }) { return (Part(g[2]!), true) }
        let words = line.text.lowercased().split { !$0.isLetter }
        if words.contains("tonight") { return (.late, true) }
        return words.first { ["morning", "afternoon", "evening", "night"].contains($0) }.map { (Part(String($0)), false) }
    }

    /// Hours and minutes, such as "1h30m", "2 hours" or "45 min". Three groups: hours, then minutes written either way.
    private static let lengthPattern = #"(?:(\d+(?:\.\d+)?)\s*(?:hours?|hrs?|h)(?:\s*(?:and\s+)?(\d+)\s*(?:minutes?|mins?|m)|(?<=h)(\d{2}))?|(\d+)\s*(?:minutes?|mins?|m))(?!\S)"#
    private static func length(_ g: [String?]) -> Int? {
        let total = (g[1].flatMap(Double.init) ?? 0) * 60 + ((g[2] ?? g[3] ?? g[4]).flatMap(Double.init) ?? 0)
        return total >= 1 && total <= 1440 ? Int(total) : nil
    }

    /// "Call in 2 hours"
    private static func delay(_ line: inout Line) -> Int? {
        line.take(#"(?<!\S)in\s+"# + lengthPattern, if: { length($0) != nil }).flatMap(length)
    }

    private static func time(_ line: inout Line, _ cities: [City], _ part: (part: Part, sure: Bool)?) -> Clock? {
        let before = line
        // The length goes first, so "30m" isn't read as anything else.
        let length = line.take(#"(?<!\S)(?<!\bin\s)(?:for\s+)?"# + lengthPattern, if: { length($0) != nil }).flatMap(length)
        // A city counts only right after the time, so "Lunch in London 1pm" stays at 1 PM here.
        let names = cities.map(\.name) + Array(zones.keys)
        let place = #"(?:\s+("# + names.sorted { $0.count > $1.count }.map(NSRegularExpression.escapedPattern).joined(separator: "|") + #")(?:\s+time)?(?!\S))?"#
        let one = #"(\d{1,2})(?:[:.](\d{2}))?((?:\s*[ap]\.?m\b\.?)|[ap])?"#, at = #"(?<!\S)(?:at\s+|from\s+|@\s*)?"#, stop = #"(?![\w/:-]|\.\d)"#
        let sure = part?.sure == true ? part?.part : nil
        var start: Int?, end: Int?, city: String?
        if let g = line.take(at + one + #"\s*(?:-|–|to|until)\s*"# + one + stop + place, if: { g in
            // "3-4" on its own could be a score.
            (g[3] != nil || g[6] != nil || g[0]!.contains(":")) && minutes(g[1], g[2], g[3] ?? g[6]) != nil && minutes(g[4], g[5], g[6]) != nil
        }) {
            if g[3] == nil, g[6] == nil {
                start = guess(g[1], g[2], sure)
                end = minutes(g[4], g[5], nil)
            } else {
                start = minutes(g[1], g[2], g[3] ?? g[6])
                end = minutes(g[4], g[5], g[6])
                // In "11-1pm" the 11 is in the morning.
                if g[3] == nil, let s = start, let e = end, s > e, s >= 720 { start = s - 720 }
            }
            // In "3pm-4:30" the 4:30 is in the afternoon, and in "8pm-12" the 12 is midnight.
            if g[6] == nil, let s = start, let e = end, e <= s { end = e < 720 && e + 720 > s ? e + 720 : e == 720 ? 0 : e }
            city = g[7]
        } else if let g = line.take(at + #"(noon|midnight)\b"# + place) {
            start = g[1]!.lowercased() == "noon" ? 720 : 0
            city = g[2]
        } else if let g = line.take(at + one + stop + place, if: { g in
            // "3.30" on its own could be a version or a price.
            (g[3] != nil || g[0]!.contains(":") || (g[2] != nil && g[0]!.lowercased().hasPrefix("at"))) && minutes(g[1], g[2], g[3]) != nil
        }) {
            start = g[3] == nil ? guess(g[1], g[2], sure) : minutes(g[1], g[2], g[3])
            city = g[4]
        } else if let g = line.take(#"(?<!\S)(?:at\s+|@\s*)(\d{1,2})"# + stop + place, if: { minutes($0[1], nil, nil) != nil }) {
            start = guess(g[1], nil, part?.part)
            city = g[2]
        } else if part?.sure == true, let g = line.take(#"(?<!\S)(\d{1,2})(?=\s*$)"#, if: { minutes($0[1], nil, nil) != nil }) {  // "Dinner tonight 8"
            start = guess(g[1], nil, sure)
        }
        guard let start else { line = before; return nil }
        let where_ = city.flatMap { typed in
            cities.first { $0.name.caseInsensitiveCompare(typed) == .orderedSame } ?? zones[typed.lowercased()].map { City(name: typed.uppercased(), zone: $0) }
        }
        return Clock(start: start, end: end, length: length, city: where_)
    }

    /// A time without am or pm. "3" and "3:30" are in the afternoon and "9" is in the morning, unless the line says otherwise. "03:30" means what it says.
    private static func guess(_ hour: String?, _ minute: String?, _ part: Part?) -> Int? {
        guard let hour, let h = Int(hour), let plain = minutes(hour, minute, nil) else { return nil }
        let late = part == .late ? (1...11).contains(h) : part == nil && hour.count == 1 && (1...7).contains(h)
        return late ? plain + 720 : plain
    }

    private static func minutes(_ hour: String?, _ minute: String?, _ half: String?) -> Int? {
        guard var h = hour.flatMap(Int.init), let m = Int(minute ?? "0"), m < 60 else { return nil }
        if let half {
            guard (1...12).contains(h) else { return nil }
            h = h % 12 + (half.lowercased().contains("p") ? 12 : 0)
        }
        return h < 24 ? h * 60 + m : nil
    }

    // MARK: Day

    private static let weekday = "(?:sun(?:day)?|mon(?:day)?|tue(?:s|sday)?|wed(?:s|nesday)?|thu(?:r|rs|rsday)?|fri(?:day)?|sat(?:urday)?)"
    /// Whether "1/5" is January 5, which depends on where people are.
    private static func monthFirst(_ locale: Locale) -> Bool {
        let format = DateFormatter.dateFormat(fromTemplate: "Md", options: 0, locale: locale) ?? "M/d"
        return (format.firstIndex(of: "M") ?? format.startIndex) <= (format.firstIndex(of: "d") ?? format.endIndex)
    }
    private static let weekdays = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]
    private static let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
    private static let monthPattern = "(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|june?|july?|aug(?:ust)?|sept?(?:ember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)"

    private static func day(_ line: inout Line, today: Date, _ calendar: Calendar, monthFirst: Bool) -> (date: Date, weekday: Bool)? {
        // A date can come with its weekday: "Tuesday, January 5".
        let on = #"(?<!\S)(?:on\s+)?"#, dated = on + "(?:\(weekday),?\\s+)?" + #"(?:on\s+)?"#, ends = #"(?=$|[\s,;])"#
        func number(_ word: String?, in list: [String]) -> Int? { word.flatMap { w in list.firstIndex(of: String(w.lowercased().prefix(3))) } }
        /// Nil for a day that doesn't exist, such as February 30. Without a year, it's the next one to come.
        func date(_ y: Int?, _ m: Int?, _ d: Int?) -> Date? {
            guard let m, let d else { return nil }
            let first = y ?? calendar.component(.year, from: today)
            for year in first...(y ?? first + 4) {  // February 29 can be years away.
                let parts = DateComponents(year: year, month: m, day: d)
                if let found = calendar.date(from: parts), calendar.component(.day, from: found) == d, calendar.component(.month, from: found) == m, y != nil || found >= today { return found }
            }
            return nil
        }

        if let g = line.take(dated + #"(\d{4})-(\d{1,2})-(\d{1,2})"# + ends, if: { date(Int($0[1]!), Int($0[2]!), Int($0[3]!)) != nil }) {
            return (date(Int(g[1]!), Int(g[2]!), Int(g[3]!))!, false)
        }
        if let g = line.take(dated + monthPattern + #"\.?\s+(\d{1,2})(?:st|nd|rd|th)?(?:,?\s+(\d{4}))?"# + ends, if: { date($0[3].flatMap(Int.init), number($0[1], in: months).map { $0 + 1 }, Int($0[2]!)) != nil }) {
            return (date(g[3].flatMap(Int.init), number(g[1], in: months)! + 1, Int(g[2]!))!, false)
        }
        if let g = line.take(dated + #"(\d{1,2})(?:st|nd|rd|th)?\s+"# + monthPattern + #"(?:,?\s+(\d{4}))?"# + ends, if: { date($0[3].flatMap(Int.init), number($0[2], in: months).map { $0 + 1 }, Int($0[1]!)) != nil }) {
            return (date(g[3].flatMap(Int.init), number(g[2], in: months)! + 1, Int(g[1]!))!, false)
        }
        func slashed(_ g: [String?]) -> Date? {
            let a = Int(g[1]!), b = Int(g[2]!), y = g[3].flatMap(Int.init).map { $0 < 100 ? $0 + 2000 : $0 }
            return monthFirst ? date(y, a, b) : date(y, b, a)
        }
        // "1/2 day off" is half a day.
        if let g = line.take(dated + #"(\d{1,2})/(\d{1,2})(?:/(\d{4}|\d{2}))?(?!\s+(?:days?|hours?)\b)"# + ends, if: { slashed($0) != nil }) { return (slashed(g)!, false) }
        if let g = line.take(on + "(today|tonight|tomorrow|tmrw?)" + ends) {
            return (g[1]!.lowercased().hasPrefix("tod") || g[1]!.lowercased() == "tonight" ? today : Grid.add(1, to: today, calendar), false)
        }
        if let g = line.take(#"(?<!\S)(on\s+)?(?:(next|this)\s+)?"# + "(\(weekday))(\\s*$)?" + ends, if: { g in
            // "We sat down" isn't about Saturday.
            !["sat", "sun"].contains(g[3]!) || g[1] != nil || g[2] != nil || g[4] != nil
        }), let wanted = number(g[3], in: weekdays) {
            if g[2]?.lowercased() == "next" {
                // "Next Tuesday" is the one in the week after this one.
                let week = Grid.add(7, to: Grid.weekStart(today, calendar), calendar)
                return (Grid.add((wanted + 1 - calendar.firstWeekday + 7) % 7, to: week, calendar), false)
            }
            return (Grid.add((wanted + 1 - calendar.component(.weekday, from: today) + 7) % 7, to: today, calendar), true)
        }
        return nil
    }
}

// MARK: - Video calls

enum VideoCall {
    /// The first link to a video call in an event's URL, place or notes.
    static func link(in fields: [String?]) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        for case let field? in fields {
            for match in detector.matches(in: field, range: NSRange(field.startIndex..., in: field)) {
                if let url = match.url.map(unwrap), isCall(url) { return url }
            }
        }
        return nil
    }

    /// Outlook and Google put their own link around the real one.
    private static func unwrap(_ url: URL) -> URL {
        let host = url.host?.lowercased() ?? "", items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        let name = host.hasSuffix(".safelinks.protection.outlook.com") ? "url" : host == "www.google.com" && url.path == "/url" ? "q" : nil
        return name.flatMap { n in items?.first { $0.name == n }?.value }.flatMap(URL.init) ?? url
    }

    private static func isCall(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased() else { return false }
        func at(_ domain: String) -> Bool { host == domain || host.hasSuffix("." + domain) }
        let path = url.path.lowercased()
        // Zoom and Teams put help pages and dial-in numbers in the same notes.
        if at("zoom.us") { return ["/j/", "/my/", "/w/", "/s/"].contains { path.hasPrefix($0) } }
        if at("teams.microsoft.com") || at("teams.live.com") { return path.hasPrefix("/l/meetup-join") || path.hasPrefix("/meet/") }
        if host == "meet.google.com" { return path.range(of: #"^/([a-z]{3}-[a-z]{4}-[a-z]{3}|lookup/.+)$"#, options: .regularExpression) != nil }
        if at("webex.com") { return path.contains("/meet/") || path.contains("/j.php") || path.contains("/join/") }
        return ["facetime.apple.com", "whereby.com", "meet.jit.si"].contains(host) && path.count > 1
    }
}
