// Events come from Apple Calendar, so every account set up there shows up here. The only thing Kalends writes is a new event.
import AppKit
import EventKit

struct EventItem: Identifiable, Equatable {
    var id: String
    var title: String
    var color: NSColor
    var start: Date
    var end: Date
    var allDay: Bool
    /// The link to its video call.
    var call: URL?
}

struct CalendarInfo: Identifiable, Equatable {
    var id: String
    var title: String
    var account: String
    var color: NSColor
    /// False for holidays and other calendars that can't be added to.
    var writable = true
}

protocol EventSource: AnyObject {
    var access: EventAccess { get }
    var changed: (() -> Void)? { get set }
    func ask(_ done: @escaping () -> Void)
    func calendars() -> [CalendarInfo]
    /// Calls back on the main thread.
    func events(from: Date, to: Date, in calendars: Set<String>, _ done: @escaping ([EventItem]) -> Void)
    /// Where Apple Calendar puts new events.
    var usualCalendar: String? { get }
    func add(_ draft: Draft, to calendar: String) throws
}

enum EventAccess { case unasked, allowed, denied }

final class AppleCalendar: EventSource {
    fileprivate let store = EKEventStore()
    private let queue = DispatchQueue(label: "events", qos: .userInitiated)
    private var hadAccess = false
    var changed: (() -> Void)?

    init() {
        NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in self?.changed?() }
    }

    var access: EventAccess {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: return .allowed
        case .notDetermined: return .unasked
        default: return .denied
        }
    }

    func ask(_ done: @escaping () -> Void) {
        store.requestFullAccessToEvents { _, _ in DispatchQueue.main.async(execute: done) }
    }

    func calendars() -> [CalendarInfo] {
        guard access == .allowed else { hadAccess = false; return [] }
        // A store made before the user allowed access can stay empty until it's reset.
        if !hadAccess { hadAccess = true; store.reset() }
        return store.calendars(for: .event)
            .map { CalendarInfo(id: $0.calendarIdentifier, title: $0.title, account: $0.source?.title ?? "", color: $0.color, writable: $0.allowsContentModifications) }
            .sorted { ($0.account, $0.title) < ($1.account, $1.title) }
    }

    func events(from: Date, to: Date, in calendars: Set<String>, _ done: @escaping ([EventItem]) -> Void) {
        queue.async { [store] in
            // An empty list would mean every calendar.
            let chosen = store.calendars(for: .event).filter { calendars.contains($0.calendarIdentifier) }
            let found = chosen.isEmpty ? [] : store.events(matching: store.predicateForEvents(withStart: from, end: to, calendars: chosen))
            let items = found.filter { $0.status != .canceled }.map {
                // A repeating event has one identifier for all its dates.
                EventItem(id: "\($0.eventIdentifier ?? "")|\($0.startDate.timeIntervalSince1970)", title: $0.title ?? "", color: $0.calendar.color,
                          start: $0.startDate, end: $0.endDate, allDay: $0.isAllDay,
                          call: VideoCall.link(in: [$0.url?.absoluteString, $0.location, $0.hasNotes ? $0.notes : nil]))
            }.sorted { ($0.allDay ? 0 : 1, $0.start, $0.title) < ($1.allDay ? 0 : 1, $1.start, $1.title) }
            DispatchQueue.main.async { done(items) }
        }
    }
}

extension AppleCalendar {
    var usualCalendar: String? { access == .allowed ? store.defaultCalendarForNewEvents?.calendarIdentifier : nil }

    func add(_ draft: Draft, to calendar: String) throws {
        let event = EKEvent(eventStore: store)
        event.title = draft.title
        event.startDate = draft.start
        event.endDate = draft.end
        event.isAllDay = draft.allDay
        event.calendar = store.calendar(withIdentifier: calendar)
        try store.save(event, span: .thisEvent, commit: true)
    }
}

/// Shows a day in Apple Calendar. macOS asks the user the first time.
enum CalendarApp {
    private static let id = "com.apple.iCal"

    static func show(_ day: Date, _ calendar: Calendar) {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
        // Opening it first means the script never waits for Calendar to start. Without permission, this is all that happens.
        NSWorkspace.shared.openApplication(at: app, configuration: .init()) { _, error in
            guard error == nil else { return }
            // This runs in the background, where waiting for the user's answer holds nothing up.
            guard mayControl() else { return }
            DispatchQueue.main.async { go(to: calendar.dateComponents([.year, .month, .day], from: day)) }
        }
    }

    private static func mayControl() -> Bool {
        let target = NSAppleEventDescriptor(bundleIdentifier: id)
        return AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, true) == noErr
    }

    private static func go(to day: DateComponents) {
        // The day is set to 1 first: setting the month on the 31st would skip over shorter months.
        let script = """
        set theDay to current date
        set day of theDay to 1
        set year of theDay to \(day.year!)
        set month of theDay to \(day.month!)
        set day of theDay to \(day.day!)
        set time of theDay to 43200
        with timeout of 5 seconds
            tell application id "\(id)"
                switch view to day view
                view calendar at theDay
            end tell
        end timeout
        """
        var error: NSDictionary?
        NSAppleScript(source: script)?.executeAndReturnError(&error)
        if let error { NSLog("Calendar didn't go to the day: %@", error) }
    }
}
