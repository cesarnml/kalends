// ./test.sh runs these. With a folder as the argument it also draws every screen there as a PNG.
import SwiftUI

var failures = 0, checks = 0
func expect<T: Equatable>(_ got: T, _ want: T, _ what: String, line: Int = #line) {
    checks += 1
    if got != want { failures += 1; print("FAIL line \(line): \(what)\n  got  \(got)\n  want \(want)") }
}

let bangkok = TimeZone(identifier: "Asia/Bangkok")!
func cal(_ first: Int, _ zone: TimeZone = bangkok) -> Calendar { Grid.calendar(firstWeekday: first, timeZone: zone) }
func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0, _ zone: TimeZone = bangkok) -> Date {
    cal(2, zone).date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}
func dayNumbers(_ days: [Date], _ c: Calendar) -> [Int] { days.map { c.component(.day, from: $0) } }
func weeks(_ days: [Date], _ c: Calendar) -> [Int] {
    stride(from: 0, to: days.count, by: 7).map { Grid.weekNumber(Array(days[$0..<$0 + 7]), c) }
}

// The month in the original's screenshots, with the week numbers it got wrong.
let jan = Grid.month(date(2027, 1, 18), cal(2))
expect(jan.count, 42, "six weeks")
expect(Array(dayNumbers(jan, cal(2)).prefix(8)), [28, 29, 30, 31, 1, 2, 3, 4], "January 2027 starts on Monday, December 28")
expect(weeks(jan, cal(2)), [53, 1, 2, 3, 4, 5], "January 2027 week numbers")
expect(Array(dayNumbers(Grid.month(date(2027, 1, 1), cal(1)), cal(1)).prefix(6)), [27, 28, 29, 30, 31, 1], "Sunday start")
expect(weeks(Grid.month(date(2027, 1, 1), cal(1)), cal(1)), [53, 1, 2, 3, 4, 5], "Sunday start week numbers")
expect(weeks(Grid.month(date(2024, 12, 1), cal(2)), cal(2)), [48, 49, 50, 51, 52, 1], "the last days of 2024 are in week 1")
expect(dayNumbers(Grid.twoWeeks(date(2027, 1, 10), cal(2)), cal(2)), Array(4...17), "a Sunday belongs to the week before it")
// Every day of ten years against Foundation's own ISO calendar.
var iso = Calendar(identifier: .iso8601); iso.timeZone = bangkok
var wrong = 0
for i in 0..<3653 {
    let start = Grid.weekStart(Grid.add(i, to: date(2020, 1, 1), cal(2)), cal(2))
    let week = (0..<7).map { Grid.add($0, to: start, cal(2)) }
    if Grid.weekNumber(week, cal(2)) != iso.component(.weekOfYear, from: start) { wrong += 1 }
}
expect(wrong, 0, "ISO weeks over ten years")
// Days stay distinct where the clocks change at midnight.
for id in ["America/Santiago", "Africa/Cairo", "Europe/London", "America/New_York", "Asia/Beirut"] {
    let c = cal(2, TimeZone(identifier: id)!)
    for m in 1...12 {
        let days = Grid.month(c.date(from: DateComponents(year: 2027, month: m, day: 15))!, c)
        expect(Set(days).count, 42, "\(id) month \(m) has no repeated day")
        expect(days.allSatisfy { c.startOfDay(for: $0) == $0 }, true, "\(id) month \(m) days start at the start")
    }
}

// Events
expect(dayNumbers(Grid.days(from: date(2027, 1, 5, 22), to: date(2027, 1, 6, 0), cal(2)), cal(2)), [5], "ends at midnight")
expect(dayNumbers(Grid.days(from: date(2027, 1, 5, 22), to: date(2027, 1, 7, 1), cal(2)), cal(2)), [5, 6, 7], "three days")
expect(dayNumbers(Grid.days(from: date(2027, 1, 5), to: date(2027, 1, 5), cal(2)), cal(2)), [5], "no length")

