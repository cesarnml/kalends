// The calendar that drops from the menu bar, with the chosen day's events and the world clocks beside it or below it.
import SwiftUI

struct Actions {
    var settings: () -> Void = {}
    var show: (Date) -> Void = { _ in }
    var allowCalendars: () -> Void = {}
    var join: (URL) -> Void = { _ in }
    var resized: (CGSize) -> Void = { _ in }
}

/// Sizes at a scale of 1, which is the original's size.
enum Size {
    static let cell = CGSize(width: 59, height: 47), week: CGFloat = 25, header: CGFloat = 48, panel: CGFloat = 300
    static let month = CGSize(width: week + cell.width * 7, height: header + cell.height * 6)
    /// The tallest the panel gets in compact view.
    static let compactPanel: CGFloat = 420
    static let compact = CGSize(width: month.width, height: header + cell.height * 2)
}

struct RootView: View {
    @ObservedObject var model: CalendarModel
    @ObservedObject var weather: WeatherModel
    @ObservedObject var preferences: Preferences
    @Environment(\.colorScheme) private var scheme
    /// The side panel goes on the right when there's no room on the left.
    var panelOnRight = false
    /// Stands still in tests.
    var fixedNow: Date?
    var actions = Actions()

    private var theme: Theme { .named(preferences.theme, dark: preferences.paper == .dark || (preferences.paper == .system && scheme == .dark)) }

    var body: some View {
        let s = preferences.size
        Group {
            if preferences.compact {
                VStack(spacing: 0) { month(s); side(s, width: Size.month.width * s, limit: Size.compactPanel * s) }
            } else {
                HStack(alignment: .top, spacing: 0) {
                    if !panelOnRight { side(s, width: Size.panel * s, limit: Size.month.height * s) }
                    month(s)
                    if panelOnRight { side(s, width: Size.panel * s, limit: Size.month.height * s) }
                }
            }
        }
        .fixedSize()
        .background(GeometryReader { box in Color.clear.onChange(of: box.size, initial: true) { _, size in actions.resized(size) } })
        // The calendar's own corner stays put while the window catches up with its new size.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: panelOnRight ? .topLeading : .topTrailing)
    }

    private func month(_ s: CGFloat) -> some View { MonthView(model: model, preferences: preferences, theme: theme, s: s, actions: actions) }
    private func side(_ s: CGFloat, width: CGFloat, limit: CGFloat) -> some View {
        SidePanel(model: model, weather: weather, preferences: preferences, theme: theme, s: s, limit: limit, fixedNow: fixedNow, actions: actions).frame(width: width)
    }
}

// MARK: - Month

