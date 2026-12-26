import SwiftUI

struct StyleSettings: View {
    @Bindable var preferences: Preferences

    var body: some View {
        Form {
            Section("Presets") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(Style.presets, id: \.name) { preset in
                        PresetButton(name: preset.name, style: preset.style, isSelected: preferences.style == preset.style) {
                            preferences.style = preset.style
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            Section("Background") {
                Picker("Material", selection: $preferences.style.material) {
                    Text("Glass").tag(Style.Material.glass)
                    Text("Clear glass").tag(Style.Material.clearGlass)
                    Text("Solid").tag(Style.Material.solid)
                }
                .pickerStyle(.segmented)
                if preferences.style.material != .solid {
                    LabeledContent("Color strength") {
                        Slider(value: $preferences.style.strength, in: 0...0.95).frame(width: 200)
                    }
                }
                Toggle("Colors from the album cover", isOn: $preferences.style.matchesCover)
                Group {
                    ColorPicker("Color", selection: color(\.background), supportsOpacity: false)
                    Toggle("Gradient", isOn: $preferences.style.usesGradient)
                    if preferences.style.usesGradient {
                        ColorPicker("Bottom color", selection: color(\.secondBackground), supportsOpacity: false)
                    }
                }
                .disabled(preferences.style.matchesCover)
            }
            Section("Text and accents") {
                Group {
                    ColorPicker("Text", selection: color(\.text), supportsOpacity: false)
                    ColorPicker("Accent", selection: color(\.accent), supportsOpacity: false)
                }
                .disabled(preferences.style.matchesCover)
                Picker("Font", selection: $preferences.style.typeface) {
                    Text("Standard").tag(Style.Typeface.standard)
                    Text("Rounded").tag(Style.Typeface.rounded)
                    Text("Serif").tag(Style.Typeface.serif)
                    Text("Monospaced").tag(Style.Typeface.monospaced)
                }
            }
            Section("Shape") {
                Picker("Size", selection: $preferences.size) {
                    Text("Small").tag(Preferences.Size.small)
                    Text("Medium").tag(Preferences.Size.medium)
                    Text("Large").tag(Preferences.Size.large)
                }
                .pickerStyle(.segmented)
                LabeledContent("Corners") {
                    Slider(value: $preferences.style.cornerRadius, in: 0...44).frame(width: 200)
                }
                Toggle("Border", isOn: $preferences.style.hasBorder)
                Toggle("Round album cover", isOn: $preferences.style.hasRoundCover)
                Toggle("Blend into the notch", isOn: $preferences.style.blendsIntoNotch)
            }
        }
        .formStyle(.grouped)
    }

    private func color(_ path: WritableKeyPath<Style, RGB>) -> Binding<Color> {
        Binding {
            preferences.style[keyPath: path].color
        } set: { new in
            if let rgb = RGB(NSColor(new)) { preferences.style[keyPath: path] = rgb }
        }
    }
}

private struct PresetButton: View {
    let name: String
    let style: Style
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(style.fill)
                    .background(.gray.opacity(0.5), in: .rect(cornerRadius: 10, style: .continuous))
                    .overlay {
                        HStack(spacing: 5) {
                            Text("Aa").font(.system(size: 14, weight: .semibold, design: style.typeface.design))
                                .foregroundStyle(style.text.color)
                            Circle().fill(style.accent.color).frame(width: 9, height: 9)
                        }
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isSelected ? Color.accentColor : .primary.opacity(0.15), lineWidth: isSelected ? 3 : 1)
                    }
                    .frame(height: 46)
                Text(name).font(.caption)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name) preset")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
