import CoreLocation
import MapKit
import Observation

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
    private static func rounded(_ value: Double) -> String {
        String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    /// Full forecast for people, opened in the browser.
    static func page(latitude: Double, longitude: Double) -> URL {
        URL(string: "https://weather.com/weather/today/l/\(rounded(latitude)),\(rounded(longitude))")!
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
    enum State { case loading, denied, failed, loaded(Forecast, city: String?, page: URL) }

    private(set) var state = State.loading
    private let manager = CLLocationManager()
    private var lastUpdate = Date.distantPast
    private var isBusy = false

    func start() {
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        manager.delegate = self  // triggers the first authorization callback
    }

    func refreshIfStale() {
        guard Preferences.shared.showsWeather, !isBusy, Date.now.timeIntervalSince(lastUpdate) > 30 * 60 else { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: state = .denied
        default:
            isBusy = true
            manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { refreshIfStale() }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: any Error) { fail() }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return fail() }
        Task { await load(location) }
    }

    private func load(_ location: CLLocation) async {
        do {
            let url = Forecast.url(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return fail() }
            let forecast = try JSONDecoder().decode(Forecast.self, from: data)
            let request = MKReverseGeocodingRequest(location: location)
            request?.preferredLocale = Locale(identifier: "en")
            let places = try? await request?.mapItems
            state = .loaded(forecast, city: places?.first?.addressRepresentations?.cityName,
                            page: Forecast.page(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude))
            lastUpdate = .now
            isBusy = false
        } catch {
            fail()
        }
    }

    private func fail() {
        isBusy = false
        // Keep showing the previous forecast if there is one.
        if case .loaded = state { return }
        state = .failed
    }
}
