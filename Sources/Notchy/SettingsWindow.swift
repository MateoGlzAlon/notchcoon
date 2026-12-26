import AppKit
import Observation
import ServiceManagement
import SwiftUI

/// macOS owns this setting (it can also be changed in System Settings), so it is read from there, not stored.
@Observable
final class LoginItem {
    private(set) var status = SMAppService.mainApp.status
    private(set) var error: String?

    var isOn: Bool {
        get { status == .enabled || status == .requiresApproval }
        set {
            error = nil
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                self.error = error.localizedDescription
            }
            refresh()
        }
    }

    func refresh() { status = SMAppService.mainApp.status }
}

final class SettingsWindow: NSObject, NSWindowDelegate {
    private let loginItem = LoginItem()
    private var window: NSWindow?

    var isVisible: Bool { window?.isVisible ?? false }

    /// Beside the panel, so the changes can be seen while they are made.
    func show(beside notch: CGRect, on visibleFrame: CGRect) {
        loginItem.refresh()
        let window = window ?? makeWindow()
        self.window = window
        if !window.isVisible {
            let widestPanel = NotchLayout.baseWidth * Preferences.Size.large.scale
            window.setFrameTopLeftPoint(CGPoint(
                x: min(notch.midX + widestPanel / 2 + 16, visibleFrame.maxX - window.frame.width),
                y: visibleFrame.maxY - 16))
        }
        window.makeKeyAndOrderFront(nil)
    }

    /// Clicking anywhere else closes it, and the notch folds with it.
    func windowDidResignKey(_ notification: Notification) { closeUnlessStillInUse() }

    func windowWillClose(_ notification: Notification) {
        if NSColorPanel.sharedColorPanelExists { NSColorPanel.shared.close() }
    }

    /// The color picker is a window of its own, so using it takes the focus from the settings.
    private func closeUnlessStillInUse() {
        Task {
            // The next window gets the focus a moment after this one loses it.
            try? await Task.sleep(for: .milliseconds(100))
            guard let window, window.isVisible, !window.isKeyWindow else { return }
            if NSColorPanel.sharedColorPanelExists, NSColorPanel.shared.isKeyWindow { return }
            window.close()
        }
    }

    @objc private func colorPanelDidResignKey() { closeUnlessStillInUse() }

    private func makeWindow() -> NSWindow {
        // Takes the keyboard focus without activating Notchy, which macOS may refuse for an app without a Dock icon.
        let window = NSPanel(contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        window.contentViewController = NSHostingController(
            rootView: SettingsView(preferences: .shared, loginItem: loginItem))
        window.title = "Notchy Settings"
        window.level = .floating
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.delegate = self
        let colorPanel = NSColorPanel.shared
        colorPanel.level = .floating
        colorPanel.hidesOnDeactivate = false
        NotificationCenter.default.addObserver(
            self, selector: #selector(colorPanelDidResignKey), name: NSWindow.didResignKeyNotification, object: colorPanel)
        return window
    }
}

struct SettingsView: View {
    let preferences: Preferences
    let loginItem: LoginItem

    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettings(preferences: preferences, loginItem: loginItem) }
            Tab("Style", systemImage: "paintpalette") { StyleSettings(preferences: preferences) }
        }
        .frame(width: 460, height: 620)
    }
}

private struct GeneralSettings: View {
    @Bindable var preferences: Preferences
    @Bindable var loginItem: LoginItem

    var body: some View {
        Form {
            Section("General") {
                Toggle("Open at login", isOn: $loginItem.isOn)
                if loginItem.status == .requiresApproval {
                    LabeledContent("Needs your approval in System Settings") {
                        Button("Open Settings", action: SMAppService.openSystemSettingsLoginItems)
                    }
                }
                if let error = loginItem.error {
                    Text("Could not change it: \(error)").font(.callout).foregroundStyle(.red)
                }
            }
            Section("Show") {
                Toggle("Spotify music", isOn: $preferences.showsMusic)
                Toggle("Now playing in the closed notch", isOn: $preferences.showsNowPlaying)
                    .disabled(!preferences.showsMusic)
                Toggle("Weather", isOn: $preferences.showsWeather)
            }
            Section("Clipboard") {
                Toggle("Save what I copy", isOn: $preferences.savesClipboard)
                Picker("Saved items", selection: $preferences.historyLimit) {
                    ForEach([10, 20, 50], id: \.self) { Text("\($0)").tag($0) }
                }
                .disabled(!preferences.savesClipboard)
            }
        }
        .formStyle(.grouped)
    }
}
