import AppKit
import SwiftUI
import Testing
@testable import Notchcoon

final class ShelfTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    private let shelf = Shelf()

    init() throws { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }

    deinit { try? FileManager.default.removeItem(at: folder) }

    private var names: [String] { shelf.items.map(\.lastPathComponent) }

    private func file(_ name: String) throws -> URL {
        let url = folder.appending(path: name)
        try Data(name.utf8).write(to: url)
        return url
    }

    @Test func newestFirstWithoutDuplicates() throws {
        let (a, b, c) = try (file("a"), file("b"), file("c"))
        shelf.add([a])
        shelf.add([b, c, b])
        #expect(names == ["b", "c", "a"])
        shelf.add([folder.appending(path: "x/../a")])
        #expect(names == ["a", "b", "c"])
    }

    @Test func sameFolderWithAndWithoutSlash() {
        shelf.add([URL(filePath: folder.path, directoryHint: .isDirectory), URL(filePath: folder.path, directoryHint: .notDirectory)])
        #expect(names == [folder.lastPathComponent])
    }

    @Test func onlyFiles() {
        shelf.add([URL(string: "https://example.com/a.pdf")!])
        #expect(shelf.items.isEmpty)
    }

    @Test func dropsTheOldestOverTheLimit() {
        for index in 0...Shelf.limit { shelf.add([folder.appending(path: "\(index)")]) }
        #expect(shelf.items.count == Shelf.limit)
        #expect(names.first == "\(Shelf.limit)")
        #expect(names.last == "1")
    }

    @Test func dropsMissingFiles() throws {
        let (a, b) = try (file("a"), file("b"))
        shelf.add([a, b])
        try FileManager.default.removeItem(at: a)
        shelf.removeMissing()
        #expect(names == ["b"])
    }

    @Test func neverTouchesTheFiles() throws {
        let (a, b) = try (file("a"), file("b"))
        shelf.add([a, b])
        shelf.remove(try #require(shelf.items.first))
        #expect(names == ["b"])
        shelf.clear()
        #expect(shelf.items.isEmpty)
        #expect(try String(contentsOf: a, encoding: .utf8) == "a")
        #expect(try String(contentsOf: b, encoding: .utf8) == "b")
    }

    @Test func dragsOnlyCopyAndAlwaysEnd() {
        let session = NSDraggingSession()
        #expect(shelf.draggingSession(session, sourceOperationMaskFor: .outsideApplication) == .copy)
        shelf.draggingSession(session, willBeginAt: .zero)
        #expect(shelf.isDragging)
        shelf.draggingSession(session, endedAt: .zero, operation: [])
        #expect(!shelf.isDragging)
    }

    /// The buttons lie over the view that takes the drags, which must not swallow their clicks.
    @Test func buttonsStayAboveTheDragHandle() throws {
        shelf.add([try file("a")])
        let view = NSHostingView(rootView: ShelfView(shelf: shelf).frame(width: 432, height: 154))
        view.frame = NSRect(x: 0, y: 0, width: 432, height: 154)
        let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.layoutSubtreeIfNeeded()

        func handles(in view: NSView) -> [DragHandleView] {
            view.subviews.flatMap { ($0 as? DragHandleView).map { [$0] } ?? handles(in: $0) }
        }
        let handle = try #require(handles(in: view).first)
        let tile = handle.convert(handle.bounds, to: nil)
        #expect(tile.width > 200)
        #expect(view.hitTest(NSPoint(x: tile.minX + 40, y: tile.midY)) is DragHandleView)
        for x in [tile.maxX - 16, tile.maxX - 40] {
            let hit = view.hitTest(NSPoint(x: x, y: tile.midY))
            #expect(hit != nil && !(hit is DragHandleView))
        }
    }
}
