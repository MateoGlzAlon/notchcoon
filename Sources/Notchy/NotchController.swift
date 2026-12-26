import AppKit
import Observation
import SwiftUI

private final class NotchPanel: NSPanel {
    // AppKit would otherwise push the window below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

private final class NotchHostingView: NSHostingView<NotchView> {
    var onEnter: () -> Void = {}

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self && area.userInfo?["notch"] != nil { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: ["notch": true]))
    }

    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        onEnter()
    }
}

@Observable
final class NotchController {
    let spotify = Spotify()
    let clipboard = Clipboard()
    let weather = Weather()
    private(set) var isOpen = false
    private(set) var isClipboardOpen = false

    @ObservationIgnored private let settings = SettingsWindow()
    @ObservationIgnored private var panel: NSPanel?
    @ObservationIgnored private var layout: NotchLayout?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []

    func start() {
        clipboard.start()
        weather.start()
        updateScreen()
        Preferences.shared.onSizeChange = { [weak self] in self?.updateScreen() }
        NotificationCenter.default.addObserver(
            self, selector: #selector(updateScreen), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    /// shortcut: only the built-in notch, add a floating bar when external displays matter
    @objc private func updateScreen() {
        let new = NSScreen.screens.lazy.compactMap {
            NotchLayout(screen: $0.frame, topInset: $0.safeAreaInsets.top,
                        left: $0.auxiliaryTopLeftArea, right: $0.auxiliaryTopRightArea,
                        scale: Preferences.shared.size.scale)
        }.first
        guard new != layout else { return }
        cancelTasks()
        isOpen = false
        isClipboardOpen = false
        layout = new
        panel?.orderOut(nil)
        panel = new.map(makePanel)
        panel?.orderFrontRegardless()
    }

    private func makePanel(_ layout: NotchLayout) -> NSPanel {
        let panel = NotchPanel(contentRect: layout.notch, styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        let view = NotchHostingView(rootView: NotchView(controller: self, layout: layout))
        view.sizingOptions = []
        view.safeAreaRegions = []
        view.onEnter = { [weak self] in self?.openIfHovered() }
        panel.contentView = view
        panel.setFrame(layout.notch, display: true)
        return panel
    }

    private func openIfHovered() {
        guard let layout, NotchLayout.contains(NSEvent.mouseLocation, in: layout.notch) else { return }
        open(hovered: true)
    }

    func open(hovered: Bool = false) {
        guard !isOpen, let panel, let layout else { return }
        cancelTasks()
        panel.setFrame(layout.expandedWithClipboard, display: true)
        withAnimation(animation) { isOpen = true }
        weather.refreshIfStale()
        tasks = [
            Task {
                while !Task.isCancelled {
                    if Preferences.shared.showsMusic { await spotify.refresh() }
                    try? await Task.sleep(for: .seconds(1))
                }
            },
            Task { await closeWhenPointerLeaves(layout, hasEntered: hovered) },
        ]
    }

    private func closeWhenPointerLeaves(_ layout: NotchLayout, hasEntered: Bool) async {
        // Opened without the mouse, it stays open until the pointer has been inside once.
        var hasEntered = hasEntered
        var misses = 0
        while misses < 2 {
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            let area = isClipboardOpen ? layout.expandedWithClipboard : layout.expanded
            if NotchLayout.contains(NSEvent.mouseLocation, in: area) {
                hasEntered = true
                misses = 0
            } else if hasEntered {
                misses += 1
            }
        }
        close()
    }

    func close() {
        guard isOpen, let panel, let layout else { return }
        cancelTasks()
        withAnimation(animation) {
            isOpen = false
            isClipboardOpen = false
        }
        tasks = [Task {
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            // Shrink the window so it never blocks clicks on the menu bar.
            panel.setFrame(layout.notch, display: true)
            openIfHovered()
        }]
    }

    func openSettings() {
        close()
        settings.show()
    }

    func toggleClipboard() {
        withAnimation(animation) { isClipboardOpen.toggle() }
    }

    private func cancelTasks() {
        tasks.forEach { $0.cancel() }
        tasks = []
    }

    private var animation: Animation? {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .snappy(duration: 0.3)
    }
}
