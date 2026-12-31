import AppKit
import Observation
import ServiceManagement
import SwiftUI

/// macOS owns this setting (it can also be changed in System Settings), so it is read from there, not stored.
@Observable
final class LoginItem {
    private(set) var status = SMAppService.mainApp.status
    private(set) var error: String?
    /// The choice in the settings window, applied when it is saved.
    var isWanted = false

    init() { reset() }

    var hasChanges: Bool { isWanted != isOn }
    private var isOn: Bool { status == .enabled || status == .requiresApproval }

    /// On by default, but only once: turning it off later is respected.
    static func turnOnAtFirstLaunch(defaults: UserDefaults = .standard, register: @MainActor () -> Bool = registerApp) {
        let key = "loginItemWasSetUp"
        guard !defaults.bool(forKey: key) else { return }
        // If macOS refuses, it is tried again the next time Notchcoon opens.
        if register() { defaults.set(true, forKey: key) }
    }

    private static func registerApp() -> Bool {
        try? SMAppService.mainApp.register()
        // Waiting for approval means macOS already has it, and the rest is up to the user.
        return [.enabled, .requiresApproval].contains(SMAppService.mainApp.status)
    }

    func reset() {
        error = nil
        status = SMAppService.mainApp.status
        isWanted = isOn
    }

    func save() {
        guard hasChanges else { return }
        error = nil
        do {
            if isWanted { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            self.error = error.localizedDescription
        }
        status = SMAppService.mainApp.status
    }
}

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let loginItem = LoginItem()
    private let colorEditor = ColorEditor()
    private let placeSearch = PlaceSearch()
    private let meetings: Meetings
    private let spotify: Spotify
    private var window: NSWindow?
    /// Connecting asks for permission or opens System Settings, and both take the focus.
    private var isConnecting = false

    init(meetings: Meetings, spotify: Spotify) {
        (self.meetings, self.spotify) = (meetings, spotify)
    }

    var isVisible: Bool { window?.isVisible ?? false }

    /// Beside the panel, so the changes can be seen while they are made.
    func show(beside notch: CGRect, on visibleFrame: CGRect) {
        let window = window ?? makeWindow()
        self.window = window
        if !window.isVisible {
            loginItem.reset()
            // Shorter on small screens, or the Save button would be below the edge. 84: title bar with tabs, and margins.
            window.setContentSize(CGSize(width: 460, height: min(660, visibleFrame.height - 84)))
            let widestPanel = NotchLayout.wideWidth * Preferences.Size.large.scale
            window.setFrameTopLeftPoint(CGPoint(
                x: min(notch.midX + widestPanel / 2 + 16, visibleFrame.maxX - window.frame.width),
                y: visibleFrame.maxY - 16))
        }
        window.makeKeyAndOrderFront(nil)
    }

    /// Access may have been given in System Settings.
    func windowDidBecomeKey(_ notification: Notification) { meetings.refresh() }

    /// Clicking anywhere else closes it, except in Connections, and the notch folds with it. Changes that are not saved would be lost, so then it stays.
    func windowDidResignKey(_ notification: Notification) {
        if !isConnecting, !Preferences.shared.hasChanges, !loginItem.hasChanges { window?.close() }
    }

    /// Whatever was not saved goes back to how it was.
    func windowWillClose(_ notification: Notification) {
        Preferences.shared.discard()
        loginItem.reset()
        placeSearch.query = ""
        isConnecting = false
        // Kept, its views would go on checking the music apps.
        window = nil
    }

    private func makeWindow() -> NSWindow {
        // Takes the keyboard focus without activating Notchcoon, which macOS may refuse for an app without a Dock icon.
        let window = NSPanel(contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        let content = NSHostingController(
            rootView: SettingsView(preferences: .shared, loginItem: loginItem, colorEditor: colorEditor,
                                   placeSearch: placeSearch, meetings: meetings, spotify: spotify,
                                   onConnections: { [weak self] in self?.isConnecting = $0 }))
        content.sizingOptions = []
        window.contentViewController = content
        window.title = "Notchcoon Settings"
        // Above the panel, which can overlap it on small screens.
        window.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
        window.hidesOnDeactivate = false
        window.allowsToolTipsWhenApplicationIsInactive = true
        window.canHide = false
        window.isReleasedWhenClosed = false
        window.delegate = self
        return window
    }
}

struct SettingsView: View {
    let preferences: Preferences
    let loginItem: LoginItem
    let colorEditor: ColorEditor
    let placeSearch: PlaceSearch
    let meetings: Meetings
    let spotify: Spotify
    let onConnections: (Bool) -> Void

