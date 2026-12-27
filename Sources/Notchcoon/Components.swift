import AppKit
import SwiftUI

/// Scales a length with the size chosen in the settings.
func sized(_ value: CGFloat) -> CGFloat { value * Preferences.shared.size.scale }

extension Font {
    static func ui(_ size: CGFloat, _ weight: Weight = .regular) -> Font {
        .system(size: sized(size), weight: weight, design: Preferences.shared.style.typeface.design)
    }
}

extension View {
    /// Less important text. The system's `.secondary` is too faint on a colored background.
    /// The whole view and not its color, which turned white on light backgrounds.
    func dimmed() -> some View { opacity(Style.dimmedOpacity) }
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// A big button that fills the width it is given.
struct TileButton: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    init(_ title: String, isOn: Bool = false, action: @escaping () -> Void) {
        (self.title, self.isOn, self.action) = (title, isOn, action)
    }

    var body: some View {
        Button(action: action) {
            Text(title).font(.ui(13, isOn ? .bold : .medium)).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.foreground))
                .frame(maxWidth: .infinity).padding(.vertical, sized(12))
                .background(isOn ? AnyShapeStyle(.tint.opacity(0.25)) : AnyShapeStyle(.foreground.opacity(0.1)), in: .rect(cornerRadius: 14, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct IconButton: View {
    let label: String
    let symbol: String
    let size: CGFloat
    let area: CGFloat
    /// What it opens is on screen.
    let isOn: Bool
    let action: () -> Void
    // Not `@State`: its macro does not come with the command line tools.
    private let hovered = State(initialValue: false)

    init(_ label: String, symbol: String, size: CGFloat = 12, area: CGFloat = 28, isOn: Bool = false, action: @escaping () -> Void) {
        (self.label, self.symbol, self.size, self.area, self.isOn, self.action) = (label, symbol, size, area, isOn, action)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .frame(width: area, height: area)
                .background(.foreground.opacity(isOn ? 0.18 : hovered.wrappedValue ? 0.1 : 0), in: .rect(cornerRadius: 8, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .onHover { hovered.wrappedValue = $0 }
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .help(label)
    }
}

/// Quitting loses the clipboard history and the timer, so a single click next to the settings is not enough.
struct QuitButton: View {
    // Not `@State`: its macro does not come with the command line tools.
    private let asking = State(initialValue: false)

    var body: some View {
        if asking.wrappedValue {
            Button { NSApp.terminate(nil) } label: {
                Text("Quit?").font(.system(size: 10, weight: .bold)).fixedSize().frame(width: 28, height: 28).contentShape(.rect)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Click again to quit Notchcoon")
            .help("Click again to quit Notchcoon")
            .task {
                try? await Task.sleep(for: .seconds(3))
                asking.wrappedValue = false
            }
        } else {
            IconButton("Quit Notchcoon", symbol: "power") { asking.wrappedValue = true }
        }
    }
}

extension View {
    /// The big digits of the timer, filling the card.
    func timeDisplay() -> some View {
        font(.ui(64, .bold)).monospacedDigit().foregroundStyle(.tint).lineLimit(1).minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
    }
}

extension View {
    /// In the color of the text: while the panel has the keyboard, macOS would write them in the accent color, too faint on some styles.
    func capsuleButtons() -> some View { buttonStyle(.bordered).buttonBorderShape(.capsule).tint(.primary) }
}

/// Message plus the one action that fixes it.
struct Notice: View {
    let text: String
    var action: (label: String, run: () -> Void)?

    var body: some View {
        VStack(spacing: 8) {
            Text(text).font(.ui(11)).dimmed().multilineTextAlignment(.center)
            if let action { Button(action.label, action: action.run).capsuleButtons() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

func openPrivacySettings(_ pane: String) {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")!)
}

struct Artwork: View {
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