// Clocks: 9:49 AM on January 1 in Bangkok
let us = Locale(identifier: "en_US"), now = date(2027, 1, 1, 9, 49)
func read(_ city: City, _ now: Date = now, chosen: Date? = nil, home: TimeZone = bangkok) -> ClockReading {
    ClockReading(city, now: now, chosen: chosen ?? now, home: home, locale: us)
}
func plain(_ s: String) -> String { s.replacingOccurrences(of: "\u{202F}", with: " ") }
let starters = City.starters(home: "Asia/Bangkok")
let munich = starters[3], newYork = starters[4]
expect(starters.map(\.name), ["Bangkok", "UTC", "London", "Munich", "New York"], "home comes first")
expect(starters[0].latitude.map { ($0 * 100).rounded() }, 1375, "where Bangkok is"); expect(starters[0].longitude.map { ($0 * 100).rounded() }, 10052, "and its longitude")
expect(City.ofZone("America/Sao_Paulo").latitude.map { $0 < -23 && $0 > -24 }, true, "south is negative")
expect(City.starters(home: "Europe/London").map(\.name), ["UTC", "London", "Munich", "New York"], "no second London")
expect(City.starters(home: "GMT").first, .utc, "a home with no city")
expect(plain(read(munich).time), "3:49 AM", "Munich time")
expect(read(munich).gap, "−6h", "Munich gap")
expect(read(munich).day, nil, "same day in Munich")
expect(plain(read(newYork).time), "9:49 PM", "New York time")
expect(read(newYork).day, "Thu", "still Thursday in New York")
expect(read(newYork).gap, "−12h", "New York gap")
expect(read(munich, chosen: date(2027, 4, 2)).gapThen, "−5h", "Munich after its clocks change")
expect(read(munich, chosen: date(2027, 3, 27)).gapThen, nil, "the day before they change")
expect(read(munich, chosen: date(2027, 3, 28)).gapThen, "−5h", "the day they change")
expect(read(City(name: "Mumbai", zone: "Asia/Kolkata")).gap, "−1:30h", "half-hour zones")
expect(read(City(name: "Jakarta", zone: "Asia/Jakarta")).gap, "same", "same time")
expect(read(munich).awake, false, "asleep at 3:49 AM")
expect(read(munich, date(2027, 1, 4, 16)).awake, true, "Monday, 10 AM in Munich")
expect(read(munich, date(2027, 1, 2, 16)).awake, false, "Saturday, 10 AM in Munich")
expect(read(.utc).awake, true, "UTC never sleeps")
expect(City.offline(matching: "ho chi").first?.zone, "Asia/Ho_Chi_Minh", "offline city search")
expect(City.offline(matching: "utc").first, .utc, "UTC can be added back")

// Weather
let one = #"{"current":{"temperature_2m":2.3,"weather_code":2,"is_day":0}}"#, two = #"[{"current":{"temperature_2m":31.7,"weather_code":95,"is_day":1}},\#(one)]"#
var asked: [URL] = [], reply: Data? = Data(two.utf8), time = now
let sky = WeatherModel(clock: { time }) { url, done in asked.append(url); done(reply) }
sky.refresh([starters[0], .utc, munich])
expect(asked.first?.query, "latitude=13.75,48.14&longitude=100.52,11.58&current=temperature_2m,weather_code,is_day", "UTC has no weather")
expect(sky.now(in: starters[0], at: now)?.symbol, "cloud.bolt.rain.fill", "a storm in Bangkok")
expect(sky.now(in: munich, at: now)?.symbol, "cloud.moon.fill", "a cloudy night in Munich")
time += 600; sky.refresh([munich]); expect(asked.count, 1, "ten minutes is fresh enough")
time += 900; reply = nil; sky.refresh([munich]); expect(asked.count, 2, "25 isn't")
expect(sky.now(in: munich, at: time)?.celsius, 2.3, "offline keeps the last reading")
expect(sky.now(in: munich, at: now + 4 * 3600), nil, "but not for hours")
reply = Data(one.utf8); sky.refresh([munich]); expect(sky.now(in: munich, at: time)?.fetched, time, "one city by itself")
expect(WeatherModel.read(Data("{\"error\":true}".utf8), at: now), nil, "an error isn't weather")
expect(TemperatureUnit.fahrenheit.text(31.7), "89°", "Fahrenheit"); expect(TemperatureUnit.celsius.text(-0.4), "0°", "no minus zero")
expect(TemperatureUnit.system.text(-5, locale: us), "23°", "American default"); expect(TemperatureUnit.celsius.text(-5), "−5°", "below zero")

