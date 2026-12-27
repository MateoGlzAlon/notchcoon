import AppKit
import Testing
@testable import Notchcoon

struct MusicTests {
    func track(playing: Bool) -> Spotify.State {
        .track(Spotify.Track(isPlaying: playing, isShuffling: false, title: "", artist: "", album: ""))
    }

    @Test func choosesThePlayer() {
        let (playing, paused) = (track(playing: true), track(playing: false))
        #expect(Player.choose(from: [:], lastUsed: .music) == nil)
        #expect(Player.choose(from: [.spotify: paused, .music: playing], lastUsed: .spotify) == .music)
        #expect(Player.choose(from: [.spotify: playing, .music: playing], lastUsed: .music) == .music)
        #expect(Player.choose(from: [.spotify: paused, .music: paused], lastUsed: .music) == .music)
        #expect(Player.choose(from: [.spotify: paused, .music: .stopped], lastUsed: .music) == .music)
        #expect(Player.choose(from: [.spotify: paused], lastUsed: .music) == .spotify)
        #expect(Player.choose(from: [.spotify: .stopped, .music: paused], lastUsed: nil) == .music)
        // One that does not answer never hides the other.
        #expect(Player.choose(from: [.spotify: .denied, .music: paused], lastUsed: .spotify) == .music)
        #expect(Player.choose(from: [.spotify: .failed, .music: .stopped], lastUsed: .spotify) == .music)
        #expect(Player.choose(from: [.spotify: .denied, .music: .failed], lastUsed: .music) == .music)
    }

    func answer(duration: NSAppleEventDescriptor, artist: NSAppleEventDescriptor = .init(string: "Artist")) -> NSAppleEventDescriptor {
        let list = NSAppleEventDescriptor.list()
        for item in [.init(boolean: true), .init(boolean: true), .init(double: 12.5), duration, .init(string: "Title"),
                     artist, .init(string: "Album"), .init(string: "")] as [NSAppleEventDescriptor] {
            list.insert(item, at: 0)
        }
        return list
    }

    @Test func readsTheAnswer() throws {
        let now = Date.now
        let (track, playback) = try #require(Spotify.parse(answer(duration: .init(int32: 200_000)), from: .spotify, at: now))
        #expect(track == Spotify.Track(isPlaying: true, isShuffling: true, title: "Title", artist: "Artist", album: "Album"))
        #expect(playback == Playback(position: 12.5, duration: 200, isPlaying: true, date: now))
        #expect(Spotify.parse(answer(duration: .init(double: 200.5)), from: .music, at: now)?.1?.duration == 200.5)
        #expect(Spotify.parse(.list(), from: .music, at: now) == nil)
    }

    @Test func survivesMissingValues() throws {
        let missing = NSAppleEventDescriptor(typeCode: 0x6D73_6E67) // msng
        let (track, playback) = try #require(Spotify.parse(answer(duration: missing, artist: missing), from: .music, at: .now))
        #expect(track.artist == "")
        #expect(playback == nil)
    }

    @Test func positionBetweenRefreshes() {
        let date = Date.now
        var playback = Playback(position: 10, duration: 20, isPlaying: true, date: date)
        #expect(abs(playback.position(at: date + 3) - 13) < 0.001)
        #expect(playback.position(at: date + 60) == 20)
        // The view can draw with a time from just before the refresh.
        #expect(playback.position(at: date - 1) == 10)
        playback.isPlaying = false
        #expect(playback.position(at: date + 3) == 10)
        #expect(playback.clamped(-5) == 0)
    }

    @Test func formatsTimesAndNumbers() {
        #expect(Playback.time(0) == "0:00")
        #expect(Playback.time(5.9) == "0:05")
        #expect(Playback.time(600) == "10:00")
        #expect(Playback.time(3723) == "1:02:03")
        #expect(Playback.scriptNumber(1234.5) == "1234.50")
        #expect(Playback.scriptNumber(0.00001) == "0.00")
    }
}
