import AppKit
import SwiftUI

struct ShelfView: View {
    let shelf: Shelf

    var body: some View {
        Group {
            if shelf.items.isEmpty {
                Notice(text: "Drag files onto the notch to keep them here")
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 12) {
                        Text("Files").font(.ui(13, .semibold))
                        Spacer()
                        if shelf.items.count > 1 {
                            Label("Drag all", systemImage: "square.stack.3d.up")
                                .font(.ui(11))
                                .frame(maxHeight: .infinity)
                                .overlay { DragHandle(shelf: shelf, urls: shelf.items, help: "Drag every file at once") }
                                .accessibilityHidden(true)
                        }
                        Button("Clear") { withAnimation(.smooth(duration: 0.25)) { shelf.clear() } }
                            .buttonStyle(PressStyle())
                            .font(.ui(11))
                            .help("Empty the shelf. The files stay where they are")
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 22)
                    ScrollView {
                        LazyVGrid(columns: [GridItem(spacing: 4), GridItem()], spacing: 4) {
                            ForEach(shelf.items, id: \.self) { ShelfTile(shelf: shelf, url: $0) }
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
        }
        .onAppear(perform: shelf.removeMissing)
    }
}

private struct ShelfTile: View {
    let shelf: Shelf
    let url: URL

    var body: some View {
        let name = FileManager.default.displayName(atPath: url.path)
        HStack(spacing: 8) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: sized(28), height: sized(28))
            Text(name).font(.ui(11)).lineLimit(1).truncationMode(.middle)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 8)
        .padding(.trailing, 54)
        .padding(.vertical, 6)
        .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
        .overlay { DragHandle(shelf: shelf, urls: [url], help: name, onClick: open) }
        .accessibilityRepresentation { Button(name, action: open) }
        .overlay(alignment: .trailing) {
            HStack(spacing: 0) {
                // Not a context menu: it would reach outside the panel, which closes when the pointer leaves.
                IconButton("Show in Finder", symbol: "magnifyingglass", size: 10, area: 24) {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
                IconButton("Remove from the shelf", symbol: "xmark", size: 10, area: 24) {
                    withAnimation(.smooth(duration: 0.25)) { shelf.remove(url) }
                }
            }
            .padding(.trailing, 4)
        }
    }

    private func open() { NSWorkspace.shared.open(url) }
}

/// SwiftUI's `onDrag` can neither forbid moving the file nor tell when the drag ends.
private struct DragHandle: NSViewRepresentable {
    let shelf: Shelf
    let urls: [URL]
    let help: String
    var onClick: () -> Void = {}

    func makeNSView(context: Context) -> DragHandleView { DragHandleView() }

    func updateNSView(_ view: DragHandleView, context: Context) {
        view.onDrag = { [shelf, urls] in shelf.drag(urls, from: $0, with: $1) }
        view.onClick = onClick
        view.toolTip = help
    }
}

final class DragHandleView: NSView {
    var onDrag: (NSView, NSEvent) -> Void = { _, _ in }
    var onClick: () -> Void = {}
    /// The press that can still become a click or a drag.
    private var press: NSEvent?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) { press = event }

    override func mouseDragged(with event: NSEvent) {
        guard let start = press,
              hypot(event.locationInWindow.x - start.locationInWindow.x,
                    event.locationInWindow.y - start.locationInWindow.y) > 4 else { return }
        press = nil
        onDrag(self, start)
    }

    override func mouseUp(with event: NSEvent) {
        if press != nil { onClick() }
        press = nil
    }
}
