import AppKit
import Observation
import SwiftUI

nonisolated struct HSB: Equatable {
    var hue: Double
    var saturation: Double
    var brightness: Double

    init(_ rgb: RGB) {
        let color = rgb.nsColor
        (hue, saturation, brightness) = (color.hueComponent, color.saturationComponent, color.brightnessComponent)
    }

    var rgb: RGB {
        RGB(NSColor(colorSpace: .sRGB, hue: hue, saturation: saturation, brightness: brightness, alpha: 1)) ?? RGB(0)
    }

    /// Color wheel: the angle is the hue, the distance to the center is the saturation.
    mutating func pick(_ point: CGPoint, diameter: CGFloat) {
        let x = point.x - diameter / 2, y = point.y - diameter / 2
        let turn = atan2(y, x) / (2 * .pi)
        hue = turn < 0 ? turn + 1 : turn
        saturation = min(hypot(x, y) / (diameter / 2), 1)
    }

    func position(diameter: CGFloat) -> CGPoint {
        let angle = hue * 2 * .pi, distance = saturation * diameter / 2
        return CGPoint(x: diameter / 2 + cos(angle) * distance, y: diameter / 2 + sin(angle) * distance)
    }
}

/// Which color of the style is being edited. One at a time, inside the settings window.
@Observable
final class ColorEditor {
    private(set) var openColor: WritableKeyPath<Style, RGB>?
    private var lastPick: HSB?

    func toggle(_ path: WritableKeyPath<Style, RGB>) {
        openColor = openColor == path ? nil : path
        lastPick = nil
    }

    /// Black and grays have no hue of their own, so the last one picked is kept while its color is still in use.
    func hsb(for rgb: RGB) -> HSB {
        if let lastPick, lastPick.rgb == rgb { lastPick } else { HSB(rgb) }
    }

    func picked(_ hsb: HSB) -> RGB {
        lastPick = hsb
        return hsb.rgb
    }
}

struct ColorRow: View {
    let title: String
    let path: WritableKeyPath<Style, RGB>
    let preferences: Preferences
    let editor: ColorEditor

    var body: some View {
        let isOpen = editor.openColor == path
        Button { withAnimation(.snappy(duration: 0.2)) { editor.toggle(path) } } label: {
            HStack {
                Text(title)
                Spacer()
                Capsule().fill(preferences.style[keyPath: path].color)
                    .strokeBorder(.primary.opacity(0.25))
                    .frame(width: 42, height: 20)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
        if isOpen { picker }
    }

    private var picker: some View {
        let hsb = editor.hsb(for: preferences.style[keyPath: path])
        return HStack(spacing: 20) {
            ColorWheel(hsb: hsb, onPick: apply)
            VStack(alignment: .leading, spacing: 8) {
                Text("Brightness").font(.caption).foregroundStyle(.secondary)
                BrightnessBar(hsb: hsb, onPick: apply)
                Text("Suggestions").font(.caption).foregroundStyle(.secondary).padding(.top, 4)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                    ForEach(Self.suggestions, id: \.name) { suggestion in
                        Button { apply(HSB(suggestion.rgb)) } label: {
                            Circle().fill(suggestion.rgb.color).strokeBorder(.primary.opacity(0.25))
                                .aspectRatio(1, contentMode: .fit)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(suggestion.name)
                        .help(suggestion.name)
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func apply(_ hsb: HSB) { preferences.style[keyPath: path] = editor.picked(hsb) }

    private static let suggestions: [(name: String, rgb: RGB)] = [
        ("White", RGB(0xFFFFFF)), ("Gray", RGB(0x8E8E93)), ("Black", RGB(0x000000)), ("Red", RGB(0xFF453A)),
        ("Orange", RGB(0xFF9F0A)), ("Yellow", RGB(0xFFD60A)), ("Green", RGB(0x30D158)), ("Mint", RGB(0x66D4CF)),
        ("Cyan", RGB(0x64D2FF)), ("Blue", RGB(0x0A84FF)), ("Indigo", RGB(0x5E5CE6)), ("Purple", RGB(0xBF5AF2)),
        ("Pink", RGB(0xFF375F)), ("Brown", RGB(0xAC8E68)),
    ]
}

private struct ColorWheel: View {
    let hsb: HSB
    let onPick: (HSB) -> Void
    private let diameter: CGFloat = 140

    var body: some View {
        Circle()
            .fill(AngularGradient(
                colors: stride(from: 0.0, through: 1, by: 1.0 / 12).map { Color(hue: $0, saturation: 1, brightness: 1) },
                center: .center))
            .overlay {
                Circle().fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center,
                                             startRadius: 0, endRadius: diameter / 2))
            }
            .overlay { Circle().fill(.black.opacity(1 - hsb.brightness)) }
            .overlay { Circle().strokeBorder(.primary.opacity(0.2)) }
            .overlay { Thumb(color: hsb.rgb.color).position(hsb.position(diameter: diameter)) }
            .frame(width: diameter, height: diameter)
            .contentShape(.circle)
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                var new = hsb
                new.pick(drag.location, diameter: diameter)
                // On black every hue looks the same, so picking one there would seem to do nothing.
                if new.brightness == 0 { new.brightness = 1 }
                onPick(new)
            })
            .accessibilityRepresentation {
                VStack {
                    slider("Hue", \.hue)
                    slider("Saturation", \.saturation)
                }
            }
    }

    private func slider(_ name: String, _ path: WritableKeyPath<HSB, Double>) -> some View {
        Slider(value: Binding { hsb[keyPath: path] } set: { value in
            var new = hsb
            new[keyPath: path] = value
            onPick(new)
        }, in: 0...1) { Text(name) }
    }
}

private struct BrightnessBar: View {
    let hsb: HSB
    let onPick: (HSB) -> Void

    var body: some View {
        GeometryReader { proxy in
            let travel = proxy.size.width - Thumb.size
            Capsule()
                .fill(LinearGradient(colors: [.black, Color(hue: hsb.hue, saturation: hsb.saturation, brightness: 1)],
                                     startPoint: .leading, endPoint: .trailing))
                .strokeBorder(.primary.opacity(0.2))
                .overlay {
                    Thumb(color: hsb.rgb.color)
                        .position(x: Thumb.size / 2 + hsb.brightness * travel, y: proxy.size.height / 2)
                }
                .contentShape(.capsule)
                .gesture(DragGesture(minimumDistance: 0).onChanged { set((($0.location.x - Thumb.size / 2) / travel)) })
        }
        .frame(height: Thumb.size)
        .accessibilityRepresentation {
            Slider(value: Binding { hsb.brightness } set: { set($0) }, in: 0...1) { Text("Brightness") }
        }
    }

    private func set(_ brightness: Double) {
        var new = hsb
        new.brightness = min(max(brightness, 0), 1)
        onPick(new)
    }
}

private struct Thumb: View {
    static let size: CGFloat = 18
    let color: Color

    var body: some View {
        Circle().fill(color).strokeBorder(.white, lineWidth: 2.5)
            .frame(width: Self.size, height: Self.size)
            .shadow(color: .black.opacity(0.5), radius: 2)
    }
}