    var body: some View {
        let hasChanges = preferences.hasChanges || loginItem.hasChanges
        VStack(spacing: 0) {
            TabView {
                Tab("General", systemImage: "gearshape") {
                    GeneralSettings(preferences: preferences, loginItem: loginItem, placeSearch: placeSearch)
                }
                Tab("Connections", systemImage: "link") {
                    Form {
                        CalendarSettings(preferences: preferences, meetings: meetings)
                        MusicSettings(preferences: preferences, spotify: spotify)
                    }
                    .formStyle(.grouped)
                    .onAppear { onConnections(true) }
                    .onDisappear { onConnections(false) }
                }
                Tab("Style", systemImage: "paintpalette") { StyleSettings(preferences: preferences, colorEditor: colorEditor) }
            }
            Divider()
            HStack {
                Text(hasChanges ? "Preview only: not saved yet" : "Everything is saved").foregroundStyle(.secondary)
                Spacer()
                Button("Discard") {
                    preferences.discard()
                    loginItem.reset()
                }
                Button("Save") {
                    preferences.save()
                    loginItem.save()
                }
                .keyboardShortcut(.defaultAction)
            }
            .disabled(!hasChanges)
            .padding(12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private extension View {
    /// A setting that only matters while the one above it is on.
    func under(_ isOn: Bool, level: CGFloat = 1) -> some View { padding(.leading, 16 * level).disabled(!isOn) }
}

private struct GeneralSettings: View {
    @Bindable var preferences: Preferences
    @Bindable var loginItem: LoginItem
    @Bindable var placeSearch: PlaceSearch

    var body: some View {
        Form {
            Section("General") {
                Toggle("Open at login", isOn: $loginItem.isWanted)
                Picker("Open the panel with", selection: $preferences.shortcut) {
                    ForEach(Shortcut.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                if loginItem.status == .requiresApproval {
                    LabeledContent("Needs your approval in System Settings") {
                        Button("Open Settings", action: SMAppService.openSystemSettingsLoginItems)
                    }
                }
                if let error = loginItem.error {
                    Text("Could not change it: \(error)").font(.callout).foregroundStyle(.red)
                }
            }
            Section("Music") {
                Toggle("Music", isOn: $preferences.showsMusic)
                Toggle("Song in the closed notch", isOn: $preferences.showsNowPlaying).under(preferences.showsMusic)
            }
            Section("Date and meetings") {
                Toggle("Date and time", isOn: $preferences.showsClock)
                Toggle(isOn: $preferences.showsMeetings) {
                    Text("Next meetings")
                    Text(preferences.showsClock ? "Click the time to see them" : "Only the notices, because the date and time are off")
                }
                Toggle("Big notice for video calls", isOn: $preferences.showsMeetingNotice).under(preferences.showsMeetings)
                Toggle("Sound", isOn: $preferences.playsMeetingSound)
                    .under(preferences.showsMeetings && preferences.showsMeetingNotice, level: 2)
                Toggle("Small notice for other events", isOn: $preferences.showsQuietNotice).under(preferences.showsMeetings)
            }
            Section("Weather") {
                Toggle("Weather", isOn: $preferences.showsWeather)
                Group {
                    LabeledContent("Location") {
                        Text(preferences.weatherPlace?.fullName ?? "Current location")
                        if preferences.weatherPlace != nil {
                            Button("Use current") { preferences.weatherPlace = nil }
                        }
                    }
                    TextField("Change location", text: $placeSearch.query, prompt: Text("Type a city"))
                    searchResults
                    Picker("Website", selection: $preferences.weatherSite) {
                        ForEach(WeatherSite.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                }
                .under(preferences.showsWeather)
            }
            Section("Tools") {
                Toggle("Timer", isOn: $preferences.showsTimer)
                Toggle("Keep awake", isOn: $preferences.showsKeepAwake)
                Toggle("File shelf", isOn: $preferences.showsShelf)
                Toggle("To-dos", isOn: $preferences.showsTodos)
                Toggle("Mac metrics", isOn: $preferences.showsMetrics)
                Toggle("Coonie the raccoon", isOn: $preferences.showsCoonie)
            }
            Section("Clipboard") {
                Toggle("Save what I copy", isOn: $preferences.savesClipboard)
                Picker("Saved items", selection: $preferences.historyLimit) {
                    ForEach([10, 20, 50], id: \.self) { Text("\($0)").tag($0) }
                }
                .under(preferences.savesClipboard)
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder private var searchResults: some View {
        switch placeSearch.state {
        case .idle: EmptyView()
        case .searching: Text("Searching…").foregroundStyle(.secondary)
        case .failed: Text("Could not search. Check your connection.").foregroundStyle(.secondary)
        case .found([]): Text("No city found with that name").foregroundStyle(.secondary)
        case .found(let places):
            ForEach(places, id: \.self) { place in
                Button {
                    preferences.weatherPlace = place
                    placeSearch.query = ""
                } label: {
                    Label(place.fullName, systemImage: "mappin.and.ellipse")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
