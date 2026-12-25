import Foundation

/// The weather outside, shown by the pet. Data comes from open-meteo.com.
public enum Weather: String, CaseIterable {
    case sunny, cloudy, fog, rain, snow, storm, hot, cold

    public var title: String { rawValue.capitalized }

    /// Whether anything on the card moves.
    public var isMoving: Bool { self != .sunny && self != .cloudy }

    /// The card keeps its own time, so it runs at one speed whatever the pet is doing.
    public static func phase(at time: Double) -> Int {
        Int(time * 6) % 12           // a multiple of every cycle below: 4, 6, 3 and 2
    }

    public var remark: String {
        switch self {
        case .sunny: return "Sunny day!"
        case .cloudy: return "Cloudy..."
        case .fog: return "So foggy..."
        case .rain: return "It's raining!"
        case .snow: return "Snow!"
        case .storm: return "Thunder! Eek!"
        case .hot: return "So hot..."
        case .cold: return "Brr, cold!"
        }
    }

    /// From a WMO weather code and degrees Celsius. Rain, snow and storms beat temperature.
    public init(code: Int, celsius: Double) {
        switch code {
        case 95...99: self = .storm
        case 71...77, 85, 86: self = .snow
        case 51...67, 80...82: self = .rain
        default:
            if celsius >= 30 { self = .hot }
            else if celsius <= 0 { self = .cold }
            else if code == 45 || code == 48 { self = .fog }
            else { self = code <= 1 ? .sunny : .cloudy }
        }
    }

    public struct Place: Equatable {
        public let name: String
        public let latitude: Double
        public let longitude: Double
        public init(name: String, latitude: Double, longitude: Double) {
            (self.name, self.latitude, self.longitude) = (name, latitude, longitude)
        }
    }

    private static func url(_ host: String, _ path: String, _ query: [String: String]) -> URL {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = host
        parts.path = path
        parts.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        return parts.url!
    }

    public static func searchURL(city: String) -> URL {
        url("geocoding-api.open-meteo.com", "/v1/search", ["name": city, "count": "1", "format": "json"])
    }

    /// Coordinates are rounded to about a kilometre.
    public static func forecastURL(_ place: Place) -> URL {
        url("api.open-meteo.com", "/v1/forecast", [
            "latitude": String(format: "%.2f", place.latitude),
            "longitude": String(format: "%.2f", place.longitude),
            "current": "temperature_2m,weather_code",
        ])
    }

    public static func place(from data: Data) -> Place? {
        struct Reply: Decodable {
            struct Result: Decodable { let name: String; let country: String?; let latitude, longitude: Double }
            let results: [Result]?
        }
        guard let first = (try? JSONDecoder().decode(Reply.self, from: data))?.results?.first else { return nil }
        let name = [first.name, first.country].compactMap { $0 }.joined(separator: ", ")
        return Place(name: name, latitude: first.latitude, longitude: first.longitude)
    }

    public static func current(from data: Data) -> (weather: Weather, celsius: Double)? {
        struct Reply: Decodable {
            struct Current: Decodable { let temperature_2m: Double; let weather_code: Int }
            let current: Current
        }
        guard let now = (try? JSONDecoder().decode(Reply.self, from: data))?.current else { return nil }
        return (Weather(code: now.weather_code, celsius: now.temperature_2m), now.temperature_2m)
    }

    public static let badgeWidth = 13
    public static let badgeHeight = 11

    /// A framed card showing the weather. `phase` moves whatever falls.
    public func badge(phase: Int) -> PixelCanvas {
        var out = PixelCanvas(width: Self.badgeWidth, height: Self.badgeHeight)
        let colors: [Character: UInt32] = [
            "b": 0x89B4FAFF, "w": 0xFFFFFFFF, "y": 0xF9E2AFFF, "g": 0x9399B2FF, "d": 0x585B70FF,
            "r": 0xD20F39FF,
        ]
        for y in 0..<out.height {
            for x in 0..<out.width {
                let side = x == 0 || x == out.width - 1, end = y == 0 || y == out.height - 1
                if side && end { continue }                     // rounded corners
                out[x, y] = side || end ? 0xCDD6F4FF : 0x1E1E2EFF
            }
        }
        func stamp(_ rows: [String], _ x: Int, _ y: Int) {
            for (dy, row) in rows.enumerated() {
                for (dx, mark) in row.enumerated() {
                    if let ink = colors[mark] { out[x + dx, y + dy] = ink }
                }
            }
        }
        /// Drops or flakes under the cloud, looping within the card.
        func falling(_ color: UInt32) {
            for (x, start) in [(3, 0), (6, 2), (9, 1)] { out[x, 6 + (start + phase) % 4] = color }
        }
        let cloud = ["..www..", ".wwwwww.", "wwwwwwwww"]

        switch self {
        case .sunny:
            stamp(["...y...", ".y...y.", "..yyy..", "y.yyy.y", "..yyy..", ".y...y.", "...y..."], 3, 2)
        case .cloudy: stamp(cloud, 2, 3)
        case .fog:
            for (i, y) in [3, 5, 7].enumerated() { stamp(["ggggggg"], 2 + (i + phase / 2) % 3, y) }
        case .rain: stamp(cloud, 2, 2); falling(colors["b"]!)
        case .snow: stamp(cloud, 2, 2); falling(colors["w"]!)
        case .storm:
            stamp(cloud.map { $0.replacingOccurrences(of: "w", with: "g") }, 2, 1)
            if phase % 3 != 0 { stamp(["..yy", ".yy.", "yyyy", "..y.", ".y.."], 4, 4) }
        case .hot:
            stamp(["..w..", ".wrw.", ".wrw.", ".wrw.", "wrrrw", "wrrrw", ".www."], 2, 2)
            stamp(phase % 2 == 0 ? ["y.y", ".y.", "y.y"] : [".y.", "yyy", ".y."], 8, 2)
        case .cold:
            stamp(["..w..", ".w.w.", ".w.w.", ".wbw.", "wbbbw", "wbbbw", ".www."], 2, 2)
            stamp(["b.b", ".b.", "b.b"], 8, 2 + phase / 2 % 2)
        }
        return out
    }
}
