import AppKit
import Observation
import SwiftUI

private final class NotchPanel: NSPanel {
    // AppKit would otherwise push the window below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    /// Only while something is typed: otherwise ⌘V would land here and not in the app in use.
    var usesKeyboard = false {
        didSet {
            if usesKeyboard {
                makeKey()
            } else if isKeyWindow {
                makeFirstResponder(nil)
                resignKey()
            }
        }
    }
    var onBecomeKey: () -> Void = {}
    var onResignKey: () -> Void = {}
    override var canBecomeKey: Bool { usesKeyboard }

    override func becomeKey() {
        super.becomeKey()
        onBecomeKey()
    }

    override func resignKey() {
        super.resignKey()
        onResignKey()
    }
}

private final class NotchHostingView: NSHostingView<NotchView> {
    var onEnter: () -> Void = {}
    var onExit: () -> Void = {}
    /// Whether files dragged over the notch are welcome. It also opens the panel, because a drag sends no `mouseEntered`.
    var onFilesEnter: () -> Bool = { false }
    var onFilesDrop: ([URL]) -> Void = { _ in }

    // Copy only: the source app must never treat the drop as a move.
    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation { onFilesEnter() ? .copy : [] }
    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation { onFilesEnter() ? .copy : [] }
    override func prepareForDragOperation(_ sender: any NSDraggingInfo) -> Bool { true }
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        onFilesDrop(urls)
        return !urls.isEmpty
    }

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

    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        onExit()
    }
}

/// Whether the open panel has to close, asked again and again with where the pointer is.
nonisolated struct ClosingRule {
    /// Opened without the mouse, it stays open until the pointer has been inside once.
    private var hasEntered: Bool
    private var misses = 0

    init(hasEntered: Bool) { self.hasEntered = hasEntered }

    /// `isBusy` keeps it open wherever the pointer is.
    mutating func shouldClose(isInside: Bool, isBusy: Bool, isPressed: Bool, isWelcomingFiles: Bool) -> Bool {
        // The song bar can be dragged past the edge of the panel. Pressing once outside is a click somewhere else.
        let isDragging = hasEntered && isPressed && !isWelcomingFiles && misses == 0
        if isInside || isBusy || isDragging {
            hasEntered = true
            misses = 0
        } else if hasEntered {
            misses += 1
        }
        // About 0.7 s, asked every 100 ms, so leaving for a moment does not close it.
        return misses >= 7
    }
}

/// Whether the closed panel has to open. Closed without the mouse, the pointer may still rest on the notch, and must not open it again.
nonisolated struct OpeningRule {
    var staysClosed = false

    /// The pointer also "enters" and "leaves" when the window changes size under it, so only where it really is counts.
    @discardableResult
    mutating func shouldOpen(isHovered: Bool) -> Bool {
        if !isHovered { staysClosed = false }
        return isHovered && !staysClosed
    }
}

/// The card that hangs below the open panel, one at a time.
enum Drawer { case clipboard, timer, keepAwake, shelf, metrics, todos, meetings }

@Observable
final class NotchController {
    let spotify = Spotify()
    let clipboard = Clipboard()
    let weather = Weather()
    let countdown = Countdown()
    let keepAwake = KeepAwake()
    let keyboard = Keyboard()
    let metrics = Metrics()
    let todos = Todos()
    let shelf = Shelf()
    let meetings = Meetings()
    /// Only one, because it remembers what has played.
    private let chime = MeetingChime()
    private(set) var isOpen = false
    private(set) var drawer: Drawer?
    /// Nil too when its feature is turned off in the settings.
    var visibleDrawer: Drawer? {
        switch drawer {
        case .clipboard: Preferences.shared.savesClipboard ? drawer : nil
        case .timer: Preferences.shared.showsTimer ? drawer : nil
        case .keepAwake: Preferences.shared.showsKeepAwake ? drawer : nil
        case .shelf: Preferences.shared.showsShelf ? drawer : nil
        case .todos: Preferences.shared.showsTodos ? drawer : nil
        case .metrics: Preferences.shared.showsMetrics ? drawer : nil
        // Opened from the clock.
        case .meetings: Preferences.shared.showsMeetings && Preferences.shared.showsClock ? drawer : nil
        case nil: nil
        }
    }
    /// Width of the strip on each side of the closed notch, 0 when nothing plays, no timer runs and no quiet notice shows.
    private(set) var sideWidth: CGFloat = 0
    /// The meeting of the notice in the closed notch.
    private var notice: Meeting?
    /// With a link to join, the notice takes the place of the closed notch, and the panel does not open until it is gone.
    var announcedMeeting: Meeting? { notice?.joinURL == nil ? nil : notice }
    /// Without a link there is nothing to click: it only takes the place of the song or the timer.
    var quietMeeting: Meeting? { notice?.joinURL == nil ? notice : nil }

