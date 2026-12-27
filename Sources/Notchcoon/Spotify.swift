import AppKit
import Observation

/// What is playing on Spotify or Apple's Music.
@Observable
final class Spotify {
    struct Track: Equatable {
        var isPlaying: Bool
        var isShuffling: Bool
        var title: String
        var artist: String
        var album: String
        /// Only from Spotify. Music hands over the image itself.
        var artwork: URL?
    }
    enum State: Equatable { case closed, denied, stopped, failed, track(Track) }
    /// What macOS says about controlling a player.
    enum Connection {
        case notInstalled, notRunning, notAsked, denied, connected

        /// Nil when macOS could not tell.
        init?(permission: OSStatus) {
            switch permission {
            case noErr: self = .connected
            case OSStatus(errAEEventNotPermitted): self = .denied
            case OSStatus(errAEEventWouldRequireUserConsent): self = .notAsked
            case OSStatus(procNotFound): self = .notRunning
            default: return nil
            }
        }
    }
    enum Command: String { case playpause, next = "next track", previous = "previous track" }

    private(set) var state = State.closed
    /// The one `state` is about, or the one to offer when both are closed.
    private(set) var player = Player.spotify
    /// Apart from `state`, which would otherwise change on every refresh and redraw the closed notch.
    /// Nil when the track has no known duration.
    private(set) var playback: Playback?
    /// Kept here, so opening and closing the panel never loads it again.
    private(set) var cover: NSImage?
    /// Average color of the cover.
    private(set) var coverColor: RGB?
    private var coverKey: [String] = []
    private var coverTries = 0

    var playingTrack: Track? {
        if case .track(let track) = state, track.isPlaying { track } else { nil }
    }
    /// No player answers: every question blocks the main thread until it times out, so ask less often.
    private(set) var hasTimedOut = false
    private var isRefreshing = false
    private var lastUsed: Player?
    /// Players that hang are left alone until then, so they do not slow down the other one.
    private var retryDates: [Player: ContinuousClock.Instant] = [:]
    /// Players whose prompt is waiting for an answer.
    private(set) var askingPermission: Set<Player> = []
    /// Only as fresh as the last `checkConnection`.
    private(set) var connections: [Player: Connection] = [:]

    private let queries: [Player: NSAppleScript?] = [
        .spotify: query(.spotify, artwork: "artwork url of current track"),
        .music: query(.music, artwork: "\"\""),
    ]

    private static func query(_ player: Player, artwork: String) -> NSAppleScript? {
        player.script("""
            if player state is stopped then return {}
            return {player state is playing, \(player.shuffleProperty), player position, duration of current track, name of current track, artist of current track, album of current track, \(artwork)}
            """)
    }

    func refresh() async {
        guard !isRefreshing, Preferences.shared.showsMusic else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        var states: [Player: State] = [:]
        var playbacks: [Player: Playback] = [:]
        var ignored: Set<Player>
        // Again if the choice changed meanwhile: the refresh for that change found this one still running.
        repeat {
            ignored = Preferences.shared.ignoredPlayers
            for player in Player.allCases {
                (states[player], playbacks[player]) = await read(player)
            }
        } while ignored != Preferences.shared.ignoredPlayers
        hasTimedOut = !states.isEmpty && states.keys.allSatisfy(isHanging)
        guard let chosen = Player.choose(from: states, lastUsed: lastUsed), let new = states[chosen] else {
            return show(.closed, of: Player.toOffer(ignoring: ignored) { $0.url != nil })
        }
        show(new, of: chosen, playback: playbacks[chosen])
        if playingTrack != nil { lastUsed = chosen }
        updateCover()
    }

    private func isIgnored(_ player: Player) -> Bool { Preferences.shared.ignoredPlayers.contains(player) }

    /// No state when the player is closed or ignored.
    private func read(_ player: Player) async -> (State?, Playback?) {
        if isIgnored(player) { return (nil, nil) }
        // Asked first because sending the script would launch the player.
        guard player.isRunning else {
            retryDates[player] = nil
            return (nil, nil)
        }
        if isHanging(player) { return (.failed, nil) }
        // Checking again could wait for the open prompt too.
        if askingPermission.contains(player) { return (.denied, nil) }
        let permission = await Self.permission(for: player.rawValue, prompting: false)
        guard player.isRunning, !isIgnored(player) else { return (nil, nil) }
        switch Connection(permission: permission) {
        case .connected: break
        case .denied: return (.denied, nil)
        case .notAsked:
            askPermission(for: player)
            return (.denied, nil)
        default: return (.failed, nil)
        }
        switch run(queries[player] ?? nil, on: player) {
        case .success(let result):
            guard let (track, playback) = Self.parse(result, from: player, at: .now) else { return (.stopped, nil) }
            return (.track(track), playback)
        // Playing, but without a current track.
        case .failure(let error) where error.number == errAENoSuchObject: return (.stopped, nil)
        case .failure: return (.failed, nil)
        }
    }

    static func parse(_ result: NSAppleEventDescriptor, from player: Player, at date: Date) -> (Track, Playback?)? {
        guard result.numberOfItems == 8 else { return nil }
        // A missing value is a type name, which would read as the text "msng".
        func item(_ index: Int) -> NSAppleEventDescriptor? {
            result.atIndex(index).flatMap { $0.descriptorType == typeType ? nil : $0 }
        }
        let isPlaying = item(1)?.booleanValue ?? false
        let track = Track(
            isPlaying: isPlaying,
            isShuffling: item(2)?.booleanValue ?? false,
            title: item(5)?.stringValue ?? "",
            artist: item(6)?.stringValue ?? "",
            album: item(7)?.stringValue ?? "",
            artwork: item(8)?.stringValue.flatMap(URL.init(string:))
        )
        let playback = player.seconds(duration: item(4)?.doubleValue ?? 0).map {
            Playback(position: item(3)?.doubleValue ?? 0, duration: $0, isPlaying: isPlaying, date: date)
        }
        return (track, playback)
    }

