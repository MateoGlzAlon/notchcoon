import AppKit
import Observation

@Observable
final class Spotify {
    struct Track: Equatable {
        var isPlaying: Bool
        var title: String
        var artist: String
        var album: String
        var artwork: URL?
    }
    enum State: Equatable { case closed, denied, stopped, failed, track(Track) }
    enum Command: String { case playpause, next = "next track", previous = "previous track" }

    private(set) var state = State.closed
    /// Kept here, so opening and closing the panel never loads it again.
    private(set) var cover: NSImage?
    /// Average color of the cover.
    private(set) var coverColor: RGB?
    private var coverURL: URL?

    var playingTrack: Track? {
        if case .track(let track) = state, track.isPlaying { track } else { nil }
    }
    /// Spotify hangs: every question blocks the main thread until it times out, so ask less often.
    private(set) var hasTimedOut = false
    private var isRefreshing = false
    private nonisolated static let bundleID = "com.spotify.client"

    private let query = NSAppleScript(source: """
        with timeout of 2 seconds
            tell application id "\(bundleID)"
                if player state is stopped then return {}
                return {player state is playing, name of current track, artist of current track, album of current track, artwork url of current track}
            end tell
        end timeout
        """)

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        await readTrack()
        updateCover()
    }

    private func updateCover() {
        guard case .track(let track) = state, track.artwork != coverURL else { return }
        coverURL = track.artwork
        Task {
            var data: Data?
            if let url = track.artwork { data = try? await URLSession.shared.data(from: url).0 }
            guard coverURL == track.artwork else { return }
            cover = data.flatMap(NSImage.init(data:))
            coverColor = data.flatMap(RGB.init(averageOf:))
            // Tried again on the next refresh.
            if cover == nil { coverURL = nil }
        }
    }

    private func readTrack() async {
        hasTimedOut = false
        // Asked first because sending the script would launch Spotify.
        guard isRunning else { return update(.closed) }
        let permission = await Self.requestPermission()
        guard isRunning else { return update(.closed) }
        guard permission == noErr else {
            return update(permission == OSStatus(errAEEventNotPermitted) ? .denied : .failed)
        }
        var error: NSDictionary?
        guard let result = query?.executeAndReturnError(&error), error == nil else {
            hasTimedOut = error?[NSAppleScript.errorNumber] as? Int == errAETimeout
            return update(.failed)
        }
        guard result.numberOfItems == 5 else { return update(.stopped) }
        update(.track(Track(
            isPlaying: result.atIndex(1)?.booleanValue ?? false,
            title: result.atIndex(2)?.stringValue ?? "",
            artist: result.atIndex(3)?.stringValue ?? "",
            album: result.atIndex(4)?.stringValue ?? "",
            artwork: result.atIndex(5)?.stringValue.flatMap(URL.init(string:))
        )))
    }

    func send(_ command: Command) {
        guard isRunning else { return update(.closed) }
        var error: NSDictionary?
        NSAppleScript(source: """
            with timeout of 2 seconds
                tell application id "\(Self.bundleID)" to \(command.rawValue)
            end timeout
            """)?.executeAndReturnError(&error)
        if error != nil { return update(.failed) }
        Task {
            // Spotify takes a moment to report the new track.
            try? await Task.sleep(for: .milliseconds(200))
            await refresh()
        }
    }

    func launch() {
        NSWorkspace.shared.open(NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleID)
            ?? URL(string: "https://www.spotify.com/download")!)
    }

    private var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).isEmpty
    }

    private func update(_ new: State) {
        if new != state { state = new }
    }

    /// Off the main thread: it blocks until the user answers the system prompt.
    @concurrent
    private nonisolated static func requestPermission() async -> OSStatus {
        let target = NSAppleEventDescriptor(bundleIdentifier: bundleID)
        guard let address = target.aeDesc else { return OSStatus(paramErr) }
        return withExtendedLifetime(target) {
            AEDeterminePermissionToAutomateTarget(address, typeWildCard, typeWildCard, true)
        }
    }
}
