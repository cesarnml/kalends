// ./test.sh runs these. With a folder as the argument it also draws every screen there as a PNG.
import AppKit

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
let munich = City.starters[2], newYork = City.starters[3]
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

screenChecks()
print(failures == 0 ? "\(checks) checks passed" : "\(failures) of \(checks) checks failed")
exit(failures == 0 ? 0 : 1)
