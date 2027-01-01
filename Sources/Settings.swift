// The one settings window.
import MapKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var model: CalendarModel
    @ObservedObject var preferences: Preferences
    @ObservedObject var hotKey: HotKey
    @ObservedObject var updates: Updates
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginNeedsApproval = false

    var body: some View {
        Form {
            if let version = updates.ready {
                Section { LabeledContent("Kalends \(version) is ready") { Button("Install Kalends \(version)…") { updates.check() } } }
            }
            Section("Menu Bar") {
                LabeledContent("Icon") {
                    HStack(spacing: 8) {
                        ForEach(IconStyle.allCases, id: \.self, content: icon)
                    }
                }
                LabeledContent("Shortcut to open Kalends") { ShortcutRecorder(preferences: preferences, hotKey: hotKey) }
                if hotKey.taken, let shortcut = preferences.shortcut {
                    Text("Another app already uses \(shortcut.title). Pick a different shortcut.").font(.callout).foregroundStyle(.red)
                }
                Toggle("Open Kalends at login", isOn: Binding(get: { opensAtLogin }, set: setLogin))
                if loginNeedsApproval {
                    Button("Allow Kalends in Login Items") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            Section("Calendar") {
                LabeledContent("Theme") {
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 1) {
                            ForEach(ThemeName.allCases, id: \.self) { name in
                                Button { preferences.theme = name } label: { ThemeSwatch(theme: .named(name, dark: preferences.paper == .dark), style: preferences.dayStyle, chosen: preferences.theme == name) }
                                    .buttonStyle(.plain).help(name.title).accessibilityLabel(name.title).accessibilityAddTraits(preferences.theme == name ? .isSelected : [])
                            }
                        }
                        Text(preferences.theme.title).font(.callout).foregroundStyle(.secondary)
                    }
                }
                Picker("Days", selection: $preferences.paper) {
                    Text("White").tag(Paper.white)
                    Text("Dark").tag(Paper.dark)
                    Text("Match macOS").tag(Paper.system)
                }
                Picker("Chosen day", selection: $preferences.dayStyle) {
                    ForEach(DayStyle.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("First day of the week", selection: $preferences.firstWeekday) {
                    Text("Match macOS").tag(0)
                    Divider()
                    ForEach([2, 7, 1], id: \.self) { Text(Calendar.autoupdatingCurrent.standaloneWeekdaySymbols[$0 - 1]).tag($0) }
                }
            }
            Section("World Clocks") {
                ForEach(Array(preferences.cities.enumerated()), id: \.element.id) { index, city in
                    HStack(spacing: 10) {
                        Text(city.name)
                        Spacer()
                        row("chevron.up", "Move \(city.name) up", off: index == 0) { preferences.cities.swapAt(index, index - 1) }
                        row("chevron.down", "Move \(city.name) down", off: index == preferences.cities.count - 1) { preferences.cities.swapAt(index, index + 1) }
                        row("minus.circle.fill", "Remove \(city.name)", off: false) { preferences.cities.removeAll { $0.id == city.id } }
                    }
                }
                if preferences.cities.count < City.most { CityPicker(preferences: preferences) }
                else { Text("\(City.most) clocks is the most that fit. Remove one to add another.").font(.callout).foregroundStyle(.secondary) }
            }
            Section("Weather") {
                Toggle("Show the weather in each city", isOn: $preferences.showsWeather)
                if preferences.showsWeather {
                    Picker("Temperature", selection: $preferences.unit) {
                        Text("Match macOS").tag(TemperatureUnit.system)
                        Text("Celsius").tag(TemperatureUnit.celsius)
                        Text("Fahrenheit").tag(TemperatureUnit.fahrenheit)
                    }
                    Link("Weather data by Open-Meteo.com", destination: URL(string: "https://open-meteo.com/")!).font(.callout)
                }
            }
            Section("Show Events From") {
                if model.access != .allowed {
                    Text("Kalends needs Full Access to your calendars to show your events.")
                    Button("Open Calendar Privacy Settings") { Links.calendarPrivacy() }
                }
                ForEach(model.calendars) { calendar in
                    Toggle(isOn: Binding(get: { !preferences.hiddenCalendars.contains(calendar.id) },
                                         set: { if $0 { preferences.hiddenCalendars.remove(calendar.id) } else { preferences.hiddenCalendars.insert(calendar.id) } })) {
                        HStack(spacing: 7) {
                            Circle().fill(Color(nsColor: calendar.color)).frame(width: 9, height: 9)
                            Text(calendar.title)
                            Text(calendar.account).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if Updates.included {
                Section("Updates") {
                    Toggle("Check for updates every day", isOn: Binding(get: { updates.automatic }, set: { updates.automatic = $0 }))
                    LabeledContent("Kalends \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")") { Button("Check for Updates…") { updates.check() } }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            opensAtLogin = SMAppService.mainApp.status == .enabled
            if opensAtLogin { loginNeedsApproval = false }
            model.reload()
        }
    }

    private func icon(_ style: IconStyle) -> some View {
        Button { preferences.icon = style } label: {
            Image(nsImage: MenuIcon.image(style, Date(), model.calendar)).padding(7)
                .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.08)))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor, lineWidth: preferences.icon == style ? 2 : 0))
        }
        .buttonStyle(.plain).help(style.title).accessibilityLabel(style.title).accessibilityAddTraits(preferences.icon == style ? .isSelected : [])
    }

    private func row(_ symbol: String, _ name: String, off: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).foregroundStyle(.secondary).contentShape(Rectangle()) }
            .buttonStyle(.plain).disabled(off).opacity(off ? 0.3 : 1).help(name).accessibilityLabel(name)
    }

    private func setLogin(_ on: Bool) {
        if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
        let status = SMAppService.mainApp.status
        opensAtLogin = status == .enabled
        loginNeedsApproval = on && status == .requiresApproval
    }
}

