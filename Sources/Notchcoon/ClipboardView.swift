import AppKit
import SwiftUI

struct ClipboardView: View {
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