// Typed events. It's Friday, January 1, 9:49 AM in Bangkok.
func typed(_ text: String, chosen: Date = now, at when: Date = now) -> String {
    guard let d = QuickAdd.read(text, chosen: chosen, now: when, cities: starters, calendar: cal(2), locale: us) else { return "nothing" }
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = bangkok; f.dateFormat = d.allDay ? "yyyy-MM-dd" : "yyyy-MM-dd HH:mm"
    return "\(d.title) | \(f.string(from: d.start))" + (d.allDay ? "" : " | \(Int(d.end.timeIntervalSince(d.start) / 60))m") + (d.city.map { " | \($0.name)" } ?? "")
}
for (text, want) in [
    ("Call with Luca Tue 3pm Munich", "Call with Luca | 2027-01-05 21:00 | 60m | Munich"),
    ("Standup Monday 9pm New York time", "Standup | 2027-01-05 09:00 | 60m | New York"),
    ("Demo 15:00 UTC tomorrow", "Demo | 2027-01-02 22:00 | 60m | UTC"),
    ("Interview Jan 20 10am PST for 30 min", "Interview | 2027-01-21 01:00 | 30m | PST"),
    ("Call Apr 2 3pm Munich", "Call | 2027-04-02 20:00 | 60m | Munich"),
    ("Lunch in London 1pm", "Lunch in London | 2027-01-01 13:00 | 60m"),
    ("Dentist", "Dentist | 2027-01-01"), ("Mom's birthday May 9", "Mom's birthday | 2027-05-09"),
    ("Gym at 6", "Gym | 2027-01-01 18:00 | 60m"), ("Gym at 9", "Gym | 2027-01-01 09:00 | 60m"),
    ("Workshop 3-4:30pm Thursday", "Workshop | 2027-01-07 15:00 | 90m"), ("Workshop 11-1pm", "Workshop | 2027-01-01 11:00 | 120m"),
    ("Workshop 3pm-4:30", "Workshop | 2027-01-01 15:00 | 90m"), ("Party 10pm to 1am", "Party | 2027-01-01 22:00 | 180m"),
    ("Sync 14:00-14:30", "Sync | 2027-01-01 14:00 | 30m"), ("Lunch noon", "Lunch | 2027-01-01 12:00 | 60m"), ("Review 2h 4pm", "Review | 2027-01-01 16:00 | 120m"),
    ("Coffee Fri 3pm", "Coffee | 2027-01-01 15:00 | 60m"), ("Coffee Fri 8am", "Coffee | 2027-01-08 08:00 | 60m"), ("Coffee next Tue 8am", "Coffee | 2027-01-05 08:00 | 60m"),
    ("Coffee next Fri 8am", "Coffee | 2027-01-08 08:00 | 60m"),
    ("Trip on 2027-02-10", "Trip | 2027-02-10"), ("Trip 5th March 2028", "Trip | 2028-03-05"), ("Party Dec 31", "Party | 2027-12-31"), ("Leap Feb 29", "Leap | 2028-02-29"),
    ("Bad Feb 30", "Bad Feb 30 | 2027-01-01"), ("May review", "May review | 2027-01-01"), ("Final score 3-4", "Final score 3-4 | 2027-01-01"),
    ("Buy 3 apples", "Buy 3 apples | 2027-01-01"), ("Q3 planning 25:00", "Q3 planning 25:00 | 2027-01-01"), ("Sunset walk", "Sunset walk | 2027-01-01"),
    ("Dinner tonight at 8", "Dinner | 2027-01-01 20:00 | 60m"), ("Dinner at 8 tonight", "Dinner | 2027-01-01 20:00 | 60m"), ("Dinner tonight 8", "Dinner | 2027-01-01 20:00 | 60m"),
    ("Party tonight at 11", "Party | 2027-01-01 23:00 | 60m"), ("Drinks tomorrow night at 9", "Drinks | 2027-01-02 21:00 | 60m"), ("Gym tomorrow morning at 7", "Gym | 2027-01-02 07:00 | 60m"),
    ("Run Sat morning 7:30", "Run | 2027-01-02 07:30 | 60m"), ("Movie night at 8", "Movie night | 2027-01-01 20:00 | 60m"), ("Night train 21:15", "Night train | 2027-01-01 21:15 | 60m"),
    ("Saturday night party 9pm", "night party | 2027-01-02 21:00 | 60m"), ("Walk this evening at 6", "Walk | 2027-01-01 18:00 | 60m"),
    ("Call at 3:30", "Call | 2027-01-01 15:30 | 60m"), ("Call at 03:30", "Call | 2027-01-01 03:30 | 60m"), ("Meet 2:00-3:00", "Meet | 2027-01-01 14:00 | 60m"),
    ("Meet 11:00-1:00", "Meet | 2027-01-01 11:00 | 120m"), ("Call at 3.30pm", "Call | 2027-01-01 15:30 | 60m"), ("Meeting 3 p.m.", "Meeting | 2027-01-01 15:00 | 60m"),
    ("Ship version 3.30", "Ship version 3.30 | 2027-01-01"), ("Buy 2m cable", "Buy 2m cable | 2027-01-01"), ("Review 24h race Saturday", "Review 24h race | 2027-01-02"),
    ("Apply for 30 m loan tomorrow", "Apply for 30 m loan | 2027-01-02"), ("Call in 2 hours", "Call | 2027-01-01 11:49 | 60m"), ("Call in 30 min", "Call | 2027-01-01 10:19 | 60m"),
    ("Nap in 2 hours for 30 min", "Nap | 2027-01-01 11:49 | 30m"), ("Nap for 30 min in 2 hours", "Nap | 2027-01-01 11:49 | 30m"), ("Show off my calendar to Luca Tue 3pm Munich", "Show off my calendar to Luca | 2027-01-05 21:00 | 60m | Munich"),
    ("Call 2pm for 1h30m", "Call | 2027-01-01 14:00 | 90m"), ("Call 2pm 1h 30m", "Call | 2027-01-01 14:00 | 90m"), ("Call 2pm 1h30", "Call | 2027-01-01 14:00 | 90m"), ("Call 2pm 1.5 hours", "Call | 2027-01-01 14:00 | 90m"),
    ("We sat down with Bob 3pm", "We sat down with Bob | 2027-01-01 15:00 | 60m"), ("Dinner Sat with Ana 7pm", "Dinner with Ana | 2027-01-02 19:00 | 60m"), ("brunch sun 11am", "brunch | 2027-01-03 11:00 | 60m"),
    ("Meeting on Tuesday, January 5 at 3pm", "Meeting | 2027-01-05 15:00 | 60m"), ("Meeting Tue Jan 5 3pm", "Meeting | 2027-01-05 15:00 | 60m"),
    ("Party 8pm-12", "Party | 2027-01-01 20:00 | 240m"), ("Class 9am-12", "Class | 2027-01-01 09:00 | 180m"),
    ("Meeting 1/5 3pm", "Meeting | 2027-01-05 15:00 | 60m"), ("Trip 2/10/2028", "Trip | 2028-02-10"), ("1/2 day off", "1/2 day off | 2027-01-01"),
    ("Buy 3 a day", "Buy 3 a day | 2027-01-01"),
    ("3pm", "nothing"), ("  ", "nothing"), ("Tue 3pm Munich", "nothing"),
] { expect(typed(text), want, text) }
expect(typed("Dentist 2pm", chosen: date(2027, 1, 20)), "Dentist | 2027-01-20 14:00 | 60m", "without a day, it's the chosen one")
expect(typed("Call 3pm Munich", chosen: date(2027, 1, 20)), "Call | 2027-01-20 21:00 | 60m | Munich", "and the city's own")
expect(typed("Call Mon 9am New York", at: date(2027, 1, 5, 2)), "Call | 2027-01-11 21:00 | 60m | New York", "Monday afternoon in New York, so next Monday")

