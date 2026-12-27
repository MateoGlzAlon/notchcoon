import AppKit
import SwiftUI

struct MusicView: View {
    let spotify: Spotify

    var body: some View {
        let player = spotify.player.name
        switch spotify.state {
        case .closed: Notice(text: "\(player) is closed", action: ("Open \(player)", spotify.launch))
        case .stopped: Notice(text: "Nothing is playing on \(player)", action: ("Open \(player)", spotify.launch))
        case .failed: Notice(text: "\(player) is not responding")
        case .denied:
            Notice(text: "Notchcoon is not allowed to control \(player)",
                   action: ("Open Settings", { openPrivacySettings("Privacy_Automation") }))
        case .track(let track):
            HStack(spacing: 14) {
                Button(action: spotify.launch) {
                    Artwork(image: spotify.cover, side: sized(92), radius: 16)
                        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Open \(player)")
                .help("Open \(player)")

                // Centered, so a short title leaves the same space on both sides.
                VStack(spacing: 2) {
                    Text(track.title).font(.ui(13, .semibold)).lineLimit(2)
                    Text(track.artist).font(.ui(11)).lineLimit(1)
                    if !track.album.isEmpty {
                        Text(track.album).font(.ui(11)).dimmed().lineLimit(1)
                    }
                    PlaybackBar(spotify: spotify)
                        // A new song ends the drag, which was meant for the old one.
                        .id([player, track.title, track.artist, track.album])
                    HStack(spacing: 4) {
                        IconButton("Shuffle", symbol: "shuffle", size: sized(12), area: sized(28)) { spotify.setShuffle(!track.isShuffling) }
                            .foregroundStyle(track.isShuffling ? AnyShapeStyle(.tint) : AnyShapeStyle(.foreground.opacity(Style.dimmedOpacity)))
                            .accessibilityValue(track.isShuffling ? "On" : "Off")
                        IconButton("Previous", symbol: "backward.fill", size: sized(14), area: sized(28)) { spotify.send(.previous) }
                        IconButton(track.isPlaying ? "Pause" : "Play",
                                   symbol: track.isPlaying ? "pause.fill" : "play.fill", size: sized(20), area: sized(28)) { spotify.send(.playpause) }
                            .foregroundStyle(.tint)
                        IconButton("Next", symbol: "forward.fill", size: sized(14), area: sized(28)) { spotify.send(.next) }
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: .infinity)
        }
    }
}

private struct PlaybackBar: View {
    let spotify: Spotify

    var body: some View {
        if let playback = spotify.playback {
            // Moves by itself between refreshes.
            TimelineView(.animation(minimumInterval: 0.2, paused: !playback.isPlaying)) { context in
                SeekBar(position: playback.position(at: context.date), duration: playback.duration, seek: spotify.seek)
            }
        }
    }
}

struct SeekBar: View {
    let position: Double
    let duration: Double
    let seek: (Double) -> Void
    /// Gesture state, so it also ends when the system cancels the drag.
    @GestureState private var dragged: Double?

    var body: some View {
        let shown = dragged ?? position
        HStack(spacing: 5) {
            Text(Playback.time(shown))
            GeometryReader { geometry in
                let width = geometry.size.width
                Capsule().fill(.foreground.opacity(0.2))
                    .overlay(alignment: .leading) { Rectangle().fill(.tint).frame(width: width * shown / duration) }
                    .clipShape(.capsule)
                    .frame(height: sized(dragged == nil ? 4 : 6))
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
                    .gesture(DragGesture(minimumDistance: 0)
                        .updating($dragged) { value, dragged, _ in dragged = time(at: value.location.x, of: width) }
                        .onEnded { seek(time(at: $0.location.x, of: width)) })
            }
            Text(Playback.time(duration))
        }
        .font(.ui(9)).monospacedDigit().lineLimit(1)
        .frame(height: sized(14))
        .accessibilityElement()
        .accessibilityLabel("Position")
        .accessibilityValue("\(Playback.time(shown)) of \(Playback.time(duration))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: seek(position + 10)
            case .decrement: seek(position - 10)
            @unknown default: break
            }
        }
    }

    private func time(at x: CGFloat, of width: CGFloat) -> Double {
        width > 0 ? min(max(0, x / width), 1) * duration : 0
    }
}
