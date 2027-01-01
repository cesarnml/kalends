// The menu bar icon and the window that drops from it.
import Carbon
import Combine
import SwiftUI

/// Takes the keyboard without bringing Kalends in front of the app being used.
final class DropPanel: NSPanel {
    var key: (NSEvent) -> Bool = { _ in false }

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        level = .popUpMenu
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        allowsToolTipsWhenApplicationIsInactive = true
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { true }
    override func sendEvent(_ event: NSEvent) { if event.type != .keyDown || !key(event) { super.sendEvent(event) } }
    override func performKeyEquivalent(with event: NSEvent) -> Bool { (event.type == .keyDown && key(event)) || super.performKeyEquivalent(with: event) }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let preferences: Preferences
    let model: CalendarModel
    private let weather: WeatherModel
    private let updates = Updates()
    private lazy var hotKey = HotKey { [weak self] in self?.toggle() }
    private var item: NSStatusItem!
    private var panel: DropPanel?
    private var panelOnRight = false
    private var closedAt = Date.distantPast
    private var clicks: Any?
    private var lastClick: NSPoint?
    private var settings: NSWindow?
    /// Settings is open, so the calendar stays up to show what changes.
    private var previewing = false
    private var watching: Set<AnyCancellable> = []

    init(_ preferences: Preferences = Preferences(), _ source: EventSource = AppleCalendar(), _ weather: WeatherModel = WeatherModel()) {
        self.weather = weather
        self.preferences = preferences
        model = CalendarModel(preferences, source)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = mainMenu()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.target = self
        item.button?.action = #selector(iconClicked)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])

        updates.start()
        updates.$ready.removeDuplicates().receive(on: DispatchQueue.main).sink { [weak self] in self?.model.updateReady = $0 != nil }.store(in: &watching)
        // macOS's question took the keyboard.
        model.answered = { [weak self] in self?.panel?.makeKey() }
        preferences.$icon.removeDuplicates().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.drawIcon() }.store(in: &watching)
        preferences.$shortcut.removeDuplicates().receive(on: DispatchQueue.main).sink { [weak self] in self?.hotKey.set($0) }.store(in: &watching)
        // Anything that changes what the calendar looks like shows the calendar.
        let looks: [AnyPublisher<Void, Never>] = [
            preferences.$theme.dropFirst().map { _ in }.eraseToAnyPublisher(), preferences.$paper.dropFirst().map { _ in }.eraseToAnyPublisher(),
            preferences.$dayStyle.dropFirst().map { _ in }.eraseToAnyPublisher(),
            preferences.$firstWeekday.dropFirst().map { _ in }.eraseToAnyPublisher(), preferences.$cities.dropFirst().map { _ in }.eraseToAnyPublisher(),
            preferences.$showsWeather.dropFirst().map { _ in }.eraseToAnyPublisher(), preferences.$unit.dropFirst().map { _ in }.eraseToAnyPublisher(),
            preferences.$hiddenCalendars.dropFirst().map { _ in }.eraseToAnyPublisher(),
        ]
        Publishers.MergeMany(looks).receive(on: DispatchQueue.main).sink { [weak self] in self?.preview() }.store(in: &watching)
        model.$pinned.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] in self?.panel?.level = $0 ? .floating : .popUpMenu }.store(in: &watching)
        let center = NotificationCenter.default, workspace = NSWorkspace.shared.notificationCenter
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange, NSLocale.currentLocaleDidChangeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.dateChanged() }
        }
        workspace.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in self?.dateChanged() }

        // Otherwise the first launch looks as if nothing happened.
        if !UserDefaults.standard.bool(forKey: "launched") {
            UserDefaults.standard.set(true, forKey: "launched")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.open() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { open() }
        return true
    }

    private func dateChanged() { model.dateChanged(); drawIcon() }
    private func drawIcon() { item.button?.image = MenuIcon.image(preferences.icon, Date(), model.calendar) }

    // MARK: The icon

    @objc private func iconClicked() {
        lastClick = NSEvent.mouseLocation
        let event = NSApp.currentEvent
        if event?.type == .rightMouseDown || event?.modifierFlags.contains(.control) == true { showMenu() } else { toggle() }
    }

    private func showMenu() {
        close()
        let menu = NSMenu()
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        menu.addItem(withTitle: "Kalends \(version)", action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        if Updates.included {
            menu.addItem(withTitle: updates.ready.map { "Install Kalends \($0)…" } ?? "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "").target = self
        }
        menu.addItem(withTitle: "Quit Kalends", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func checkForUpdates() { updates.check() }

    // MARK: The calendar

    private func toggle() {
        // The click that closed the calendar was this one, on the icon.
        if panel == nil, Date().timeIntervalSince(closedAt) < 0.2 { return }
        panel == nil ? open() : close()
    }

    private func preview() {
        guard let settings, settings.isVisible else { return }
        previewing = true
        if panel == nil { open(takingKeyboard: false) } else if preferences.showsWeather { weather.refresh(preferences.cities) }
        uncover(settings)
    }

    /// Moves Settings out from under the calendar.
    private func uncover(_ settings: NSWindow) {
        guard let panel, settings.frame.intersects(panel.frame) else { return }
        let area = screen.visibleFrame, gap: CGFloat = 16
        var origin = settings.frame.origin
        if panel.frame.minX - gap - settings.frame.width >= area.minX { origin.x = panel.frame.minX - gap - settings.frame.width }
        else if panel.frame.maxX + gap + settings.frame.width <= area.maxX { origin.x = panel.frame.maxX + gap }
        else { origin.y = max(area.minY, panel.frame.minY - gap - settings.frame.height) }
        settings.setFrameOrigin(origin)
    }

    private func open(takingKeyboard: Bool = true) {
        guard panel == nil else { return }
        let panel = DropPanel()
        self.panel = panel
        fitScale()
        let area = screen.visibleFrame, s = preferences.size
        let calendarX = min(max(iconX - Size.month.width * s / 2, area.minX), area.maxX - Size.month.width * s)
        panelOnRight = calendarX - Size.panel * s < area.minX
        model.open()
        if preferences.showsWeather { weather.refresh(preferences.cities) }
        let actions = Actions(settings: { [weak self] in self?.showSettings() },
                              show: { [weak self] in self?.showInCalendar($0) },
                              allowCalendars: { [weak self] in self?.stepAside(); Links.calendarPrivacy() },
                              join: { [weak self] in self?.stepAside(); NSWorkspace.shared.open($0) },
                              resized: { [weak self] in self?.place($0) })
        let host = NSHostingView(rootView: RootView(model: model, weather: weather, preferences: preferences, panelOnRight: panelOnRight, actions: actions))
        host.sizingOptions = []
        panel.contentView = host
        panel.delegate = self
        panel.key = { [weak self] in self?.key($0) ?? false }
        host.layoutSubtreeIfNeeded()
        place(host.fittingSize)
        if takingKeyboard { panel.makeKeyAndOrderFront(nil) } else { panel.orderFrontRegardless() }
        clicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, !model.asking, !previewing else { return }
            stepAside()
        }
        DispatchQueue.main.async { [weak self] in if self?.panel != nil { self?.item.button?.highlight(true) } }
    }

    /// Closes unless the calendar is pinned.
    private func stepAside() { if !model.pinned { close() } }

    private func close() {
        guard let panel else { return }
        previewing = false
        self.panel = nil
        closedAt = Date()
        if let clicks { NSEvent.removeMonitor(clicks) }
        clicks = nil
        item.button?.highlight(false)
        model.close()
        panel.delegate = nil
        panel.orderOut(nil)
        // Lets go of the clocks, so nothing ticks while the calendar is closed.
        panel.contentView = nil
    }

    func windowDidResignKey(_ notification: Notification) {
        // macOS's question about calendar access takes the keyboard. The calendar waits behind it.
        if notification.object as? NSWindow === panel, !model.asking, !previewing { stepAside() }
    }

    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === settings, previewing else { return }
        previewing = false
        stepAside()
    }

    /// The icon's place, once macOS has told it. Since macOS 27 that can be never: the icon reports an empty frame in the corner.
    private var iconFrame: NSRect? {
        guard let frame = item.button?.window?.frame, frame.height > 0,
              NSScreen.screens.contains(where: { $0.frame.contains(NSPoint(x: frame.midX, y: frame.midY)) && frame.midY > $0.frame.midY }) else { return nil }
        return frame
    }
    private var iconPoint: NSPoint? { iconFrame.map { NSPoint(x: $0.midX, y: $0.midY) } ?? lastClick }
    private var screen: NSScreen {
        iconPoint.flatMap { point in NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } } ?? NSScreen.main ?? NSScreen.screens[0]
    }
    /// The right edge when the icon hasn't been found or clicked yet.
    private var iconX: CGFloat { iconPoint.map(\.x) ?? screen.visibleFrame.maxX }

    /// Keeps the calendar from being bigger than the screen.
    private func fitScale() {
        let area = screen.visibleFrame
        let width = preferences.compact ? Size.month.width : Size.month.width + Size.panel
        let height = preferences.compact ? Size.compact.height + Size.compactPanel : Size.month.height
        let most = max(Preferences.scales.lowerBound, min(area.width / width, area.height / height))
        let room = min(most, Preferences.scales.upperBound)
        if preferences.roomFor != room { preferences.roomFor = room }
    }

    /// The calendar hangs centered under the icon when there's room, and the side panel goes around it.
    private func place(_ size: CGSize) {
        guard let panel, size.width > 0 else { return }
        fitScale()
        let area = screen.visibleFrame, width = Size.month.width * preferences.size
        let left = preferences.compact || panelOnRight ? 0 : size.width - width
        let x = min(max(iconX - width / 2 - left, area.minX), area.maxX - size.width)
        let frame = NSRect(x: x.rounded(), y: (area.maxY - size.height).rounded(), width: size.width, height: size.height)
        guard frame != panel.frame else { return }
        panel.setFrame(frame, display: true)
        DispatchQueue.main.async { panel.invalidateShadow() }
    }

    private func showInCalendar(_ day: Date) {
        let calendar = model.calendar
        stepAside()
        DispatchQueue.main.async { CalendarApp.show(day, calendar) }
    }

    /// The original's shortcuts.
    private func key(_ event: NSEvent) -> Bool {
        let command = event.modifierFlags.contains(.command)
        if model.adding, panel?.firstResponder is NSText {
            // The keys belong to the text being typed.
            guard Int(event.keyCode) == kVK_Escape, (panel?.firstResponder as? NSTextView)?.hasMarkedText() != true else { return false }
            model.stopAdding()
            return true
        }
        guard event.modifierFlags.isDisjoint(with: [.control, .option, .shift]) else { return false }
        switch Int(event.keyCode) {
        case kVK_LeftArrow: command ? model.move(months: -1) : model.move(days: -1)
        case kVK_RightArrow: command ? model.move(months: 1) : model.move(days: 1)
        case kVK_UpArrow: command ? model.move(months: -12) : model.move(days: -7)
        case kVK_DownArrow: command ? model.move(months: 12) : model.move(days: 7)
        case kVK_Space where !command: model.choose(model.today)
        case kVK_Return where !command, kVK_ANSI_KeypadEnter where !command: showInCalendar(model.selected)
        case kVK_Escape: close()
        default:
            switch (command, event.charactersIgnoringModifiers ?? "") {
            case (true, "1"): preferences.compact = false
            case (true, "2"): preferences.compact = true
            case (true, "n"): model.startAdding()
            case (true, ","): showSettings()
            case (true, "q"): NSApp.terminate(nil)
            case (false, let text): guard let number = Int(text), (1...9).contains(number) else { return false }; model.soloCalendar(number - 1)
            default: return false
            }
        }
        return true
    }

    // MARK: Settings

    @objc private func showSettings() {
        stepAside()
        if settings == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 640), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            window.title = "Kalends Settings"
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.contentView = NSHostingView(rootView: SettingsView(model: model, preferences: preferences, hotKey: hotKey, updates: updates))
            window.setContentSize(NSSize(width: 460, height: min(640, screen.visibleFrame.height - 60)))
            window.center()
            settings = window
        }
        model.reload()
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }

    /// Never seen, but it makes ⌘C, ⌘V, ⌘W and the rest work in Settings.
    private func mainMenu() -> NSMenu {
        let main = NSMenu()
        func add(_ title: String, _ items: [(String, Selector, String)]) {
            let menu = NSMenu(title: title)
            for (title, action, key) in items { menu.addItem(withTitle: title, action: action, keyEquivalent: key) }
            main.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
        }
        add("Kalends", [("Settings…", #selector(showSettings), ","), ("Quit Kalends", #selector(NSApplication.terminate), "q")])
        add("Edit", [("Undo", Selector(("undo:")), "z"), ("Redo", Selector(("redo:")), "Z"), ("Cut", #selector(NSText.cut), "x"), ("Copy", #selector(NSText.copy(_:)), "c"),
                     ("Paste", #selector(NSText.paste), "v"), ("Select All", #selector(NSText.selectAll), "a")])
        add("Window", [("Close", #selector(NSWindow.performClose), "w"), ("Minimize", #selector(NSWindow.performMiniaturize), "m")])
        return main
    }
}