    private struct ScriptError: Error { var number: Int? }

    /// Only for players that are running: the script would launch them.
    private func run(_ script: NSAppleScript?, on player: Player) -> Result<NSAppleEventDescriptor, ScriptError> {
        var error: NSDictionary?
        if let result = script?.executeAndReturnError(&error), error == nil { return .success(result) }
        let number = error?[NSAppleScript.errorNumber] as? Int
        if number == errAETimeout { retryDates[player] = .now + .seconds(10) }
        return .failure(ScriptError(number: number))
    }

    private func isHanging(_ player: Player) -> Bool { retryDates[player].map { $0 > .now } ?? false }

    private func updateCover() {
        guard case .track(let track) = state else { return }
        let key = track.artwork.map { [$0.absoluteString] } ?? [player.rawValue, track.title, track.artist, track.album]
        // Music can take a moment to have the image of a streamed track, and some tracks never have one.
        if key != coverKey { (coverKey, coverTries) = (key, 3) }
        guard coverTries > 0 else { return }
        if player == .music {
            guard player.isRunning else { return }
            coverTries -= 1
            setCover(try? run(player.script("return raw data of artwork 1 of current track"), on: player).get().data)
            if cover != nil || isHanging(player) { coverTries = 0 }
            // Only the image was slow: the next refresh finds out if the player really hangs.
            retryDates[player] = nil
            return
        }
        // None while it loads, so the next refresh does not ask again.
        let triesLeft = coverTries - 1
        coverTries = 0
        guard let url = track.artwork else { return setCover(nil) }
        Task {
            // The previous cover stays meanwhile, so not for long.
            let data = try? await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 5)).0
            guard coverKey == key else { return }
            setCover(data)
            // Tried again on the next refresh.
            if cover == nil { coverTries = triesLeft }
        }
    }

    private func setCover(_ data: Data?) {
        cover = data.flatMap(NSImage.init(data:))
        coverColor = data.flatMap(RGB.init(averageOf:))
    }

    func send(_ command: Command) { perform(command.rawValue) }

    func setShuffle(_ isOn: Bool) { perform("set \(player.shuffleProperty) to \(isOn)") }

    func seek(to seconds: Double) {
        guard var new = playback else { return }
        (new.position, new.date) = (new.clamped(seconds), .now)
        // Shown at once, or the bar would jump back until the next refresh.
        playback = new
        perform("set player position to \(Playback.scriptNumber(new.position))")
    }

    private func perform(_ action: String) {
        if player.isRunning, !isIgnored(player) {
            lastUsed = player
            // The refresh shows what went wrong, if it still does.
            _ = run(player.script(action), on: player)
        }
        Task {
            // The player takes a moment to report the change.
            try? await Task.sleep(for: .milliseconds(200))
            await refresh()
        }
    }

    func launch() {
        if let url = player.url { NSWorkspace.shared.open(url) }
    }

    /// Never prompts, and never opens the player.
    func checkConnection(of player: Player) async {
        // Checking could wait for the open prompt.
        guard !askingPermission.contains(player) else { return }
        let new = player.url == nil ? .notInstalled
            : Connection(permission: await Self.permission(for: player.rawValue, prompting: false))
        if new != connections[player] { connections[player] = new }
    }

    /// Opens the player if needed, because macOS only asks about apps that are running.
    func connect(_ player: Player) {
        guard let url = player.url else { return }
        if !player.isRunning {
            let configuration = NSWorkspace.OpenConfiguration()
            // The settings window closes when another app takes the keyboard.
            configuration.activates = false
            NSWorkspace.shared.openApplication(at: url, configuration: configuration, completionHandler: nil)
        }
        Task {
            // Up to 10 s. A player that just opened takes a moment to be known to macOS.
            for _ in 0..<20 {
                await checkConnection(of: player)
                guard connections[player] == .notRunning, !askingPermission.contains(player) else { break }
                try? await Task.sleep(for: .milliseconds(500))
            }
            if connections[player] == .notAsked, !isIgnored(player) { askPermission(for: player) } else { await refresh() }
        }
    }

    private func show(_ new: State, of newPlayer: Player, playback newPlayback: Playback? = nil) {
        if newPlayer != player { player = newPlayer }
        if new != state { state = new }
        if newPlayback != playback { playback = newPlayback }
    }

    /// Apart from the refresh, so an unanswered prompt does not stop the other player.
    private func askPermission(for player: Player) {
        guard askingPermission.insert(player).inserted else { return }
        Task {
            let connection = Connection(permission: await Self.permission(for: player.rawValue, prompting: true))
            askingPermission.remove(player)
            if connection != connections[player] { connections[player] = connection }
            // Only when allowed: without an answer, a refresh would ask again at once.
            if connection == .connected { await refresh() }
        }
    }

    /// Off the main thread: prompting blocks until the user answers.
    @concurrent
    private nonisolated static func permission(for bundleID: String, prompting: Bool) async -> OSStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        guard let address = target.aeDesc else { return OSStatus(paramErr) }
        return withExtendedLifetime(target) {
            AEDeterminePermissionToAutomateTarget(address, typeWildCard, typeWildCard, prompting)
        }
    }
}