struct MonthView: View {
    @ObservedObject var model: CalendarModel
    @ObservedObject var preferences: Preferences
    let theme: Theme, s: CGFloat
    let actions: Actions
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 0) {
            header
            ForEach(0..<model.days.count / 7, id: \.self) { week($0) }
        }
        .frame(width: Size.month.width * s)
        .overlay(alignment: .bottomTrailing) { ResizeCorner(preferences: preferences, color: theme.weekNumber) }
        .overlay(Rectangle().strokeBorder(.black.opacity(0.35), lineWidth: 0.5).allowsHitTesting(false))
        .onHover { hovering = $0 }
    }

    private var header: some View {
        let symbols = model.calendar.shortStandaloneWeekdaySymbols, first = model.calendar.firstWeekday - 1
        return VStack(spacing: 0) {
            ZStack {
                Text(title).font(.custom("Lucida Grande", size: 17 * s).bold()).foregroundStyle(theme.headerText)
                    .shadow(color: .black.opacity(theme.headerIsDark ? 0.75 : 0), radius: 0.5, x: 0, y: 1.2 * s)
                HStack(spacing: 0) {
                    button("gearshape.fill", model.updateReady ? "Settings. A new version is ready" : "Settings") { actions.settings() }
                        .overlay(alignment: .topTrailing) {
                            if model.updateReady {
                                Circle().fill(theme.chosen[0]).overlay(Circle().strokeBorder(theme.chosenEdge, lineWidth: 0.5))
                                    .frame(width: 8 * s, height: 8 * s).padding(3 * s).allowsHitTesting(false)
                            }
                        }
                    Group {
                        button("chevron.left.2", "Previous year") { model.move(months: -12) }
                        button("chevron.left", "Previous month") { model.move(months: -1) }
                    }.opacity(hovering ? 1 : 0)
                    Spacer()
                    Group {
                        button("chevron.right", "Next month") { model.move(months: 1) }
                        button("chevron.right.2", "Next year") { model.move(months: 12) }
                    }.opacity(hovering ? 1 : 0)
                    button(preferences.compact ? "rectangle.expand.vertical" : "rectangle.compress.vertical", preferences.compact ? "Full view" : "Compact view") {
                        preferences.compact.toggle()
                    }
                }
                .padding(.horizontal, 6 * s)
                .animation(.easeOut(duration: 0.12), value: hovering)
            }
            .frame(height: 31 * s)
            HStack(spacing: 0) {
                Color.clear.frame(width: Size.week * s)
                ForEach(0..<7, id: \.self) { i in
                    Text(symbols[(first + i) % 7]).font(.custom("Lucida Grande", size: 9 * s)).foregroundStyle(theme.headerText)
                        .frame(width: Size.cell.width * s)
                }
            }
            .frame(height: 17 * s)
        }
        .background(LinearGradient(colors: theme.header, startPoint: .top, endPoint: .bottom))
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.18)).frame(height: 1) }
    }

    private var title: String {
        model.month.formatted(Date.FormatStyle(locale: .autoupdatingCurrent, calendar: model.calendar, timeZone: model.calendar.timeZone).month(.wide).year())
    }

    private func button(_ symbol: String, _ name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12.5 * s, weight: .bold)).foregroundStyle(theme.headerText)
                .shadow(color: .black.opacity(theme.headerIsDark ? 0.6 : 0), radius: 0.5, y: 1).frame(width: 30 * s, height: 28 * s).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(name).accessibilityLabel(name)
    }

    private func week(_ row: Int) -> some View {
        let days = Array(model.days[row * 7..<row * 7 + 7])
        return HStack(spacing: 0) {
            Text("\(Grid.weekNumber(days, model.calendar))").font(.custom("Lucida Grande", size: 8.5 * s)).foregroundStyle(theme.weekNumber)
                .frame(width: Size.week * s, height: Size.cell.height * s).background(theme.week)
                .overlay(alignment: .trailing) { Rectangle().fill(theme.line.opacity(0.6)).frame(width: 0.5) }
            ForEach(days, id: \.self) { day in
                DayCell(day: day, number: model.calendar.component(.day, from: day), inMonth: model.isInMonth(day), isToday: day == model.today,
                        chosen: day == model.selected, style: preferences.dayStyle, events: model.events[day] ?? [], theme: theme, s: s) {
                    // Counting clicks here keeps a single click instant.
                    if NSApp.currentEvent?.clickCount == 2 { actions.show(model.selected) } else { model.click(day) }
                }
            }
        }
        .overlay(alignment: .top) { Rectangle().fill(theme.line.opacity(0.55)).frame(height: 0.5) }
    }
}

struct DayCell: View {
    let day: Date, number: Int
    let inMonth: Bool, isToday: Bool, chosen: Bool, style: DayStyle
    let events: [EventItem]
    let theme: Theme, s: CGFloat
    let click: () -> Void