enum Links {
    static func calendarPrivacy() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
    }
}

// MARK: - Adding a city

/// Looks cities up with Apple Maps, and among macOS's own time zones, which also work offline.
final class CitySearch: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    enum Match: Identifiable {
        case known(City), place(MKLocalSearchCompletion)
        var id: String {
            switch self {
            case .known(let city): return city.id
            case .place(let place): return place.title + "|" + place.subtitle
            }
        }
        var title: String {
            switch self {
            case .known(let city): return city.name
            case .place(let place): return place.title
            }
        }
    }

    @Published var text = "" { didSet { if text != oldValue { look() } } }
    @Published private(set) var matches: [Match] = []
    @Published private(set) var problem: String?
    private let completer = MKLocalSearchCompleter()
    private var search: MKLocalSearch?

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
        // The whole world, so nearby streets don't push cities out.
        completer.region = MKCoordinateRegion(.world)
        if #available(macOS 15, *) { completer.addressFilter = MKAddressFilter(including: [.locality, .administrativeArea]) }
    }

    private func look() {
        problem = nil
        let text = text.trimmingCharacters(in: .whitespaces)
        show([])
        if text.isEmpty { completer.cancel() } else { completer.queryFragment = text }
    }

    private func show(_ places: [MKLocalSearchCompletion]) {
        let known = City.offline(matching: text)
        // Apple Maps knows the same cities and more, so macOS's list is for UTC and for being offline.
        matches = Array(((places.isEmpty ? known : known.filter(\.isUTC)).map(Match.known) + places.map(Match.place)).prefix(6))
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        show(completer.results)
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) { show([]) }

    func pick(_ match: Match, _ done: @escaping (City) -> Void) {
        switch match {
        case .known(let city): finish(city, done)
        case .place(let place):
            search?.cancel()
            let search = MKLocalSearch(request: .init(completion: place))
            self.search = search
            search.start { [weak self] response, error in
                if (error as? MKError)?.code == .loadingThrottled || response == nil { self?.problem = "Couldn't look up \(place.title). Check your internet connection and try again."; return }
                guard let item = response?.mapItems.first, let zone = item.timeZone else { self?.problem = "Couldn't find the time in \(place.title)."; return }
                // "Munich, Bavaria, Germany" is just "Munich" on a clock.
                let name = item.placemark.locality ?? place.title.components(separatedBy: ",")[0]
                self?.finish(City(name: name, zone: zone.identifier, latitude: item.placemark.coordinate.latitude, longitude: item.placemark.coordinate.longitude), done)
            }
        }
    }

    private func finish(_ city: City, _ done: (City) -> Void) { text = ""; done(city) }
}

struct CityPicker: View {
    @ObservedObject var preferences: Preferences
    @StateObject private var search = CitySearch()

    var body: some View {
        TextField("Add a city", text: $search.text, prompt: Text("City name"))
            .onSubmit { if let first = search.matches.first { add(first) } }
        ForEach(search.matches) { match in
            Button { add(match) } label: {
                HStack {
                    Image(systemName: "plus.circle.fill").foregroundStyle(.green)
                    Text(match.title)
                    if case .place(let place) = match, !place.subtitle.isEmpty { Text(place.subtitle).foregroundStyle(.secondary) }
                    Spacer()
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        if let problem = search.problem { Text(problem).font(.callout).foregroundStyle(.red) }
    }

    private func add(_ match: CitySearch.Match) {
        search.pick(match) { city in
            guard preferences.cities.count < City.most, !preferences.cities.contains(where: { $0.id == city.id }) else { return }
            preferences.cities.append(city)
        }
    }
}
