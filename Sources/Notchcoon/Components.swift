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
struct Notice: View {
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