    var body: some View {
        ZStack {
            if !filled {
                (inMonth ? theme.cell : theme.outside)
                if !inMonth { Rectangle().strokeBorder(theme.outsideLine.opacity(0.8), lineWidth: 0.75) }
            }
            if chosen { ChosenDay(theme: theme, style: style, s: s) }
            Text("\(number)").font(.custom("Lucida Grande", size: 18 * s).weight(isToday ? .bold : .regular)).foregroundStyle(color)
                .shadow(color: .white.opacity(chosen && style == .brushed ? 0.45 : 0), radius: 0, y: 1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).padding(.leading, 6 * s).padding(.top, 2 * s)
            HStack(spacing: 2.5 * s) {
                ForEach(Array(dots.enumerated()), id: \.offset) { _, color in
                    Circle().fill(color).overlay(Circle().strokeBorder(.black.opacity(0.25), lineWidth: 0.5)).frame(width: 5.5 * s, height: 5.5 * s)
                }
            }
            .frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 7 * s)
        }
        .frame(width: Size.cell.width * s, height: Size.cell.height * s)
        .contentShape(Rectangle())
        .onTapGesture(perform: click)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted) + (events.isEmpty ? "" : ", \(events.count) \(events.count == 1 ? "event" : "events")"))
        .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
    }

    /// The chosen day has a color of its own behind it.
    private var filled: Bool { chosen && style != .outline }

    private var color: Color {
        if isToday { return filled ? theme.chosenToday : theme.today }
        return filled ? theme.chosenNumber : inMonth ? theme.number : theme.outsideNumber
    }

    /// One dot for each calendar with something on that day, up to four.
    private var dots: [Color] {
        var seen: [NSColor] = []
        for event in events where !seen.contains(event.color) { seen.append(event.color) }
        return seen.prefix(4).map { Color(nsColor: $0) }
    }
}

/// What marks the chosen day.
struct ChosenDay: View {
    let theme: Theme, style: DayStyle, s: CGFloat
    var body: some View {
        switch style {
        case .solid: theme.chosenFlat
        case .outline: Rectangle().strokeBorder(theme.today, lineWidth: 2.5 * s)
        case .brushed: Gold(theme: theme)
        }
    }
}

/// Brushed metal with a burnt edge, for the chosen day. Gold in the red theme.
struct Gold: View {
    let theme: Theme
    var body: some View {
        ZStack {
            LinearGradient(colors: theme.chosen, startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                // The same strokes every time: (where it starts, how wide, how bright).
                let strokes: [(CGFloat, CGFloat, Double)] = [(0.1, 1, 0.16), (0.28, 3.5, 0.12), (0.4, 0.6, 0.3), (0.62, 2, 0.13), (0.7, 0.5, 0.34), (0.95, 5, 0.1), (1.15, 0.7, 0.24), (1.3, 2.4, 0.1), (1.5, 0.8, 0.18)]
                for (at, width, light) in strokes {
                    var path = Path()
                    path.move(to: CGPoint(x: -2, y: size.height * at))
                    path.addQuadCurve(to: CGPoint(x: size.width + 2, y: size.height * (at - 0.75)), control: CGPoint(x: size.width * 0.55, y: size.height * (at - 0.3)))
                    context.stroke(path, with: .color(.white.opacity(light)), lineWidth: width)
                }
            }
            Rectangle().strokeBorder(theme.chosenEdge.opacity(0.55), lineWidth: 3).blur(radius: 2)
            Rectangle().strokeBorder(theme.chosenEdge.opacity(0.9), lineWidth: 1)
        }
        .clipped()
    }
}

/// Drag to resize. It follows the pointer on the screen, because the window moves while it grows.
struct ResizeCorner: View {
    @ObservedObject var preferences: Preferences
    let color: Color
    @State private var start: (mouse: NSPoint, scale: Double)?

    var body: some View {
        Canvas { context, size in
            for inset in [0.0, 4, 8] {
                var path = Path()
                path.move(to: CGPoint(x: inset + 2, y: size.height - 2))
                path.addLine(to: CGPoint(x: size.width - 2, y: inset + 2))
                context.stroke(path, with: .color(color.opacity(0.8)), lineWidth: 1)
            }
        }
        .frame(width: 15, height: 15)
        .contentShape(Rectangle())
        .help("Drag to resize")
        .accessibilityHidden(true)
        .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global).onChanged { _ in
            let mouse = NSEvent.mouseLocation
            guard let start else { start = (mouse, preferences.size); return }
            let height = preferences.compact ? Size.compact.height : Size.month.height
            let across = (mouse.x - start.mouse.x) / Size.month.width, down = (start.mouse.y - mouse.y) / height
            let change = abs(across) > abs(down) ? across : down
            preferences.scale = min(max(start.scale + change, Preferences.scales.lowerBound), preferences.roomFor)
        }.onEnded { _ in start = nil })
    }
}

// MARK: - Adding an event

