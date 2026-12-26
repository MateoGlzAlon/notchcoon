import SwiftUI

/// Scales a length with the size chosen in the settings.
private func sized(_ value: CGFloat) -> CGFloat { value * Preferences.shared.size.scale }

private extension Font {
    static func ui(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        .system(size: sized(size), weight: weight, design: Preferences.shared.style.typeface.design)
    }
}

private extension View {
    /// Less important text. The system's `.secondary` is too faint on a colored background.
    func dimmed() -> some View { foregroundStyle(.foreground.opacity(Style.dimmedOpacity)) }
}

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
            if controller.isClipboardOpen, Preferences.shared.savesClipboard {
                ClipboardView(clipboard: controller.clipboard)
                    .padding(14)
                    .frame(width: layout.expanded.width, height: layout.clipboardHeight)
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
            } else if controller.sideWidth > 0, let track = controller.spotify.playingTrack {
                // The camera housing hides the middle; the extra 16 pt keep the text off its edges.
                HStack(spacing: layout.notch.width + 16) {
                    HStack(spacing: 7) {
                        Artwork(image: controller.spotify.cover, side: 22, radius: 6)
                        Text(track.title).font(.system(size: 11, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 7) {
                        Text(track.artist).font(.system(size: 11)).foregroundStyle(.secondary)
                        // The closed notch is always black, where a dark accent would not be seen.
                        Equalizer(color: style.accent.contrast(with: RGB(0)) < 3 ? .white : style.accent.nsColor).fixedSize()
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .lineLimit(1)
                .padding(.horizontal, 9)
                .frame(width: size.width, height: size.height)
                .foregroundStyle(.white)
                .environment(\.colorScheme, .dark)
                .transition(.fade(in: 0.2, after: 0.15, out: 0.08))
                .accessibilityElement()
                .accessibilityLabel("Now playing: \(track.title), \(track.artist)")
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

    private var content: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                if Preferences.shared.savesClipboard {
                    IconButton("Clipboard", symbol: controller.isClipboardOpen ? "clipboard.fill" : "clipboard",
                               size: 13, action: controller.toggleClipboard)
                }
                Spacer()
                IconButton("Settings", symbol: "gearshape", size: 13, action: controller.openSettings)
                IconButton("Quit Notchcoon", symbol: "power") { NSApp.terminate(nil) }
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
                    ClockView().frame(maxWidth: preferences.showsMusic ? sized(100) : .infinity)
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

private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

private struct IconButton: View {
    let label: String
    let symbol: String
    let size: CGFloat
    let area: CGFloat
    let action: () -> Void

    init(_ label: String, symbol: String, size: CGFloat = 12, area: CGFloat = 28, action: @escaping () -> Void) {
        (self.label, self.symbol, self.size, self.area, self.action) = (label, symbol, size, area, action)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .frame(width: area, height: area)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
        .help(label)
    }
}

/// Message plus the one action that fixes it.
private struct Notice: View {
    let text: String
    var action: (label: String, run: () -> Void)?

    var body: some View {
        VStack(spacing: 8) {
            Text(text).font(.ui(10)).dimmed().multilineTextAlignment(.center)
            if let action { Button(action.label, action: action.run).buttonStyle(.bordered).buttonBorderShape(.capsule) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private func openPrivacySettings(_ pane: String) {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
}

private struct Artwork: View {
    let image: NSImage?
    let side: CGFloat
    let radius: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "music.note").font(.system(size: side / 4)).frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.foreground.opacity(0.1))
            }
        }
        .frame(width: side, height: side)
        .clipShape(.rect(cornerRadius: Preferences.shared.style.hasRoundCover ? side / 2 : radius, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct MusicView: View {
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

private struct ClipboardView: View {
    let clipboard: Clipboard

    var body: some View {
        switch clipboard.access {
        case .notActivated:
            Notice(text: "Keeps the latest text and images you copy", action: ("Turn on clipboard", clipboard.activate))
        case .needsSettings:
            Notice(text: "Always allow Notchcoon to paste from other apps",
                   action: ("Open Settings", { openPrivacySettings("Privacy_Pasteboard") }))
        case .allowed where clipboard.history.items.isEmpty:
            Notice(text: "Copy something and it will show up here")
        case .allowed:
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Clipboard").font(.ui(13, .semibold))
                    Spacer()
                    if clipboard.needsPastePermission {
                        Button("Copied. Allow Notchcoon to paste…") { openPrivacySettings("Privacy_Accessibility") }
                            .buttonStyle(PressStyle())
                            .font(.ui(11)).underline()
                            .help("Turn on Notchcoon in Privacy & Security > Accessibility")
                    }
                }
                .padding(.horizontal, 6)
                .frame(height: 22)
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(clipboard.history.items) { item in
                            Button { withAnimation(.smooth(duration: 0.25)) { clipboard.paste(item) } } label: {
                                ClipboardRow(item: item)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.leading, 12)
                                    .padding(.trailing, 36)
                                    .padding(.vertical, 8)
                                    .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
                                    .contentShape(.rect)
                            }
                            .buttonStyle(PressStyle())
                            .help("Paste")
                            .overlay(alignment: .trailing) {
                                IconButton("Delete", symbol: "xmark", size: 10) {
                                    withAnimation(.smooth(duration: 0.25)) { clipboard.remove(item) }
                                }
                                .padding(.trailing, 4)
                            }
                        }
                    }
                }
                .scrollIndicators(.never)
            }
        }
    }
}

private struct ClipboardRow: View {
    let item: ClipboardItem

    var body: some View {
        switch item.content {
        case .text(let text):
            Text(text.prefix(200).split(whereSeparator: \.isNewline).joined(separator: " "))
                .font(.ui(12))
                .lineLimit(1)
        case .image:
            HStack(spacing: 10) {
                if let thumbnail = item.thumbnail {
                    Image(decorative: thumbnail, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(width: sized(72), height: sized(48))
                        .clipShape(.rect(cornerRadius: 8, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Image").font(.ui(12))
                    Text(verbatim: "\(Int(item.pixelSize.width)) × \(Int(item.pixelSize.height))")
                        .font(.ui(10)).dimmed()
                }
            }
        }
    }
}

private struct ClockView: View {
    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 8) {
                Text(ClockText.date(context.date)).font(.ui(12, .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(.tint.opacity(0.22), in: .capsule)
                Text(ClockText.time(context.date)).font(.ui(36, .bold)).monospacedDigit()
                    .foregroundStyle(.tint)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxHeight: .infinity)
            .accessibilityElement(children: .combine)
        }
    }
}

/// In English like the rest of the app, but with the 12 or 24 hours chosen in System Settings.
nonisolated enum ClockText {
    static func date(_ date: Date, timeZone: TimeZone = .current) -> String {
        var style = Date.FormatStyle(locale: Locale(identifier: "en_GB"), timeZone: timeZone)
        style = style.weekday(.abbreviated).day().month(.abbreviated)
        return date.formatted(style)
    }

    static func time(_ date: Date, hourCycle: Locale.HourCycle = Locale.current.hourCycle, timeZone: TimeZone = .current) -> String {
        var locale = Locale.Components(identifier: "en_GB")
        locale.hourCycle = hourCycle
        let style = Date.FormatStyle(locale: Locale(components: locale), timeZone: timeZone)
        return date.formatted(style.hour(.defaultDigits(amPM: .omitted)).minute())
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
