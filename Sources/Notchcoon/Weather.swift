import CoreLocation
import MapKit
import Observation

/// Website with the full forecast, opened by clicking the weather.
nonisolated enum WeatherSite: String, CaseIterable {
    case yr, meteoblue, windy, ventusky, weatherChannel

    /// With the unit each one starts in, seen from Spain. Some follow the visitor's region.
    var name: String {
        switch self {
        case .yr: "Yr (°C)"
        case .meteoblue: "meteoblue (°C)"
        case .windy: "Windy (°C)"
        case .ventusky: "Ventusky (°C)"
        case .weatherChannel: "The Weather Channel (°F)"
        }
    }

    func page(latitude: Double, longitude: Double) -> URL {
        let (lat, lon) = (Forecast.rounded(latitude), Forecast.rounded(longitude))
        let address = switch self {
        case .yr: "https://www.yr.no/en/forecast/daily-table/\(lat),\(lon)"
        // Always N and E, with a minus sign for south and west: with S or W it shows another city.
        case .meteoblue: "https://www.meteoblue.com/en/weather/week/\(lat)N\(lon)E"
        case .windy: "https://www.windy.com/\(lat)/\(lon)"
        case .ventusky: "https://www.ventusky.com/?p=\(lat);\(lon);8&l=temperature-2m"
        case .weatherChannel: "https://weather.com/weather/today/l/\(lat),\(lon)"
        }
        return URL(string: address)!
    }
}

nonisolated struct Forecast: Decodable, Equatable {
    struct Current: Decodable, Equatable {
        let temperature_2m: Double
        let weather_code: Int
        let is_day: Int
    }
    struct Daily: Decodable, Equatable {
        let temperature_2m_max: [Double]
        let temperature_2m_min: [Double]
    }
    let current: Current
    let daily: Daily

    /// Two decimals is about 1 km: enough for weather without sending the exact position.
    static func rounded(_ value: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    static func url(latitude: Double, longitude: Double) -> URL {
        var parts = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        parts.queryItems = [
            .init(name: "latitude", value: rounded(latitude)),
            .init(name: "longitude", value: rounded(longitude)),
            .init(name: "current", value: "temperature_2m,weather_code,is_day"),
            .init(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            .init(name: "timezone", value: "auto"),
            .init(name: "forecast_days", value: "1"),
        ]
        return parts.url!
    }

    /// WMO weather codes.
    var summary: (text: String, symbol: String) {
        let day = current.is_day == 1
        return switch current.weather_code {
        case 0: ("Clear", day ? "sun.max.fill" : "moon.stars.fill")
        case 1, 2: ("Partly cloudy", day ? "cloud.sun.fill" : "cloud.moon.fill")
        case 3: ("Cloudy", "cloud.fill")
        case 45, 48: ("Fog", "cloud.fog.fill")
        case 51...57: ("Drizzle", "cloud.drizzle.fill")
        case 61...67, 80...82: ("Rain", "cloud.rain.fill")
        case 71...77, 85, 86: ("Snow", "cloud.snow.fill")
        case 95...99: ("Storm", "cloud.bolt.rain.fill")
        default: ("—", "cloud.fill")
        }
    }
}

@Observable
final class Weather: NSObject, CLLocationManagerDelegate {
    enum State { case loading, denied, failed, loaded(Forecast, city: String?, CLLocationCoordinate2D) }

    private(set) var state = State.loading
    private let manager = CLLocationManager()
    /// Older forecasts are not shown.
    private static let maxAge: TimeInterval = 3 * 60 * 60
    var lastUpdate = Date.distantPast
    private var isBusy = false

    func start() {
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.delegate = self  // triggers the first authorization callback
        Preferences.shared.onPlaceChange = { [weak self] in self?.reload() }
    }

    private func reload() {
        lastUpdate = .distantPast
        isBusy = false
        state = .loading
        refreshIfStale()
    }

    func refreshIfStale() {
        let age = Date.now.timeIntervalSince(lastUpdate)
        guard Preferences.shared.showsWeather, !isBusy, age > 30 * 60 else { return }
        switch state {
        case .failed: state = .loading
        case .loaded where age >= Self.maxAge: state = .loading
        default: break
        }
        if let place = Preferences.shared.weatherPlace {
            isBusy = true
            Task { await load(CLLocation(latitude: place.latitude, longitude: place.longitude), for: place) }
            return
        }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: state = .denied
        default:
            isBusy = true
            manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { refreshIfStale() }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) { fail(for: nil) }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        // A city may have been chosen in the meantime: then this position must not be sent anywhere.
        guard Preferences.shared.weatherPlace == nil else { return }
        guard let location = locations.last else { return fail(for: nil) }
        Task { await load(location, for: nil) }
    }

    /// `place` is nil for the current location.
    private func load(_ location: CLLocation, for place: Place?) async {
        do {
            let url = Forecast.url(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return fail(for: place) }
            let forecast = try JSONDecoder().decode(Forecast.self, from: data)
            // Another place may have been chosen in the meantime: then the old position must not be looked up.
            guard place == Preferences.shared.weatherPlace else { return }
            var city = place?.name
            if city == nil {
                let request = MKReverseGeocodingRequest(location: location)
                request?.preferredLocale = Locale(identifier: "en")
                city = try? await request?.mapItems.first?.addressRepresentations?.cityName
            }
            // Or during the lookup.
            guard place == Preferences.shared.weatherPlace else { return }
            state = .loaded(forecast, city: city, location.coordinate)
            lastUpdate = .now
            isBusy = false
        } catch {
            fail(for: place)
        }
    }

    private func fail(for place: Place?) {
        guard place == Preferences.shared.weatherPlace else { return }
        isBusy = false
        // Keep showing the previous forecast while it is recent.
        if case .loaded = state, Date.now.timeIntervalSince(lastUpdate) < Self.maxAge { return }
        state = .failed
    }
}