    @ObservationIgnored private lazy var settings = SettingsWindow(meetings: meetings, spotify: spotify)
    @ObservationIgnored private var panel: NotchPanel?
    /// Only while a notice shows. Apart from the panel, because light that is drawn there would block the clicks on what is below.
    @ObservationIgnored private var glow: NotchPanel?
    @ObservationIgnored private var layout: NotchLayout?
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []
    /// Files are being dragged in: if they leave again, the panel must not stay in the way.
    @ObservationIgnored private var isWelcomingFiles = false
    @ObservationIgnored private lazy var hotKey = HotKey { [weak self] in self?.togglePanel() }
    @ObservationIgnored private var opening = OpeningRule()
    @ObservationIgnored private var animationEnd = ContinuousClock.now

    func start() {
        clipboard.start()
        Task { await followSpotify() }
        weather.start()
        meetings.start()
        clipboard.onSearchChange = { [weak self] in self?.panel?.usesKeyboard = $0 }
        keyboard.onChange = { [weak self] in self?.panel?.usesKeyboard = $0 }
        todos.onFormChange = { [weak self] in self?.panel?.usesKeyboard = $0 }
        countdown.onChange = { [weak self] in self?.countdownChanged() }
        hotKey.use(Preferences.shared.shortcut)
        Preferences.shared.onShortcutChange = { [weak self] in self?.hotKey.use(Preferences.shared.shortcut) }
        Preferences.shared.onCalendarsChange = { [weak self] in self?.meetings.refresh() }
        Preferences.shared.onPlayersChange = { [weak self] in Task { await self?.spotify.refresh() } }
        // At once: the next check may come when the sound is over.
        Preferences.shared.onMeetingSoundChange = { [weak self] in self?.updateStrip() }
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
                        scale: Preferences.shared.size.scale, isWide: Preferences.shared.isWide)
        }.first
        guard new != layout else { return }
        if let new, isOpen, settings.isVisible, let panel, let view = panel.contentView as? NotchHostingView {
            // Resize in place, so the change is visible from the settings window.
            layout = new
            view.rootView = NotchView(controller: self, layout: new)
            panel.setFrame(openFrame(new), display: true)
            return
        }
        cancelTasks()
        endTyping()
        isOpen = false
        drawer = nil
        layout = new
        panel?.orderOut(nil)
        panel = new.map(makePanel)
        panel?.orderFrontRegardless()
        glow?.orderOut(nil)
        glow = nil
        updateGlow()
        // Without the notch there is no notice to answer.
        if new == nil { chime.stop() }
    }

    private func makeWindow(_ frame: CGRect) -> NotchPanel {
        let panel = NotchPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.canHide = false
        panel.isReleasedWhenClosed = false
        return panel
    }

    private func updateGlow() {
        guard announcedMeeting != nil, !isOpen, let layout else {
            glow?.orderOut(nil)
            glow = nil
            return
        }
        guard glow == nil else { return }
        let frame = layout.noticeGlow.integral
        let new = makeWindow(frame)
        // Behind the notice.
        new.level = .statusBar
        new.ignoresMouseEvents = true
        let view = NSHostingView(rootView: NoticeGlow())
        view.sizingOptions = []
        view.safeAreaRegions = []
        new.contentView = view
        new.setFrame(frame, display: true)
        new.alphaValue = 0
        new.orderFrontRegardless()
        glow = new
        // While the notice grows over it.
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.6
            $0.timingFunction = CAMediaTimingFunction(name: .easeIn)
            new.animator().alphaValue = 1
        }
    }

    private func makePanel(_ layout: NotchLayout) -> NotchPanel {
        let panel = makeWindow(closedFrame(layout))
        // Notchcoon is never the active app, and the icons have no other name.
        panel.allowsToolTipsWhenApplicationIsInactive = true
        // Clicking in another app ends the typing, and then the panel can close.
        panel.onResignKey = { [weak self] in self?.lostKeyboard() }
        panel.onBecomeKey = { [weak self] in self.map { $0.todos.isTyping = $0.todos.isFormShown } }
        let view = NotchHostingView(rootView: NotchView(controller: self, layout: layout))
        view.sizingOptions = []
        view.safeAreaRegions = []
        view.onEnter = { [weak self] in self?.openIfHovered() }
        view.onExit = { [weak self] in
            guard let self else { return }
            opening.shouldOpen(isHovered: isHovered)
        }
        view.onFilesEnter = { [weak self] in self?.welcomeFiles() ?? false }
        view.onFilesDrop = { [weak self] in self?.shelf.add($0) }
        view.registerForDraggedTypes([.fileURL])
        panel.contentView = view
        panel.setFrame(closedFrame(layout), display: true)
        return panel
    }

    private func welcomeFiles() -> Bool {
        // The shelf's own files, on their way out, are already here.
        guard Preferences.shared.showsShelf, !shelf.isDragging else { return false }
        open(hovered: true)
        guard isOpen else { return false }
        isWelcomingFiles = true
        if drawer != .shelf { toggle(.shelf) }
        return true
    }

    private var isHovered: Bool { layout.map { NotchLayout.contains(NSEvent.mouseLocation, in: closedFrame($0)) } ?? false }

    private func openIfHovered() {
        if opening.shouldOpen(isHovered: isHovered) { open(hovered: true) }
    }

    func open(hovered: Bool = false) {
        guard !isOpen, announcedMeeting == nil, let panel, let layout else { return }
        cancelTasks()
        panel.setFrame(openFrame(layout), display: true)
        animate { isOpen = true }
        // Access may have been given in System Settings.
        meetings.refresh()
        if Preferences.shared.showsMusic {
            Task {
                await waitForAnimation()
                await spotify.refresh()
            }
        }
        tasks = [Task { await closeWhenPointerLeaves(hasEntered: hovered) }]
    }

    private func closeWhenPointerLeaves(hasEntered: Bool) async {
        var rule = ClosingRule(hasEntered: hasEntered)
        while true {
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            guard let layout else { return }
            let pointer = NSEvent.mouseLocation
            let isInside = NotchLayout.contains(pointer, in: visibleDrawer != nil ? layout.expandedWithDrawer : layout.expanded)
                // The closed strip can be wider than the panel: leaving through it would open the panel again.
                || NotchLayout.contains(pointer, in: closedFrame(layout))
            let isPressed = NSEvent.pressedMouseButtons != 0
            if !isPressed { isWelcomingFiles = false }
            let isBusy = settings.isVisible || clipboard.isSearching || keyboard.typing != nil || todos.isTyping || shelf.isDragging
            if rule.shouldClose(isInside: isInside, isBusy: isBusy, isPressed: isPressed, isWelcomingFiles: isWelcomingFiles) { break }
        }
        close()
    }

    /// `staysClosed` keeps it closed even with the pointer resting on the notch.
    func close(staysClosed: Bool = false) {
        // Without its view a drag would be cancelled.
        guard isOpen, !shelf.isDragging else { return }
        opening.staysClosed = staysClosed
        cancelTasks()
        endTyping()
        animate {
            isOpen = false
            drawer = nil
        }
        updateGlow()
        shrinkAfterAnimation()
    }

    /// The window only covers what is visible, so it never blocks clicks on the rest of the menu bar.
    private func shrinkAfterAnimation() {
        tasks = [Task {
            await waitForAnimation()
            guard !Task.isCancelled, let panel, let layout else { return }
            panel.setFrame(closedFrame(layout), display: true)
            openIfHovered()
        }]
    }

    /// Whole points, like the window: the pointer enters only once, so a point inside one must be inside the other.
    private func closedFrame(_ layout: NotchLayout) -> CGRect {
        layout.closed(sideWidth: sideWidth, showsNotice: announcedMeeting != nil).integral
    }

    /// Also covers the closed strip, which can be wider than the panel, so nothing is cut while it opens or closes.
    /// Whole points: AppKit would round the frame and shift everything by a pixel.
    private func openFrame(_ layout: NotchLayout) -> CGRect {
        layout.expandedWithDrawer.union(closedFrame(layout)).integral
    }

    /// shortcut: asks Spotify every 2 s while closed, listen to its playback notifications if that ever costs battery
    private func followSpotify() async {
        while true {
            await waitForAnimation()
            if Preferences.shared.showsMusic { await spotify.refresh() }
            stopHiddenTools()
            updateStrip()
            try? await Task.sleep(for: .seconds(spotify.hasTimedOut ? 10 : isOpen ? 1 : 2))
        }
    }

    /// Turned off in the settings, they would go on without a button to stop them. The saved ones: a preview must not stop anything.
    private func stopHiddenTools() {
        let saved = Preferences.shared.saved
        if !saved.showsKeepAwake, keepAwake.mode != .off { keepAwake.set(.off) }
        if !saved.showsTimer, countdown.state != .idle { countdown.stop() }
    }

    /// The song in the closed notch, unless it is turned off.
    var stripTrack: Spotify.Track? {
        let preferences = Preferences.shared
        return preferences.showsMusic && preferences.showsNowPlaying ? spotify.playingTrack : nil
    }

    private func countdownChanged() {
        updateStrip()
        guard countdown.state == .finished else { return }
        NSSound(named: "Glass")?.play()
        open()
        // Behind the notice of a meeting: the bell of the timer shows it when the panel opens.
        guard isOpen else { return }
        // Changing the card would send what is being typed to the app in use.
        if drawer != .timer, panel?.isKeyWindow != true { toggle(.timer) }
    }

    func join(_ meeting: Meeting) {
        meetings.join(meeting)
        noticeAnswered()
    }

    func dismiss(_ meeting: Meeting) {
        meetings.dismiss(meeting)
        noticeAnswered()
    }

    private func noticeAnswered() {
        // First, or it would silence the notice of another meeting that comes next.
        chime.stop()
        updateStrip()
        // The pointer that has just clicked must not open the panel.
        opening.staysClosed = true
    }

    private func updateStrip() {
        let preferences = Preferences.shared
        let meeting = preferences.showsMeetings
            ? Meeting.toAnnounce(meetings.upcoming, at: .now, dismissed: meetings.dismissed,
                                 withLink: preferences.showsMeetingNotice, withoutLink: preferences.showsQuietNotice) : nil
        let isBig = meeting?.joinURL != nil
        // Before the guard: nothing else changes when the meeting starts.
        chime.update(layout != nil && isBig && preferences.playsMeetingSound ? meeting : nil)
        let new = (meeting != nil && !isBig) || stripTrack != nil ? NotchLayout.nowPlayingWidth : countdown.running != nil ? NotchLayout.timerWidth : 0
        guard new != sideWidth || meeting != notice else { return }
        if let panel, let layout {
            panel.setFrame(panel.frame.union(layout.closed(sideWidth: new, showsNotice: isBig)).integral, display: true)
        }
        animate {
            sideWidth = new
            notice = meeting
        }
        updateGlow()
        if !isOpen {
            cancelTasks()
            shrinkAfterAnimation()
        }
    }

    func openSettings() {
        guard let layout, let screen = panel?.screen else { return }
        settings.show(beside: layout.notch, on: screen.visibleFrame)
    }

    /// Gives the keyboard back to the app in use.
    private func endTyping() {
        lostKeyboard()
        todos.isFormShown = false
    }

    /// The form of the to-dos stays: a click in it takes the keyboard again, for example after copying something elsewhere.
    private func lostKeyboard() {
        clipboard.endSearch()
        keyboard.typing = nil
        todos.isTyping = false
    }

    /// Without the mouse.
    func togglePanel() { isOpen ? close(staysClosed: true) : open() }

    func toggle(_ new: Drawer) {
        guard !shelf.isDragging else { return }
        endTyping()
        animate { drawer = drawer == new ? nil : new }
    }

    private func cancelTasks() {
        tasks.forEach { $0.cancel() }
        tasks = []
    }

    private func animate(_ change: () -> Void) {
        // Settles the new window size first, or the card would also slide sideways to its new center.
        panel?.contentView?.layoutSubtreeIfNeeded()
        animationEnd = .now + .milliseconds(550)
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .smooth(duration: 0.35), change)
    }

    /// Asking Spotify blocks the main thread and resizing the window redraws it, so both wait until nothing moves.
    private func waitForAnimation() async {
        while animationEnd > .now, !Task.isCancelled { try? await Task.sleep(until: animationEnd) }
    }
}
