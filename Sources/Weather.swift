// The weather in each city, from Open-Meteo: no account or key, and free for apps that don't charge or show ads.
// Apple's own service can't be used by an app that's downloaded outside the App Store.
import SwiftUI

enum TemperatureUnit: String, CaseIterable {
    case system, celsius, fahrenheit
    func text(_ celsius: Double, locale: Locale = .autoupdatingCurrent) -> String {
        let unit = self == .celsius ? .celsius : self == .fahrenheit ? .fahrenheit : UnitTemperature(forLocale: locale)
        let value = Measurement(value: celsius, unit: UnitTemperature.celsius).converted(to: unit).value.rounded()
        // Minus zero would read as "−0°".
        return (value < 0 ? "−" : "") + "\(Int(abs(value)))°"
    }
}

struct Weather: Equatable {
    var celsius: Double
    /// The WMO's code for the kind of weather.
    var code: Int
    var isDay: Bool
    var fetched: Date

    private var kind: (symbol: String, name: String) {
        switch code {
        case 0, 1: return (isDay ? "sun.max.fill" : "moon.stars.fill", "Clear")
        case 2: return (isDay ? "cloud.sun.fill" : "cloud.moon.fill", "Partly cloudy")
        case 45, 48: return ("cloud.fog.fill", "Fog")
        case 51...57: return ("cloud.drizzle.fill", "Drizzle")
        case 61, 63, 80, 81: return ("cloud.rain.fill", "Rain")
        case 65, 82: return ("cloud.heavyrain.fill", "Heavy rain")
        case 66, 67: return ("cloud.sleet.fill", "Freezing rain")
        case 71...77, 85, 86: return ("cloud.snow.fill", "Snow")
        case 95...99: return ("cloud.bolt.rain.fill", "Thunderstorm")
        default: return ("cloud.fill", "Cloudy")
        }
    }
    var symbol: String { kind.symbol }
    var name: String { kind.name }
}

final class WeatherModel: ObservableObject {
    /// By `City.id`.
    @Published private(set) var weather: [String: Weather] = [:]
    private let clock: () -> Date
    private let fetch: (URL, @escaping (Data?) -> Void) -> Void
    private var busy = false

    /// Older than `stale` gets fetched again. Older than `useless` isn't shown.
    static let stale: TimeInterval = 20 * 60, useless: TimeInterval = 3 * 3600

    init(clock: @escaping () -> Date = Date.init, fetch: @escaping (URL, @escaping (Data?) -> Void) -> Void = WeatherModel.download) {
        self.clock = clock
        self.fetch = fetch
    }

    static func download(_ url: URL, _ done: @escaping (Data?) -> Void) {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        URLSession.shared.dataTask(with: request) { data, response, _ in
            let good = (response as? HTTPURLResponse)?.statusCode == 200
            DispatchQueue.main.async { done(good ? data : nil) }
        }.resume()
    }

    func now(in city: City, at date: Date) -> Weather? {
        weather[city.id].flatMap { date.timeIntervalSince($0.fetched) < Self.useless ? $0 : nil }
    }

    /// Called when the calendar opens, so nothing is fetched while it's closed.
    func refresh(_ cities: [City]) {
        let now = clock()
        let due = cities.filter { $0.place != nil && now.timeIntervalSince(weather[$0.id]?.fetched ?? .distantPast) > Self.stale }
        guard !busy, !due.isEmpty, let url = Self.url(due) else { return }
        busy = true
        fetch(url) { [weak self] data in
            guard let self else { return }
            busy = false
            guard let data, let readings = Self.read(data, at: clock()), readings.count == due.count else { return }
            for (city, reading) in zip(due, readings) { weather[city.id] = reading }
        }
    }

    static func url(_ cities: [City]) -> URL? {
        // Two decimals is about a kilometer: plenty for the weather, and no more than it needs to know.
        func list(_ values: [Double]) -> String { values.map { String(format: "%.2f", $0) }.joined(separator: ",") }
        let places = cities.compactMap(\.place)
        var parts = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        parts?.queryItems = [URLQueryItem(name: "latitude", value: list(places.map(\.latitude))), URLQueryItem(name: "longitude", value: list(places.map(\.longitude))),
                             URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day")]
        return parts?.url
    }

    private struct Reply: Decodable {
        struct Current: Decodable { var temperature_2m: Double, weather_code: Int, is_day: Int }
        var current: Current
    }

    /// One city comes back by itself; several come back as a list, in the order they were asked for.
    static func read(_ data: Data, at date: Date) -> [Weather]? {
        let decoder = JSONDecoder()
        let replies = (try? decoder.decode([Reply].self, from: data)) ?? (try? decoder.decode(Reply.self, from: data)).map { [$0] }
        return replies?.map { Weather(celsius: $0.current.temperature_2m, code: $0.current.weather_code, isDay: $0.current.is_day == 1, fetched: date) }
    }
}