struct AddRow: View {
    @ObservedObject var model: CalendarModel
    @ObservedObject var preferences: Preferences
    let theme: Theme, s: CGFloat
    @FocusState private var focused: Bool

    var body: some View {
        let draft = model.draft
        VStack(alignment: .leading, spacing: 5 * s) {
            TextField("", text: $model.typed, prompt: Text("Call with Luca Tue 3pm Munich").foregroundColor(theme.panelFaint.opacity(0.7)))
                .textFieldStyle(.plain).font(.custom("Trebuchet MS", size: 13 * s)).foregroundStyle(theme.panelText)
                .padding(.horizontal, 6 * s).padding(.vertical, 4 * s)
                .background(RoundedRectangle(cornerRadius: 5 * s).fill(theme.panelTop))
                .overlay(RoundedRectangle(cornerRadius: 5 * s).strokeBorder(theme.panelLine, lineWidth: 1))
                .focused($focused).onSubmit(model.add).accessibilityLabel("New event")
            if let problem = model.problem {
                Text(problem).font(.custom("Trebuchet MS", size: 11 * s)).foregroundStyle(theme.panelIsDark ? Color(hex: 0xFF8A7A) : Color(hex: 0xB3261E)).fixedSize(horizontal: false, vertical: true)
            }
            if let draft {
                VStack(alignment: .leading, spacing: 1 * s) {
                    Text(draft.title).font(.custom("Trebuchet MS", size: 12 * s)).foregroundStyle(theme.panelText).lineLimit(1)
                    Text(Self.when(draft, model.calendar)).font(.custom("Trebuchet MS", size: 11 * s)).foregroundStyle(theme.panelFaint)
                    if let there = Self.there(draft) { Text(there).font(.custom("Trebuchet MS", size: 11 * s)).foregroundStyle(theme.panelFaint) }
                }
                HStack(spacing: 6 * s) {
                    if let target = model.target {
                        Menu {
                            ForEach(model.writable) { calendar in Button("\(calendar.title) (\(calendar.account))") { preferences.addsTo = calendar.id } }
                        } label: {
                            HStack(spacing: 4 * s) {
                                Circle().fill(Color(nsColor: target.color)).frame(width: 8 * s, height: 8 * s)
                                Text(target.title).lineLimit(1)
                                Image(systemName: "chevron.up.chevron.down").font(.system(size: 7 * s))
                            }
                            .font(.custom("Trebuchet MS", size: 11.5 * s)).foregroundStyle(theme.panelText).contentShape(Rectangle())
                        }
                        .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("The calendar it goes in")
                        Spacer(minLength: 4)
                        Button(action: model.add) {
                            Text("Add Event").font(.custom("Trebuchet MS", size: 11.5 * s)).foregroundStyle(theme.headerText)
                                .padding(.horizontal, 9 * s).padding(.vertical, 3 * s)
                                .background(RoundedRectangle(cornerRadius: 5 * s).fill(LinearGradient(colors: theme.header, startPoint: .top, endPoint: .bottom)))
                                .overlay(RoundedRectangle(cornerRadius: 5 * s).strokeBorder(theme.headerText.opacity(0.25), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("None of your calendars can be added to.").font(.custom("Trebuchet MS", size: 11 * s)).foregroundStyle(theme.panelFaint)
                    }
                }
            }
        }
        .padding(8 * s)
        .onAppear { DispatchQueue.main.async { focused = true } }
    }

    static func when(_ draft: Draft, _ calendar: Calendar) -> String {
        let style = Date.FormatStyle(locale: .autoupdatingCurrent, calendar: calendar, timeZone: calendar.timeZone)
        let day = draft.start.formatted(style.weekday(.abbreviated).month(.abbreviated).day().year())
        if draft.allDay { return "\(day), all day" }
        return "\(day), \(draft.start.formatted(style.hour().minute())) to \(draft.end.formatted(style.hour().minute()))"
    }

    /// "3:00 PM Tue in Munich", to check it against what was typed.
    static func there(_ draft: Draft) -> String? {
        draft.city.map { city in
            let style = Date.FormatStyle(locale: .autoupdatingCurrent, calendar: Grid.calendar(timeZone: city.timeZone), timeZone: city.timeZone)
            return "\(draft.start.formatted(style.hour().minute())) \(draft.start.formatted(style.weekday(.abbreviated))) in \(city.name)"
        }
    }
}

// MARK: - Side panel

struct SidePanel: View {
    @ObservedObject var model: CalendarModel
    @ObservedObject var weather: WeatherModel
    @ObservedObject var preferences: Preferences
    let theme: Theme, s: CGFloat, limit: CGFloat
    let fixedNow: Date?
    let actions: Actions

    var body: some View {
        let events = model.events[model.selected] ?? []
        VStack(spacing: 0) {
            HStack {
                Text(heading).font(.custom("Trebuchet MS", size: 12 * s)).foregroundStyle(theme.panelFaint).lineLimit(1)
                Spacer()
                if model.access == .allowed {
                    button("plus", model.adding ? "Cancel" : "Add an event (⌘N)", on: model.adding) { model.adding ? model.stopAdding() : model.startAdding() }
                }
                button(model.pinned ? "pin.fill" : "pin", model.pinned ? "Unpin" : "Keep Kalends open", on: model.pinned) { model.pinned.toggle() }
                button("calendar", "Show this day in Calendar", on: false) { actions.show(model.selected) }
            }
            .padding(.horizontal, 9 * s).frame(height: 26 * s).background(theme.panelTop)
            line
            if model.adding, model.access == .allowed { AddRow(model: model, preferences: preferences, theme: theme, s: s); line }
            if model.access == .denied { denied; if !preferences.cities.isEmpty { line } }
            else if !events.isEmpty {
                // Scrolls only when the day is too full to fit.
                ViewThatFits(in: .vertical) {
                    list(events)
                    ScrollView { list(events) }
                }
                if !preferences.cities.isEmpty { line }
            }
            if !preferences.cities.isEmpty { clocks }
        }
        .frame(maxHeight: limit, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
        .background(theme.panel)
        .overlay(Rectangle().strokeBorder(theme.panelLine, lineWidth: 1).allowsHitTesting(false))
        // For what macOS draws itself, such as selected text.
        .environment(\.colorScheme, theme.panelIsDark ? .dark : .light)
    }

    private func button(_ symbol: String, _ name: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12 * s)).foregroundStyle(on ? theme.panelText : theme.panelFaint)
                .frame(width: 19 * s, height: 22 * s).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(name).accessibilityLabel(name)
    }

    private var line: some View { Rectangle().fill(theme.panelLine).frame(height: 1) }

    private var heading: String {
        let c = model.calendar
        let day = model.selected.formatted(Date.FormatStyle(locale: .autoupdatingCurrent, calendar: c, timeZone: c.timeZone).weekday(.wide).month(.wide).day().year())
        return model.soloTitle.map { "\(day) · \($0)" } ?? day
    }

    private func list(_ events: [EventItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(events) { event in
                HStack(alignment: .firstTextBaseline, spacing: 7 * s) {
                    Text(label(event)).font(.custom("Trebuchet MS", size: 11.5 * s)).foregroundStyle(ink(on: event.color))
                        .lineLimit(1).fixedSize().padding(.horizontal, 5 * s).padding(.vertical, 2 * s)
                        .background(RoundedRectangle(cornerRadius: 4.5 * s).fill(Color(nsColor: event.color)))
                    Text(event.title.isEmpty ? "No title" : event.title).font(.custom("Trebuchet MS", size: 12.5 * s)).foregroundStyle(theme.panelText).lineLimit(2)
                    Spacer(minLength: 0)
                    if let call = event.call, event.end > fixedNow ?? Date() {
                        Button { actions.join(call) } label: {
                            Label("Join", systemImage: "video.fill").font(.custom("Trebuchet MS", size: 11 * s)).foregroundStyle(.white)
                                .padding(.horizontal, 6 * s).padding(.vertical, 2 * s).background(Capsule().fill(Color(hex: 0x1F8A3B)))
                        }
                        .buttonStyle(.plain).fixedSize().help(call.host ?? "")
                    }
                }
                .padding(.horizontal, 7 * s).padding(.vertical, 4.5 * s)
                .contentShape(Rectangle())
                .onTapGesture { if NSApp.currentEvent?.clickCount == 2 { actions.show(model.selected) } }
                .help(event.title)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 2 * s)
    }

    /// An event that began on an earlier day and goes on through this one reads as all day.
    private func label(_ event: EventItem) -> String {
        let day = model.selected, next = Grid.add(1, to: day, model.calendar)
        if event.allDay || (event.start < day && event.end >= next) { return "All Day" }
        if event.start < day { return "Until \(event.end.formatted(date: .omitted, time: .shortened))" }
        return event.start.formatted(date: .omitted, time: .shortened)
    }

    private func ink(on color: NSColor) -> Color {
        guard let c = color.usingColorSpace(.sRGB) else { return .white }
        return 0.299 * c.redComponent + 0.587 * c.greenComponent + 0.114 * c.blueComponent > 0.66 ? .black : .white
    }

    private var denied: some View {
        VStack(alignment: .leading, spacing: 7 * s) {
            Text("Kalends needs Full Access to your calendars to show your events.").font(.custom("Trebuchet MS", size: 12 * s)).foregroundStyle(theme.panelText)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Calendar Privacy Settings", action: actions.allowCalendars).controlSize(.small)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(9 * s)
    }

    private var clocks: some View {
        // Ticks on the minute, and only while the calendar is open.
        TimelineView(.everyMinute) { context in
            let now = fixedNow ?? context.date
            VStack(spacing: 0) { ForEach(preferences.cities) { clock($0, now) } }.padding(.vertical, 4 * s)
                // Only matters when it's pinned. Nothing is fetched again until it's stale.
                .onChange(of: context.date) { if preferences.showsWeather { weather.refresh(preferences.cities) } }
        }
        .layoutPriority(1)
    }

    private func clock(_ city: City, _ now: Date) -> some View {
        let reading = ClockReading(city, now: now, chosen: model.selected, home: model.calendar.timeZone)
        return VStack(alignment: .trailing, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6 * s) {
                Text(city.name).font(.custom("Trebuchet MS", size: 12.5 * s)).foregroundStyle(theme.panelText).lineLimit(1)
                Spacer(minLength: 4)
                if let day = reading.day { Text(day).font(.custom("Trebuchet MS", size: 11 * s)).foregroundStyle(theme.panelFaint).fixedSize() }
                Text(reading.time).font(.custom("Trebuchet MS", size: 12.5 * s).monospacedDigit()).foregroundStyle(theme.panelText).fixedSize()
                Text(reading.gap).font(.custom("Trebuchet MS", size: 11 * s)).foregroundStyle(theme.panelFaint).fixedSize().frame(minWidth: 40 * s, alignment: .trailing)
                if preferences.showsWeather { sky(city, now) }
            }
            if let then = reading.gapThen {
                Text("\(then) on \(shortDay)").font(.custom("Trebuchet MS", size: 9.5 * s)).foregroundStyle(theme.panelFaint)
                    .padding(.trailing, preferences.showsWeather ? 52 * s : 0)
            }
        }
        .padding(.horizontal, 9 * s).padding(.vertical, 2.5 * s)
        .opacity(reading.awake ? 1 : 0.5)
        .accessibilityElement(children: .combine)
    }

    private func sky(_ city: City, _ now: Date) -> some View {
        let sky = weather.now(in: city, at: now)
        return HStack(spacing: 3 * s) {
            if let sky {
                Image(systemName: sky.symbol).symbolRenderingMode(theme.panelIsDark ? .multicolor : .monochrome).font(.system(size: 10 * s))
                    .frame(width: 16 * s).accessibilityLabel(sky.name)
                Text(preferences.unit.text(sky.celsius)).font(.custom("Trebuchet MS", size: 11.5 * s))
            }
        }
        .foregroundStyle(theme.panelText).fixedSize().frame(width: 46 * s, alignment: .trailing)
        .help(sky?.name ?? "")
    }

    private var shortDay: String {
        model.selected.formatted(Date.FormatStyle(locale: .autoupdatingCurrent, calendar: model.calendar, timeZone: model.calendar.timeZone).month(.abbreviated).day())
    }
}
