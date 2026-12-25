import AppKit
import PetCore

/// Fetches the weather for one city every half hour. Does nothing, and sends
/// nothing, until a city has been typed in.
final class WeatherService {
    static let shared = WeatherService()

    private(set) var latest: (weather: Weather, celsius: Double)?
    var onChange: (Weather) -> Void = { _ in }
    private var timer: Timer?
    private let session = URLSession(configuration: .ephemeral)
    private let defaults = UserDefaults.standard

    var place: Weather.Place? {
        guard let name = defaults.string(forKey: "weather.city") else { return nil }
        return Weather.Place(name: name, latitude: defaults.double(forKey: "weather.latitude"),
                             longitude: defaults.double(forKey: "weather.longitude"))
    }

    func start() {
        timer?.invalidate()
        timer = nil
        guard place != nil else { return }
        let next = Timer(timeInterval: 30 * 60, repeats: true) { [unowned self] _ in fetch() }
        next.tolerance = 60
        RunLoop.main.add(next, forMode: .common)
        timer = next
        fetch()
    }

    /// Looks the city up and switches to it. `done` gets false if it was not found.
    func setCity(_ city: String, done: @escaping (Bool) -> Void) {
        get(Weather.searchURL(city: city)) { [unowned self] data in
            guard let found = data.flatMap(Weather.place(from:)) else { return done(false) }
            defaults.set(found.name, forKey: "weather.city")
            defaults.set(found.latitude, forKey: "weather.latitude")
            defaults.set(found.longitude, forKey: "weather.longitude")
            latest = nil
            start()
            done(true)
        }
    }

    func turnOff() {
        ["weather.city", "weather.latitude", "weather.longitude"].forEach(defaults.removeObject)
        latest = nil
        start()
    }

    private func fetch() {
        guard let place else { return }
        get(Weather.forecastURL(place)) { [unowned self] data in
            // Ignore a late answer for a city that has since changed or been turned off.
            guard place == self.place, let now = data.flatMap(Weather.current(from:)) else { return }
            let changed = latest?.weather != now.weather
            latest = now
            if changed { onChange(now.weather) }
        }
    }

    /// Calls back on the main thread, with nil on any failure.
    private func get(_ url: URL, _ done: @escaping (Data?) -> Void) {
        session.dataTask(with: URLRequest(url: url, timeoutInterval: 15)) { data, response, _ in
            let ok = (response as? HTTPURLResponse)?.statusCode == 200
            DispatchQueue.main.async { done(ok ? data : nil) }
        }.resume()
    }
}
