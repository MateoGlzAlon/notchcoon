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
            let items = clipboard.history.items(matching: clipboard.query)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    if clipboard.isSearching {
                        SearchField(clipboard: clipboard)
                    } else {
                        Text("Clipboard").font(.ui(13, .semibold))
                        Spacer()
                        if clipboard.needsPastePermission {
                            Button("Copied. Allow Notchcoon to paste…") { openPrivacySettings("Privacy_Accessibility") }
                                .buttonStyle(PressStyle())
                                .font(.ui(11)).underline()
                                .help("Turn on Notchcoon in Privacy & Security > Accessibility")
                        }
                        IconButton("Search", symbol: "magnifyingglass", area: 22, action: clipboard.startSearch)
                    }
                }
                .padding(.horizontal, 6)
                .frame(height: 22)
                if items.isEmpty {
                    Notice(text: "Nothing you copied matches your search")
                } else {
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(items, content: row)
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
        }
    }

    private func row(_ item: ClipboardItem) -> some View {
        Button { withAnimation(.smooth(duration: 0.25)) { clipboard.paste(item) } } label: {
            ClipboardRow(item: item)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 12)
                // Room for the buttons on top, 28 pt each.
                .padding(.trailing, item.link == nil ? 64 : 92)
                .padding(.vertical, 8)
                .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .help("Paste")
        .overlay(alignment: .trailing) {
            HStack(spacing: 0) {
                if let link = item.link {
                    IconButton("Open link", symbol: "arrow.up.right", size: 10) {
                        // Gives the keyboard back before the browser comes forward.
                        clipboard.endSearch()
                        NSWorkspace.shared.open(link)
                    }
                }
                IconButton(item.isPinned ? "Unpin" : "Pin", symbol: item.isPinned ? "pin.fill" : "pin", size: 10) {
                    withAnimation(.smooth(duration: 0.25)) { clipboard.togglePin(item) }
                }
                IconButton("Delete", symbol: "xmark", size: 10) {
                    withAnimation(.smooth(duration: 0.25)) { clipboard.remove(item) }
                }
            }
            .padding(.trailing, 4)
        }
    }
}

private struct SearchField: View {
    @Bindable var clipboard: Clipboard
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("Search", text: $clipboard.query,
                  prompt: Text("Search what you copied").foregroundStyle(.foreground.opacity(Style.dimmedOpacity)))
            .textFieldStyle(.plain)
            .font(.ui(12))
            .focused($isFocused)
            .onAppear { isFocused = true }
            .onExitCommand(perform: clipboard.endSearch)
            // Also gone when the last item is deleted or the drawer closes: the keyboard must go back then too.
            .onDisappear(perform: clipboard.endSearch)
        IconButton("End search", symbol: "xmark", size: 10, area: 22, action: clipboard.endSearch)
    }
}

private struct ClipboardRow: View {
    let item: ClipboardItem

    var body: some View {
        switch item.content {
        case .text where item.isSecret:
            // Always as many, so not even the length shows.
            Text(verbatim: "**********").font(.ui(12)).accessibilityLabel("Password")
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
