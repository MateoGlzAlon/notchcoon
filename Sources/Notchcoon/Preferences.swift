import Foundation
import Observation

/// Changes are only a preview until they are saved.
@Observable
@dynamicMemberLookup
final class Preferences {
    enum Size: String, CaseIterable {
        case small, medium, large

        var scale: CGFloat {
            switch self {
            case .small: 0.85
            case .medium: 1
            case .large: 1.25
            }
        }
    }

    struct Values: Equatable {
        var size = Size.medium
        var style = Style()
        var showsMusic = true
        var showsNowPlaying = true
        var showsWeather = true
        var weatherSite = WeatherSite.yr
        /// Nil for the current location.
        var weatherPlace: Place?
        var showsClock = true
        var savesClipboard = true
        var historyLimit = 20
        var showsTimer = true
        var showsKeepAwake = true
        var showsShelf = true
        var showsMetrics = true
        var showsTodos = true
        var showsCoonie = true
        var showsMeetings = true
        /// By identifier. The hidden ones and not the shown ones, so a new calendar appears by itself.
        var hiddenCalendars: Set<String> = []
        /// Never asked what they play.
        var ignoredPlayers: Set<Player> = []
        var shortcut = Shortcut.controlOptionN

        /// All three columns need a wider panel.
        var isWide: Bool { showsMusic && showsWeather && showsClock }
    }

    static let shared = Preferences()

    /// What was last saved. Anything that deletes data must follow this, never the preview.
    private(set) var saved: Values
    /// What the panel shows, and what the settings window edits.
    private var preview: Values {
        didSet {
            if preview.size != oldValue.size || preview.isWide != oldValue.isWide { onSizeChange() }
            if preview.weatherPlace != oldValue.weatherPlace { onPlaceChange() }
            if preview.hiddenCalendars != oldValue.hiddenCalendars { onCalendarsChange() }
            if preview.ignoredPlayers != oldValue.ignoredPlayers { onPlayersChange() }
            if preview.shortcut != oldValue.shortcut { onShortcutChange() }
        }
    }

    @ObservationIgnored var onSizeChange: () -> Void = {}
    @ObservationIgnored var onPlaceChange: () -> Void = {}
    @ObservationIgnored var onShortcutChange: () -> Void = {}
    @ObservationIgnored var onCalendarsChange: () -> Void = {}
    @ObservationIgnored var onPlayersChange: () -> Void = {}
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        var values = Values()
        func read(_ key: String, _ path: WritableKeyPath<Values, Bool>) {
            if let value = defaults.object(forKey: key) as? Bool { values[keyPath: path] = value }
        }
        if let size = defaults.string(forKey: "size").flatMap(Size.init) { values.size = size }
        if let site = defaults.string(forKey: "weatherSite").flatMap(WeatherSite.init) { values.weatherSite = site }
        values.weatherPlace = defaults.data(forKey: "weatherPlace").flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
        if let style = defaults.data(forKey: "style").flatMap(Style.init(saved:)) { values.style = style }
        read("showsMusic", \.showsMusic)
        read("showsNowPlaying", \.showsNowPlaying)
        read("showsWeather", \.showsWeather)
        read("showsClock", \.showsClock)
        read("savesClipboard", \.savesClipboard)
        read("showsTimer", \.showsTimer)
        read("showsKeepAwake", \.showsKeepAwake)
        read("showsShelf", \.showsShelf)
        read("showsMetrics", \.showsMetrics)
        read("showsTodos", \.showsTodos)
        read("showsCoonie", \.showsCoonie)
        read("showsMeetings", \.showsMeetings)
        values.hiddenCalendars = Set(defaults.stringArray(forKey: "hiddenCalendars") ?? [])
        values.ignoredPlayers = Set((defaults.stringArray(forKey: "ignoredPlayers") ?? []).compactMap(Player.init))
        if let shortcut = defaults.string(forKey: "shortcut").flatMap(Shortcut.init) { values.shortcut = shortcut }
        if let limit = defaults.object(forKey: "historyLimit") as? Int { values.historyLimit = max(1, limit) }
        saved = values
        preview = values
    }

    var isWide: Bool { preview.isWide }

    subscript<Value>(dynamicMember path: WritableKeyPath<Values, Value>) -> Value {
        get { preview[keyPath: path] }
        set { preview[keyPath: path] = newValue }
    }

    var hasChanges: Bool { preview != saved }

    func save() {
        defaults.set(preview.size.rawValue, forKey: "size")
        defaults.set(try? JSONEncoder().encode(preview.style), forKey: "style")
        defaults.set(preview.showsMusic, forKey: "showsMusic")
        defaults.set(preview.showsNowPlaying, forKey: "showsNowPlaying")
        defaults.set(preview.showsWeather, forKey: "showsWeather")
        defaults.set(preview.showsClock, forKey: "showsClock")
        defaults.set(preview.weatherSite.rawValue, forKey: "weatherSite")
        defaults.set(preview.weatherPlace.flatMap { try? JSONEncoder().encode($0) }, forKey: "weatherPlace")
        defaults.set(preview.savesClipboard, forKey: "savesClipboard")
        defaults.set(preview.historyLimit, forKey: "historyLimit")
        defaults.set(preview.showsTimer, forKey: "showsTimer")
        defaults.set(preview.showsKeepAwake, forKey: "showsKeepAwake")
        defaults.set(preview.showsShelf, forKey: "showsShelf")
        defaults.set(preview.showsMetrics, forKey: "showsMetrics")
        defaults.set(preview.showsTodos, forKey: "showsTodos")
        defaults.set(preview.showsCoonie, forKey: "showsCoonie")
        defaults.set(preview.showsMeetings, forKey: "showsMeetings")
        defaults.set(preview.hiddenCalendars.sorted(), forKey: "hiddenCalendars")
        defaults.set(preview.ignoredPlayers.map(\.rawValue).sorted(), forKey: "ignoredPlayers")
        defaults.set(preview.shortcut.rawValue, forKey: "shortcut")
        saved = preview
    }

    func discard() { if hasChanges { preview = saved } }
}
