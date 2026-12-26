import AppKit
import ImageIO
import SwiftUI

nonisolated struct RGB: Codable, Equatable, Hashable {
    var red: Double
    var green: Double
    var blue: Double

    init(_ hex: UInt32) {
        red = Double(hex >> 16 & 0xFF) / 255
        green = Double(hex >> 8 & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    init?(_ color: NSColor) {
        guard let color = color.usingColorSpace(.sRGB) else { return nil }
        red = color.redComponent
        green = color.greenComponent
        blue = color.blueComponent
    }

    init?(averageOf imageData: Data) {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              // Thumbnail first: scaling a big image straight to one pixel skips most of it.
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 16,
              ] as CFDictionary),
              let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        // The context owns the pixel, so it has to outlive the read.
        let hex: UInt32? = withExtendedLifetime(context) {
            guard let pixel = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
            return UInt32(pixel[0]) << 16 | UInt32(pixel[1]) << 8 | UInt32(pixel[2])
        }
        guard let hex else { return nil }
        self.init(hex)
    }

    var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1) }
    var color: Color { Color(.sRGB, red: red, green: green, blue: blue) }
    var isLight: Bool { 0.299 * red + 0.587 * green + 0.114 * blue > 0.5 }

    /// Contrast ratio as defined by WCAG, from 1 to 21. Text needs 4.5, symbols 3.
    func contrast(with other: RGB) -> Double {
        let (a, b) = (luminance, other.luminance)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private var luminance: Double {
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    func mixed(with other: RGB, amount: Double) -> RGB {
        var mix = self
        mix.red += (other.red - red) * amount
        mix.green += (other.green - green) * amount
        mix.blue += (other.blue - blue) * amount
        return mix
    }

    /// The same hue with another strength. Grays stay gray.
    func adjusted(saturation: Double, brightness: Double) -> RGB {
        let color = nsColor
        return RGB(NSColor(colorSpace: .sRGB, hue: color.hueComponent,
                           saturation: min(color.saturationComponent * saturation, 1), brightness: brightness, alpha: 1)) ?? self
    }
}

/// Everything about how the open panel looks. The closed notch stays black, to match the camera housing.
nonisolated struct Style: Codable, Equatable {
    enum Material: String, Codable, CaseIterable { case glass, clearGlass, solid }
    enum Typeface: String, Codable, CaseIterable {
        case standard, rounded, serif, monospaced

        var design: Font.Design {
            switch self {
            case .standard: .default
            case .rounded: .rounded
            case .serif: .serif
            case .monospaced: .monospaced
            }
        }
    }

    static let dimmedOpacity = 0.8

    var material = Material.glass
    var background = RGB(0x000000)
    /// Bottom color of the gradient.
    var secondBackground = RGB(0x000000)
    var usesGradient = false
    /// How much the background color covers the glass.
    var strength = 0.35
    var text = RGB(0xFFFFFF)
    var accent = RGB(0xFFFFFF)
    var matchesCover = false
    var typeface = Typeface.standard
    var cornerRadius = 30.0
    var hasBorder = false
    var hasRoundCover = false
    var blendsIntoNotch = true

    /// The colors to draw with: the album cover's when that option is on and a cover is known.
    func resolved(cover: RGB?) -> Style {
        guard matchesCover, let cover else { return self }
        var style = self
        style.background = cover.adjusted(saturation: 1.3, brightness: 0.36)
        style.secondBackground = cover.adjusted(saturation: 1.3, brightness: 0.15)
        style.usesGradient = true
        style.accent = cover.adjusted(saturation: 1.5, brightness: 1).mixed(with: RGB(0xFFFFFF), amount: 0.4)
        style.text = RGB(0xFFFFFF)
        return style
    }

    var fill: LinearGradient {
        let opacity = material == .solid ? 1 : strength
        return LinearGradient(
            colors: [background.color.opacity(opacity), (usesGradient ? secondBackground : background).color.opacity(opacity)],
            startPoint: .top, endPoint: .bottom)
    }

    var glass: Glass {
        switch material {
        case .glass: .regular
        case .clearGlass: .clear
        case .solid: .identity
        }
    }

    static let presets: [(name: String, style: Style)] = [
        ("Glass", Style()),
        ("Crystal", Style(material: .clearGlass, strength: 0.12)),
        ("Midnight", Style(material: .solid, background: RGB(0x23285A), secondBackground: RGB(0x0B0C1A), usesGradient: true,
                           accent: RGB(0x9D90FF))),
        ("Raccoon", Style(material: .solid, background: RGB(0x5A6178), secondBackground: RGB(0x23263A), usesGradient: true,
                          accent: RGB(0xB9AEFF), typeface: .rounded)),
        ("Sunset", Style(material: .solid, background: RGB(0xA83628), secondBackground: RGB(0x6A1FA8), usesGradient: true,
                         accent: RGB(0xFFE08A), typeface: .rounded)),
        ("Forest", Style(background: RGB(0x0F5132), strength: 0.6, accent: RGB(0x8CE99A))),
        ("Paper", Style(material: .solid, background: RGB(0xF5F1E8), text: RGB(0x2B2A33), accent: RGB(0xD9482B),
                        typeface: .serif, blendsIntoNotch: false)),
        ("Terminal", Style(material: .solid, background: RGB(0x050805), text: RGB(0x7CFF9B), accent: RGB(0x7CFF9B),
                           typeface: .monospaced, cornerRadius: 12, hasBorder: true)),
    ]
}

nonisolated extension Style {
    /// Options added after the style was saved get their default, instead of losing the whole style.
    init?(saved data: Data) {
        guard let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let defaults = try? JSONSerialization.jsonObject(with: JSONEncoder().encode(Style())) as? [String: Any],
              let merged = try? JSONSerialization.data(withJSONObject: defaults.merging(saved) { $1 }),
              let style = try? JSONDecoder().decode(Style.self, from: merged) else { return nil }
        self = style
    }
}

extension View {
    /// Background, border and text color of one card of the open panel.
    func card(_ style: Style, in shape: some InsettableShape, showsBorder: Bool = true) -> some View {
        foregroundStyle(style.text.color)
            .tint(style.accent.color)
            .environment(\.colorScheme, style.text.isLight ? .dark : .light)
            .background(style.fill, in: shape)
            .overlay {
                if style.hasBorder { shape.strokeBorder(style.accent.color.opacity(showsBorder ? 0.7 : 0), lineWidth: 1.5).allowsHitTesting(false) }
            }
            .glassEffect(style.glass, in: shape)
    }
}