// Video calls
func call(_ fields: String?...) -> String? { VideoCall.link(in: fields)?.absoluteString }
expect(call(nil, "https://us02web.zoom.us/j/123?pwd=a"), "https://us02web.zoom.us/j/123?pwd=a", "Zoom")
expect(call("Find your number: https://us02web.zoom.us/u/abc\nJoin: https://us02web.zoom.us/j/9"), "https://us02web.zoom.us/j/9", "not the dial-in page")
expect(call("<a href=\"https://meet.google.com/abc-defg-hij\">Join</a>"), "https://meet.google.com/abc-defg-hij", "in HTML")
expect(call("https://eur01.safelinks.protection.outlook.com/?url=https%3A%2F%2Fteams.microsoft.com%2Fl%2Fmeetup-join%2F19x&data=1"), "https://teams.microsoft.com/l/meetup-join/19x", "through Outlook")
expect(call("https://example.com/j/1", "http://zoom.us/j/1", "https://zoom.us.evil.com/j/1", "https://meet.google.com/"), nil, "not calls")

// Every theme can be read.
func contrast(_ a: Color, _ b: Color) -> Double {
    func light(_ c: Color) -> Double {
        let c = NSColor(c).usingColorSpace(.sRGB)!
        func linear(_ v: CGFloat) -> Double { v <= 0.04045 ? Double(v) / 12.92 : pow((Double(v) + 0.055) / 1.055, 2.4) }
        let p = [linear(c.redComponent), linear(c.greenComponent), linear(c.blueComponent)]
        return 0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2]
    }
    let (x, y) = (light(a), light(b))
    return (max(x, y) + 0.05) / (min(x, y) + 0.05)
}
for name in ThemeName.allCases {
    for dark in [false, true] {
        let t = Theme.named(name, dark: dark)
        for (what, a, b) in [("title", t.headerText, t.header[0]), ("title, low", t.headerText, t.header[1]), ("numbers", t.number, t.cell), ("today", t.today, t.cell),
                             ("chosen", t.chosenNumber, t.chosen[1]), ("today, chosen", t.chosenToday, t.chosen[0]), ("chosen, solid", t.chosenNumber, t.chosenFlat), ("week", t.weekNumber, t.week),
                             ("panel", t.panelText, t.panel), ("panel, faint", t.panelFaint, t.panel)] {
            let ratio = contrast(a, b)
            expect(ratio >= (what == "week" ? 3.5 : 4.5), true, "\(name) \(dark ? "dark" : "white") \(what): \(String(format: "%.1f", ratio))")
        }
        // Today's number is big and bold, so 3 is enough. The flat color also has to stand out from the days around it.
        expect(contrast(t.chosenToday, t.chosenFlat) >= 3.5, true, "\(name) today, solid: \(contrast(t.chosenToday, t.chosenFlat))")
        expect(contrast(t.chosenFlat, t.cell) >= 1.3, true, "\(name) \(dark ? "dark" : "white") solid against the days: \(contrast(t.chosenFlat, t.cell))")
    }
}

screenChecks()
print(failures == 0 ? "\(checks) checks passed" : "\(failures) of \(checks) checks failed")
exit(failures == 0 ? 0 : 1)
