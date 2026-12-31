import SwiftUI

private extension AnyTransition {
    /// The old content leaves before the new one arrives, so they never overlap.
    static func fade(in duration: Double, after delay: Double, out: Double) -> AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeOut(duration: duration).delay(delay)),
                    removal: .opacity.animation(.easeOut(duration: out)))
    }
}

struct NotchView: View {
    let controller: NotchController
    let layout: NotchLayout

    var body: some View {
        VStack(spacing: NotchLayout.gap) {
            mainCard
            if let drawer = controller.visibleDrawer {
                Group {
                    switch drawer {
                    case .clipboard: ClipboardView(clipboard: controller.clipboard)
                    case .shelf: ShelfView(shelf: controller.shelf)
                    case .meetings: MeetingsView(meetings: controller.meetings)
                    case .timer: TimerView(countdown: controller.countdown, keyboard: controller.keyboard)
                    case .todos: TodosView(todos: controller.todos)
                    case .metrics: MetricsView(metrics: controller.metrics)
                    case .keepAwake: KeepAwakeView(keepAwake: controller.keepAwake, keyboard: controller.keyboard)
                    }
                }
                .padding(14)
                .frame(width: layout.expanded.width, height: layout.drawerHeight)
                .card(style, in: .rect(cornerRadius: style.cornerRadius, style: .continuous))
                .transition(.scale(scale: 0.94, anchor: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var style: Style { Preferences.shared.style.resolved(cover: controller.spotify.coverColor) }

    private var mainCard: some View {
        let isOpen = controller.isOpen
        let closedSize = layout.closed(sideWidth: controller.sideWidth).size
        let size = isOpen ? layout.expanded.size : closedSize
        let radius: CGFloat = isOpen ? style.cornerRadius : 10
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .continuous)
        return ZStack(alignment: .top) {
            if isOpen {
                content
                    .frame(width: size.width, height: size.height)
                    .transition(.fade(in: 0.25, after: 0.08, out: 0.12))
            } else if let meeting = controller.announcedMeeting {
                strip(size) {
                    Circle().fill(meeting.color).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(meeting.title).font(.system(size: 11, weight: .semibold))
                } right: {
                    // Changes to "now" exactly when it starts.
                    TimelineView(.periodic(from: meeting.start - 60, by: 60)) { context in
                        Text(meeting.countdown(at: context.date) ?? "now").font(.system(size: 11)).monospacedDigit().fixedSize()
                    }
                    if let url = meeting.joinURL {
                        Button { controller.join(meeting) } label: {
                            Text("Join").font(.system(size: 11, weight: .semibold)).fixedSize()
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3)
                                .background(.white.opacity(0.25), in: .capsule)
                                // Up to the edge of the screen, where the pointer stops.
                                .frame(maxHeight: .infinity)
                                .contentShape(.rect)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Join \(meeting.title)")
                        .help(url.host() ?? "")
                    }
                }
            } else if controller.sideWidth > 0 {
                let track = controller.stripTrack
                strip(size) {
                    if let track {
                        Artwork(image: controller.spotify.cover, side: 22, radius: 6)
                        Text(track.title).font(.system(size: 11, weight: .semibold))
                    } else if controller.countdown.running != nil {
                        Image(systemName: "hourglass").font(.system(size: 13))
                    }
                } right: {
                    if let running = controller.countdown.running {
                        Text(timerInterval: running, countsDown: true).font(.system(size: 12, weight: .semibold)).monospacedDigit()
                            .multilineTextAlignment(.trailing)
                    } else if let track {
                        Text(track.artist).font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                    // The closed notch is always black, where a dark accent would not be seen.
                    if track != nil { Equalizer(color: style.accent.contrast(with: RGB(0)) < 3 ? .white : style.accent.nsColor).fixedSize() }
                }
                .accessibilityElement(children: track == nil ? .combine : .ignore)
                .accessibilityLabel(track.map { "Now playing: \($0.title), \($0.artist)" } ?? "Timer")
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .background(alignment: .top) {
            // Always there and only faded, so the material never changes at once.
            if style.blendsIntoNotch {
                // Solid black beside the camera, so the panel seems to flow out of the notch.
                LinearGradient(stops: [
                    .init(color: .black, location: 0.5 * layout.notch.height / layout.expanded.height),
                    .init(color: .black.opacity(0), location: (layout.notch.height + 16) / layout.expanded.height),
                ], startPoint: .top, endPoint: .bottom)
                .frame(height: layout.expanded.height)
            }
        }
        .background(.black.opacity(isOpen ? 0 : 1))
        .clipShape(shape)
        .card(style, in: shape, showsBorder: isOpen)
    }

    /// Both sides of the closed notch.
    private func strip(_ size: CGSize, @ViewBuilder left: () -> some View, @ViewBuilder right: () -> some View) -> some View {
        // The camera housing hides the middle; the extra 16 pt keep the text off its edges.
        HStack(spacing: layout.notch.width + 16) {
            HStack(spacing: 7, content: left).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 7, content: right).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .lineLimit(1)
        .padding(.horizontal, 9)
        .frame(width: size.width, height: size.height)
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
        .transition(.fade(in: 0.2, after: 0.15, out: 0.08))
    }

    private var content: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                if Preferences.shared.savesClipboard {
                    IconButton("Clipboard", symbol: controller.drawer == .clipboard ? "clipboard.fill" : "clipboard",
                               size: 13, isOn: controller.drawer == .clipboard) { controller.toggle(.clipboard) }
                }
                if Preferences.shared.showsShelf {
                    IconButton("Files", symbol: controller.shelf.items.isEmpty ? "tray" : "tray.full", size: 13, isOn: controller.drawer == .shelf) { controller.toggle(.shelf) }
                }
                if Preferences.shared.showsTimer {
                    IconButton("Timer", symbol: controller.countdown.state == .finished ? "bell.fill" : "hourglass", size: 13, isOn: controller.drawer == .timer) { controller.toggle(.timer) }
                }
                if Preferences.shared.showsMetrics {
                    IconButton("Mac metrics", symbol: "chart.bar.fill", size: 13, isOn: controller.drawer == .metrics) { controller.toggle(.metrics) }
                }
                if Preferences.shared.showsCoonie {
                    CoonieView(notchWidth: layout.notch.width).padding(.horizontal, 4)
                } else {
                    Spacer()
                }
                if Preferences.shared.showsTodos {
                    IconButton("To-dos", symbol: "checklist", size: 13, isOn: controller.drawer == .todos) { controller.toggle(.todos) }
                }
                if Preferences.shared.showsKeepAwake {
                    IconButton("Keep awake", symbol: controller.keepAwake.mode == .off ? "cup.and.saucer" : "cup.and.saucer.fill",
                               size: 13, isOn: controller.drawer == .keepAwake) { controller.toggle(.keepAwake) }
                }
                IconButton("Settings", symbol: "gearshape", size: 13, action: controller.openSettings)
                QuitButton()
            }
            .foregroundStyle(style.blendsIntoNotch ? .white : style.text.color)
            .padding(.horizontal, 14)
            .frame(height: layout.notch.height)

            HStack(spacing: sized(24)) {
                let preferences = Preferences.shared
                if preferences.showsWeather {
                    WeatherView(weather: controller.weather)
                        .frame(maxWidth: preferences.showsMusic ? sized(112) : .infinity)
                        .onAppear(perform: controller.weather.refreshIfStale)
                }
                if preferences.showsMusic {
                    MusicView(spotify: controller.spotify).frame(maxWidth: .infinity)
                }
                if preferences.showsClock {
                    ClockView(nextMeeting: preferences.showsMeetings ? controller.meetings.next : nil,
                              onOpen: preferences.showsMeetings ? { controller.toggle(.meetings) } : nil)
                        .frame(maxWidth: preferences.showsMusic ? sized(100) : .infinity)
                }
                if !preferences.showsMusic, !preferences.showsWeather, !preferences.showsClock {
                    Notice(text: "Choose what to show in Settings", action: ("Settings", controller.openSettings))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 14)
        }
    }
}

private struct WeatherView: View {
    let weather: Weather
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch weather.state {
        case .loading: Notice(text: "Loading weather…")
        case .failed: Notice(text: "Could not load the weather", action: ("Retry", weather.refreshIfStale))
        case .denied:
            Notice(text: "No location access",
                   action: ("Open Settings", { openPrivacySettings("Privacy_LocationServices") }))
        case .loaded(let forecast, let city, let place):
            let summary = forecast.summary
            VStack(spacing: 3) {
                Button {
                    NSWorkspace.shared.open(Preferences.shared.weatherSite.page(latitude: place.latitude, longitude: place.longitude))
                } label: {
                    VStack(spacing: 3) {
                        if let city { Text(city).font(.ui(10)).lineLimit(1) }
                        HStack(spacing: 6) {
                            // The colored symbols have white clouds, invisible on a light background.
                            Image(systemName: summary.symbol).symbolRenderingMode(colorScheme == .dark ? .multicolor : .hierarchical).font(.ui(17))
                            Text(degrees(forecast.current.temperature_2m)).font(.ui(30, .light)).monospacedDigit()
                        }
                        Text(summary.text).font(.ui(10))
                        if let high = forecast.daily.temperature_2m_max.first, let low = forecast.daily.temperature_2m_min.first {
                            Text("↑\(degrees(high)) ↓\(degrees(low))").font(.ui(10)).dimmed()
                                .accessibilityLabel("High \(degrees(high)), low \(degrees(low))")
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(PressStyle())
                .accessibilityHint("Opens the full forecast")
                .help("Open the full forecast")
                // Open-Meteo's licence (CC BY 4.0) requires attribution.
                Link("Open-Meteo", destination: URL(string: "https://open-meteo.com/")!)
                    .font(.ui(9)).dimmed()
            }
            .frame(maxHeight: .infinity)
        }
    }

    private func degrees(_ value: Double) -> String {
        "\(Int(value.rounded()))°"
    }
}
