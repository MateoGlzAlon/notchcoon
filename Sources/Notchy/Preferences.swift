import Foundation
import Observation

@Observable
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

    enum Glass: String, CaseIterable {
        case clear, medium, dark

        var tint: Double {
            switch self {
            case .clear: 0.15
            case .medium: 0.35
            case .dark: 0.65
            }
        }
    }

    static let shared = Preferences()

    var size: Size {
        didSet {
            defaults.set(size.rawValue, forKey: "size")
            onSizeChange()
        }
    }
    var glass: Glass { didSet { defaults.set(glass.rawValue, forKey: "glass") } }
    var showsMusic: Bool { didSet { defaults.set(showsMusic, forKey: "showsMusic") } }
    var showsNowPlaying: Bool { didSet { defaults.set(showsNowPlaying, forKey: "showsNowPlaying") } }
    var showsWeather: Bool { didSet { defaults.set(showsWeather, forKey: "showsWeather") } }
    var savesClipboard: Bool { didSet { defaults.set(savesClipboard, forKey: "savesClipboard") } }
    var historyLimit: Int { didSet { defaults.set(historyLimit, forKey: "historyLimit") } }

    @ObservationIgnored var onSizeChange: () -> Void = {}
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            "showsMusic": true, "showsNowPlaying": true, "showsWeather": true, "savesClipboard": true, "historyLimit": 20,
        ])
        size = defaults.string(forKey: "size").flatMap(Size.init) ?? .medium
        glass = defaults.string(forKey: "glass").flatMap(Glass.init) ?? .medium
        showsMusic = defaults.bool(forKey: "showsMusic")
        showsNowPlaying = defaults.bool(forKey: "showsNowPlaying")
        showsWeather = defaults.bool(forKey: "showsWeather")
        savesClipboard = defaults.bool(forKey: "savesClipboard")
        historyLimit = max(1, defaults.integer(forKey: "historyLimit"))
    }
}
