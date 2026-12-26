import AppKit
import SwiftUI

struct MusicView: View {
    let spotify: Spotify

    var body: some View {
        switch spotify.state {
        case .closed: Notice(text: "Spotify is closed", action: ("Open Spotify", spotify.launch))
        case .stopped: Notice(text: "Nothing is playing on Spotify")
        case .failed: Notice(text: "Spotify is not responding")
        case .denied:
            Notice(text: "Notchcoon is not allowed to control Spotify",
                   action: ("Open Settings", { openPrivacySettings("Privacy_Automation") }))
        case .track(let track):
            HStack(spacing: 14) {
                Button(action: spotify.launch) {
                    Artwork(image: spotify.cover, side: sized(92), radius: 16)
                        .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Open Spotify")
                .help("Open Spotify")

                // Centered, so a short title leaves the same space on both sides.
                VStack(spacing: 3) {
                    Text(track.title).font(.ui(13, .semibold)).lineLimit(2)
                    Text(track.artist).font(.ui(11)).lineLimit(1)
                    if !track.album.isEmpty {
                        Text(track.album).font(.ui(11)).dimmed().lineLimit(1)
                    }
                    HStack(spacing: 4) {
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
