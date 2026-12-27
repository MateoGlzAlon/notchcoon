import SwiftUI

/// A section of the settings.
struct MusicSettings: View {
    @Bindable var preferences: Preferences
    let spotify: Spotify

    var body: some View {
        Section("Music") {
            if !preferences.showsMusic {
                Text("Music is turned off in General.").foregroundStyle(.secondary)
            }
            ForEach(Player.allCases, id: \.self) { player in
                PlayerRow(preferences: preferences, spotify: spotify, player: player)
                    .disabled(!preferences.showsMusic)
            }
        }
    }
}

private struct PlayerRow: View {
    @Bindable var preferences: Preferences
    let spotify: Spotify
    let player: Player

    private var name: String { player == .music ? "Apple Music" : player.name }
    private var isUsed: Bool { !preferences.ignoredPlayers.contains(player) }
    private var isAsking: Bool { spotify.askingPermission.contains(player) }

    var body: some View {
        LabeledContent {
            HStack {
                if isUsed, !isAsking { button }
                Toggle("Use \(name)", isOn: Binding(
                    get: { isUsed },
                    set: { if $0 { preferences.ignoredPlayers.remove(player) } else { preferences.ignoredPlayers.insert(player) } }))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .disabled(player.isOnlyOne(ignoring: preferences.ignoredPlayers))
                    .help("Use \(name)")
            }
        } label: {
            Text(name)
            Text(status)
        }
        // The answer to the prompt, or a change in System Settings, shows up by itself.
        .task {
            while !Task.isCancelled {
                await spotify.checkConnection(of: player)
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    @ViewBuilder private var button: some View {
        switch spotify.connections[player] {
        case .notRunning, .notAsked: Button("Connect") { spotify.connect(player) }
        case .denied: Button("Open Settings") { openPrivacySettings("Privacy_Automation") }
        case .notInstalled, .connected, nil: EmptyView()
        }
    }

    private var status: String {
        if spotify.connections[player] == .notInstalled { return "Not installed" }
        if !isUsed { return "Not used" }
        if isAsking { return "Waiting for your answer to macOS" }
        return switch spotify.connections[player] {
        case .notInstalled: "Not installed"
        case .notRunning: "Not open. Connect opens it to check."
        case .notAsked: "Not connected yet"
        case .denied: "Not allowed. Turn it on in System Settings."
        case .connected: "Connected"
        case nil: "Checking…"
        }
    }
}
