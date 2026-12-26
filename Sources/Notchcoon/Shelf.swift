import AppKit
import Observation

/// Files kept at hand, only as references in memory: the originals are never moved, changed or deleted.
/// It is also the source of the drags out of it, because it outlives the views they start from.
@Observable
final class Shelf: NSObject, NSDraggingSource {
    static let limit = 50
    /// Newest first, with standardized paths.
    private(set) var items: [URL] = []
    /// True from the start until the end of a drag out of the shelf, wherever it is dropped.
    private(set) var isDragging = false

    func add(_ urls: [URL]) {
        // Rebuilt from the path, because the same folder can come with and without a final slash.
        let new = urls.filter(\.isFileURL).map { URL(filePath: $0.standardizedFileURL.path) }
        var seen: Set<String> = []
        items = Array((new + items).filter { seen.insert($0.path).inserted }.prefix(Self.limit))
    }

    func remove(_ url: URL) { items.removeAll { $0 == url } }

    func clear() { items = [] }

    func removeMissing() {
        let existing = items.filter(Self.exists)
        if existing != items { items = existing }
    }

    func drag(_ urls: [URL], from view: NSView, with event: NSEvent) {
        let pointer = view.convert(event.locationInWindow, from: nil)
        let dragged = urls.filter(Self.exists).map { url in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            item.setDraggingFrame(NSRect(x: pointer.x - 24, y: pointer.y - 24, width: 48, height: 48),
                                  contents: NSWorkspace.shared.icon(forFile: url.path))
            return item
        }
        // AppKit raises an exception without items.
        guard !dragged.isEmpty else { return removeMissing() }
        view.beginDraggingSession(with: dragged, event: event, source: self).draggingFormation = .pile
    }

    /// Only copies, so Finder never moves the original.
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }

    /// Holding Command would otherwise ask for a move, and the drop would be refused.
    func ignoreModifierKeys(for session: NSDraggingSession) -> Bool { true }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) { isDragging = true }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        isDragging = false
        // Not before: it could remove the view the drag comes from, which would cancel it.
        removeMissing()
    }

    private static func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }
}
