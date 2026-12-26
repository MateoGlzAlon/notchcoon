import Foundation
import Observation

/// A city chosen for the weather, instead of the current location.
nonisolated struct Place: Codable, Hashable {
    let name: String
    /// Region and country, to tell apart cities with the same name.
    let detail: String
    let latitude: Double
    let longitude: Double

    var fullName: String { detail.isEmpty ? name : "\(name), \(detail)" }
}

nonisolated extension Place {
    private struct Response: Decodable {
        struct Result: Decodable {
            let name: String
            let latitude: Double
            let longitude: Double
            let admin1: String?
            let country: String?
        }
        /// Missing when nothing was found.
        let results: [Result]?
    }

    static func searchURL(_ name: String) -> URL {
        var parts = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        parts.queryItems = [
            .init(name: "name", value: name), .init(name: "count", value: "5"),
            .init(name: "language", value: "en"), .init(name: "format", value: "json"),
        ]
        return parts.url!
    }

    static func decode(_ data: Data) throws -> [Place] {
        try (JSONDecoder().decode(Response.self, from: data).results ?? []).map { result in
            Place(name: result.name, detail: [result.admin1, result.country].compactMap(\.self).joined(separator: ", "),
                  latitude: result.latitude, longitude: result.longitude)
        }
    }
}

/// Looks for cities while their name is typed.
@Observable
final class PlaceSearch {
    enum State: Equatable { case idle, searching, found([Place]), failed }

    var query = "" { didSet { if query != oldValue { search() } } }
    private(set) var state = State.idle
    private var task: Task<Void, Never>?

    private func search() {
        task?.cancel()
        let name = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count >= 2 else { return state = .idle }
        state = .searching
        task = Task {
            // Waits for a pause in the typing.
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            var places: [Place]?
            if let (data, response) = try? await URLSession.shared.data(from: Place.searchURL(name)),
               (response as? HTTPURLResponse)?.statusCode == 200 { places = try? Place.decode(data) }
            guard !Task.isCancelled else { return }
            state = places.map(State.found) ?? .failed
        }
    }
}
