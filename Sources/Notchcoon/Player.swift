import AppKit

/// The music apps, by bundle identifier. The first one wins when nothing else decides.
enum Player: String, CaseIterable {
    case spotify = "com.spotify.client", music = "com.apple.Music"

    var name: String {
        switch self {
        case .spotify: "Spotify"
        case .music: "Music"
        }
    }

    var url: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: rawValue) }

    var isRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: rawValue).isEmpty }

    var shuffleProperty: String {
        switch self {
        case .spotify: "shuffling"
        case .music: "shuffle enabled"
        }
    }

    /// Spotify's dictionary says seconds, but it answers in milliseconds. Nil for streams, which have no end.
    func seconds(duration: Double) -> Double? {
        let seconds = self == .spotify ? duration / 1000 : duration
        return seconds > 0 ? seconds : nil
    }

    func script(_ body: String) -> NSAppleScript? {
        NSAppleScript(source: """
            with timeout of 2 seconds
                tell application id "\(rawValue)"
                    \(body)
                end tell
            end timeout
            """)
    }

    /// The one to open when nothing plays.
    static func toOffer(ignoring ignored: Set<Player>, isInstalled: (Player) -> Bool) -> Player {
        let used = allCases.filter { !ignored.contains($0) }
        return used.first(where: isInstalled) ?? used.first ?? .spotify
    }

    func isOnlyOne(ignoring ignored: Set<Player>) -> Bool { Set(Self.allCases).subtracting(ignored) == [self] }

    /// A denied or hanging player never hides one that answers.
    static func choose(from states: [Player: Spotify.State], lastUsed: Player?) -> Player? {
        func rank(_ player: Player) -> Int {
            switch states[player] {
            case .track(let track) where track.isPlaying: 0
            case .track, .stopped: player == lastUsed ? 1 : states[player] == .stopped ? 3 : 2
            default: 4
            }
        }
        let candidates = allCases.filter { states[$0] != nil }
        return (candidates.filter { $0 == lastUsed } + candidates).min { rank($0) < rank($1) }
    }
}

/// Where the track was when the player was last asked.
struct Playback: Equatable {
    var position: Double
    var duration: Double
    var isPlaying: Bool
    var date: Date

    func position(at now: Date) -> Double {
        clamped(position + (isPlaying ? max(0, now.timeIntervalSince(date)) : 0))
    }

    func clamped(_ seconds: Double) -> Double { min(max(0, seconds), duration) }

    /// 0:05, 1:02:03
    static func time(_ seconds: Double) -> String {
        let total = Int(seconds)
        let (hours, minutes, rest) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }

    /// Without a locale, so AppleScript always gets a decimal point.
    static func scriptNumber(_ seconds: Double) -> String { String(format: "%.2f", seconds) }
}
