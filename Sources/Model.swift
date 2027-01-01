// What the calendar is showing: which days, which one is chosen, and their events.
import AppKit
import Combine

final class CalendarModel: ObservableObject {
    let preferences: Preferences
    let source: EventSource

    /// Any day in the month being shown, or in the first of the two weeks in compact view.
    @Published private(set) var anchor: Date
    @Published private(set) var selected: Date
    @Published private(set) var today: Date
    @Published private(set) var days: [Date] = []
    @Published private(set) var events: [Date: [EventItem]] = [:]
    @Published private(set) var access: EventAccess
    @Published private(set) var calendars: [CalendarInfo] = []
    /// Shows one calendar on its own (keys 1 to 9) until the key is pressed again or Kalends closes.
    @Published private(set) var solo: String?
    /// Stays open while other apps are used, until it's closed.
    @Published var pinned = false
    @Published private(set) var adding = false
    /// A new version is waiting. Settings has the button for it.
    @Published var updateReady = false
    /// Kept when the calendar closes, so looking something up elsewhere doesn't lose it.
    @Published var typed = "" { didSet { problem = nil } }
    @Published private(set) var problem: String?
    private let clock: () -> Date
    private var request = 0
    private var watching: Set<AnyCancellable> = []
    /// Nothing is fetched while the calendar is closed.
    private(set) var isOpen = false
    /// macOS is asking the user for access to their calendars.
    private(set) var asking = false
    /// Called once they've answered.
    var answered: (() -> Void)?

    init(_ preferences: Preferences, _ source: EventSource, clock: @escaping () -> Date = Date.init) {
        self.preferences = preferences
        self.source = source
        self.clock = clock
        let today = preferences.calendar.startOfDay(for: clock())
        (anchor, selected, self.today) = (today, today, today)
        access = source.access
        layOut()
        source.changed = { [weak self] in if self?.isOpen == true { self?.reload() } }
        // These publish before the value changes, so wait for the next turn of the run loop.
        preferences.$compact.dropFirst().removeDuplicates().receive(on: DispatchQueue.main).sink { [weak self] _ in
            guard let self else { return }
            anchor = selected
            reload()
        }.store(in: &watching)
        preferences.$firstWeekday.dropFirst().removeDuplicates().map { _ in }
            .merge(with: preferences.$hiddenCalendars.dropFirst().removeDuplicates().map { _ in })
            .receive(on: DispatchQueue.main).sink { [weak self] in self?.reload() }.store(in: &watching)
    }

    var calendar: Calendar { preferences.calendar }
    /// The month in the title. The days outside it are gray.
    var month: Date { preferences.compact ? selected : anchor }
    func isInMonth(_ day: Date) -> Bool { calendar.isDate(day, equalTo: month, toGranularity: .month) }

    func open() {
        isOpen = true
        today = calendar.startOfDay(for: clock())
        solo = nil
        // A half-typed event keeps the day it was for.
        let day = adding ? calendar.startOfDay(for: selected) : today
        anchor = day  // In compact view, today could still be in last time's second week.
        choose(day)
        if source.access == .unasked, !asking {
            asking = true
            source.ask { [weak self] in self?.asking = false; self?.reload(); self?.answered?() }
        }
    }

    func close() {
        isOpen = false
        pinned = false
        if typed.trimmingCharacters(in: .whitespaces).isEmpty { adding = false }
    }

    // MARK: Adding an event

    var draft: Draft? { QuickAdd.read(typed, chosen: selected, now: clock(), cities: preferences.cities, calendar: calendar) }

    /// The ones that can be added to, without those the user has hidden.
    var writable: [CalendarInfo] { calendars.filter { $0.writable && !preferences.hiddenCalendars.contains($0.id) } }
    var target: CalendarInfo? {
        let choices = writable
        return choices.first { $0.id == preferences.addsTo } ?? choices.first { $0.id == source.usualCalendar } ?? choices.first
    }

    func startAdding() { if access == .allowed { adding = true } }
    func stopAdding() { adding = false; typed = "" }

    func add() {
        guard let draft, let target else { return }
        do { try source.add(draft, to: target.id) } catch {
            problem = "Couldn't add it: \(error.localizedDescription)"
            return
        }
        stopAdding()
        solo = nil
        choose(calendar.startOfDay(for: draft.start))
    }

    /// A new day, a new time zone, or the Mac waking up.
    func dateChanged() {
        let wasToday = selected == today
        today = calendar.startOfDay(for: clock())
        // Days start at another moment in another time zone.
        selected = wasToday ? today : calendar.startOfDay(for: selected)
        reload()
    }

    /// A click: the days stay where they are, so a second click lands on the same one.
    func click(_ day: Date) { selected = day }

    /// Brings the day into view.
    func choose(_ day: Date) {
        selected = day
        let visible = preferences.compact ? days.contains(day) : calendar.isDate(day, equalTo: anchor, toGranularity: .month)
        if !visible { anchor = day }
        reload()
    }

    func move(days count: Int) { choose(Grid.add(count, to: selected, calendar)) }
    func move(months count: Int) {
        // From the month in the title, which isn't the chosen day's after a click on a gray day.
        let from = isInMonth(selected) ? selected : month
        let day = calendar.startOfDay(for: calendar.date(byAdding: .month, value: count, to: from) ?? from)
        anchor = day
        choose(day)
    }

    func soloCalendar(_ index: Int) {
        let shown = calendars.filter { !preferences.hiddenCalendars.contains($0.id) }
        guard shown.indices.contains(index) else { return }
        solo = solo == shown[index].id ? nil : shown[index].id
        reload()
    }
    var soloTitle: String? { calendars.first { $0.id == solo }?.title }

    private func layOut() { days = preferences.compact ? Grid.twoWeeks(anchor, calendar) : Grid.month(anchor, calendar) }

    func reload() {
        layOut()
        access = source.access
        calendars = source.calendars()
        guard isOpen, access == .allowed, let first = days.first, let last = days.last else { return }
        request += 1
        let mine = request, calendar = calendar
        var shown = Set(calendars.map(\.id)).subtracting(preferences.hiddenCalendars)
        if let solo { shown = shown.contains(solo) ? [solo] : [] }
        // The chosen day can be out of view, after a click and then a change of layout.
        let from = min(first, selected), to = Grid.add(1, to: max(last, selected), calendar)
        source.events(from: from, to: to, in: shown) { [weak self] items in
            guard let self, mine == request else { return }
            var byDay: [Date: [EventItem]] = [:]
            for item in items { for day in Grid.days(from: item.start, to: item.end, calendar) { byDay[day, default: []].append(item) } }
            events = byDay
        }
    }
}
