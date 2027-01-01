// The calendar with made-up events, checked and drawn without touching the real calendars or the screen.
import SwiftUI

final class FakeCalendar: EventSource {
    var access: EventAccess = .allowed
    var changed: (() -> Void)?
    var items: [EventItem] = []
    var asked: [Set<String>] = []
    func ask(_ done: @escaping () -> Void) { access = .allowed; done() }
    var added: [(Draft, String)] = [], fails = false
    var usualCalendar: String? { "b" }
    func add(_ draft: Draft, to calendar: String) throws {
        if fails { throw CocoaError(.fileWriteNoPermission) }
        added.append((draft, calendar))
    }
    func calendars() -> [CalendarInfo] {
        [CalendarInfo(id: "a", title: "Holidays", account: "Subscribed", color: .systemPurple, writable: false), CalendarInfo(id: "b", title: "Work", account: "Google", color: .systemGreen)]
    }
    func events(from: Date, to: Date, in calendars: Set<String>, _ done: @escaping ([EventItem]) -> Void) { asked.append(calendars); done(items) }
}

func spin() { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }

func screenChecks() {
    NSTimeZone.default = bangkok
    let suite = "kalends.tests.\(ProcessInfo.processInfo.processIdentifier)", store = UserDefaults(suiteName: suite)!
    defer { store.removePersistentDomain(forName: suite) }
    let p = Preferences(store), source = FakeCalendar()
    p.firstWeekday = 2
    func event(_ title: String, _ color: NSColor, _ start: Date, _ end: Date, allDay: Bool = false) -> EventItem {
        EventItem(id: title + "\(start)", title: title, color: color, start: start, end: end, allDay: allDay)
    }
    source.items = [
        event("New Year’s Day", .systemPurple, date(2027, 1, 1), date(2027, 1, 1, 23, 59), allDay: true),
        event("Martin Luther King Jr. Day", .systemPurple, date(2027, 1, 18), date(2027, 1, 18, 23, 59), allDay: true),
        event("Sprint review with the Munich team", .systemGreen, date(2027, 1, 18, 15), date(2027, 1, 18, 16)),
        event("Night train", .systemYellow, date(2027, 1, 18, 21), date(2027, 1, 19, 7)),
        event("Groundhog Day", .systemPurple, date(2027, 2, 2), date(2027, 2, 2, 23, 59), allDay: true),
    ]
    var clock = now
    let m = CalendarModel(p, source, clock: { clock })
    let c = p.calendar
    func day(_ d: Date) -> String { let x = c.dateComponents([.year, .month, .day], from: d); return "\(x.year!)-\(x.month!)-\(x.day!)" }

    m.open()
    expect(day(m.selected), "2027-1-1", "opens on today")
    expect(m.events[date(2027, 1, 19)]?.map(\.title), ["Night train"], "an overnight event is on both days")
    m.click(date(2027, 2, 2))
    expect(day(m.month), "2027-1-1", "a click on a gray day doesn't turn the page")
    m.move(months: 1)
    expect(day(m.month), "2027-2-1", "one month on from January, whatever gray day is chosen")
    m.choose(date(2027, 1, 31)); m.move(months: 1)
    expect(day(m.selected), "2027-2-28", "January 31 plus a month")
    m.move(days: 1)
    expect(day(m.month), "2027-3-1", "arrow keys turn the page")
    m.move(months: -12)
    expect(day(m.selected), "2026-3-1", "a year back")

    m.choose(date(2027, 1, 18)); p.compact = true; spin()
    expect([m.days.count, c.component(.day, from: m.days[0])], [14, 18], "compact starts on the chosen week")
    m.move(days: 8)
    expect(c.component(.day, from: m.days[0]), 18, "the second week is in view, so nothing moves")
    m.move(days: 7)
    expect(day(m.days[0]), "2027-2-1", "then it does")
    p.compact = false; spin()
    expect(m.days.count, 42, "back to the full view")

    m.soloCalendar(1)
    expect(source.asked.last, ["b"], "one calendar on its own"); expect(m.soloTitle, "Work", "its name")
    m.soloCalendar(1); expect(source.asked.last, ["a", "b"], "and back to all")
    m.soloCalendar(7); expect(m.soloTitle, nil, "no eighth calendar")
    p.hiddenCalendars = ["a"]; spin()
    expect(source.asked.last, ["b"], "a hidden calendar isn't fetched")
    p.hiddenCalendars = []; spin()

    m.choose(m.today); clock = date(2027, 1, 2, 0, 1); m.dateChanged()
    expect(day(m.selected), "2027-1-2", "midnight moves today along")
    m.choose(date(2027, 1, 20)); clock = date(2027, 1, 3, 0, 1); m.dateChanged()
    expect(day(m.selected), "2027-1-20", "but not another chosen day")
    m.close(); let count = source.asked.count; source.changed?()
    expect(source.asked.count, count, "nothing is fetched while closed")
    clock = now; m.open()

    m.choose(date(2027, 1, 20)); m.startAdding(); m.typed = "Dentist 2pm"; m.close(); m.open()
    expect(m.draft?.start, date(2027, 1, 20, 14), "a half-typed event keeps its day"); m.stopAdding(); m.close(); m.open()
    expect(day(m.selected), "2027-1-1", "without one, it opens on today")
    m.startAdding(); m.typed = "Call Apr 2 3pm Munich"; m.close(); m.open()
    expect(m.adding && m.typed == "Call Apr 2 3pm Munich", true, "closing keeps what was typed")
    expect(m.target?.id, "b", "not into a calendar that can't be changed")
    source.fails = true; m.add(); expect(m.problem != nil && m.adding, true, "a failure is shown and keeps the text"); source.fails = false
    m.add(); expect(source.added.map { "\($0.0.title) \($0.1)" }, ["Call b"], "added once"); expect(day(m.selected), "2027-4-2", "and its day is shown")
    expect(m.adding, false, "then the line goes away"); m.add(); expect(source.added.count, 1, "nothing typed adds nothing")
    m.startAdding(); m.close(); expect(m.adding, false, "an empty line doesn't come back")
    m.open(); m.pinned = true; m.close(); expect(m.pinned, false, "closing unpins"); m.open()

    p.shortcut = nil; p.cities = [munich]; p.icon = .modern; p.scale = 1.5
    let again = Preferences(store)
    expect(again.shortcut, nil, "a cleared shortcut stays cleared"); expect(again.cities, [munich], "cities are kept")
    expect(again.icon, .modern, "icon is kept"); expect(again.scale, 1.5, "size is kept")
    p.shortcut = .original; expect(Preferences(store).shortcut?.title, "⇧⌘K", "shortcut title")
    p.cities = starters; p.scale = 1

    p.scale = 2; p.roomFor = 1.2
    expect([p.size, Preferences(store).scale], [1.2, 2], "a small screen doesn't change the saved size")
    p.scale = 1; p.roomFor = Preferences.scales.upperBound
    p.compact = true; spin(); clock = date(2027, 1, 12, 9); m.close(); m.open()
    expect(day(m.days[0]), "2027-1-11", "a week later, compact opens on the new week")
    clock = now; p.compact = false; spin(); m.close(); m.open()
    func press(_ key: String, _ flags: NSEvent.ModifierFlags) -> Shortcut? {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil, characters: key,
                         charactersIgnoringModifiers: key, isARepeat: false, keyCode: 40).flatMap(Shortcut.init)
    }
    expect(press("K", [.shift, .command]), .original, "the original shortcut can be recorded again")
    expect(press("w", .command), nil, "⌘W stays everyone's"); expect(press("k", .shift), nil, "⇧K is for typing")
    expect(press("w", [.command, .option])?.title, "⌥⌘W", "⌥⌘W is fine")

    guard CommandLine.arguments.count > 1 else { return }
    let folder = URL(fileURLWithPath: CommandLine.arguments[1])
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    func shoot(_ name: String, _ view: some View) {
        spin()
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host; host.layoutSubtreeIfNeeded(); spin()
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width * 2), pixelsHigh: Int(host.bounds.height * 2), bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = host.bounds.size
        host.cacheDisplay(in: host.bounds, to: rep)
        try! rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name + ".png"))
    }
    let report = #"[{"current":{"temperature_2m":31.7,"weather_code":1,"is_day":1}},{"current":{"temperature_2m":8,"weather_code":61,"is_day":0}},{"current":{"temperature_2m":-2.3,"weather_code":71,"is_day":0}},{"current":{"temperature_2m":3,"weather_code":2,"is_day":0}}]"#
    let weather = WeatherModel(clock: { now }) { _, done in done(Data(report.utf8)) }
    weather.refresh(p.cities)
    func root() -> RootView { RootView(model: m, weather: weather, preferences: p, fixedNow: now) }
    shoot("full", root())
    m.startAdding(); m.typed = "Call with Luca Tue 3pm Munich"; m.pinned = true; shoot("adding", root())
    p.theme = .paper; shoot("adding-paper", root()); p.theme = .red; m.stopAdding(); m.startAdding(); shoot("adding-empty", root()); m.stopAdding(); m.pinned = false
    source.items[2].call = URL(string: "https://meet.google.com/abc-defg-hij"); m.reload()
    m.choose(date(2027, 1, 18)); shoot("busy-day", root())
    m.choose(date(2027, 4, 2)); shoot("april", root())
    m.choose(m.today); p.paper = .dark; shoot("dark", root()); p.paper = .white
    shoot("themes", VStack(spacing: 14) {
        ForEach(ThemeName.allCases.filter { $0 != .red }, id: \.self) { name in
            HStack(spacing: 14) {
                ForEach([Paper.white, .dark], id: \.self) { paper in
                    let q = Preferences(UserDefaults(suiteName: suite + ".\(name).\(paper)")!)
                    let _ = (q.theme = name, q.paper = paper, q.firstWeekday = 2, q.cities = p.cities)
                    RootView(model: m, weather: weather, preferences: q, fixedNow: now).fixedSize()
                }
            }
        }
    }.padding(14).background(.gray))
    for name in ThemeName.allCases { for paper in Paper.allCases { store.removePersistentDomain(forName: suite + ".\(name).\(paper)") } }
    p.compact = true; spin(); shoot("compact", root()); p.compact = false; spin()
    expect(Preferences(UserDefaults(suiteName: suite + ".new")!).paper, .dark, "dark days out of the box")
    expect(Preferences(store).dayStyle, .solid, "flat unless asked"); p.dayStyle = .outline
    expect(Preferences(store).dayStyle, .outline, "the chosen day's style is kept"); p.dayStyle = .solid
    shoot("day-styles", VStack(spacing: 6) {
        ForEach(ThemeName.allCases, id: \.self) { name in
            HStack(spacing: 6) {
                ForEach([false, true], id: \.self) { dark in
                    ForEach(DayStyle.allCases, id: \.self) { style in
                        HStack(spacing: 0) {
                            ForEach([1, 2, 3], id: \.self) { n in
                                DayCell(day: m.today, number: n, inMonth: true, isToday: n == 1, chosen: n < 3, style: style, events: [], theme: .named(name, dark: dark), s: 1) {}
                            }
                        }
                    }
                }
            }
        }
    }.padding(10).background(.gray))
    source.access = .denied; m.reload(); shoot("denied", root()); source.access = .allowed; m.reload()
    p.scale = 1.6; shoot("large", root()); p.scale = 1
    source.items = (0..<14).map { event("Meeting number \($0 + 1)", .systemBlue, date(2027, 1, 18, 7 + $0), date(2027, 1, 18, 8 + $0)) }
    m.choose(date(2027, 1, 18)); shoot("packed-day", root())
    p.compact = true; spin(); shoot("packed-compact", root()); p.compact = false; spin()
    shoot("settings", SettingsView(model: m, preferences: p, hotKey: HotKey {}, updates: Updates()).frame(height: 1080))
    shoot("icons", VStack(spacing: 0) {
        ForEach([0.15, 0.9], id: \.self) { shade in
            HStack(spacing: 12) {
                ForEach([date(2027, 1, 1), date(2027, 1, 28)], id: \.self) { d in
                    ForEach(IconStyle.allCases, id: \.self) { Image(nsImage: MenuIcon.image($0, d, c)) }
                }
            }.padding(8).background(Color(white: shade)).environment(\.colorScheme, shade < 0.5 ? .dark : .light)
        }
    }.scaleEffect(4).frame(width: 1060, height: 300))
}
