import AppKit
import CoreLocation
import Synchronization
import Testing
@testable import Notchcoon

struct NotchLayoutTests {
    let screen = CGRect(x: 0, y: 0, width: 1710, height: 1107)

    @Test func framesFollowTheNotch() throws {
        let layout = try #require(NotchLayout(
            screen: screen, topInset: 33.5,
            left: CGRect(x: 0, y: 1073.5, width: 762.5, height: 33.5),
            right: CGRect(x: 947.5, y: 1073.5, width: 762.5, height: 33.5)))
        #expect(layout.notch == CGRect(x: 762.5, y: 1073.5, width: 185, height: 33.5))
        #expect(layout.expanded.midX == layout.notch.midX)
        #expect(layout.closed(sideWidth: 0) == layout.notch)
        #expect(layout.closed(sideWidth: 100) == CGRect(x: 662.5, y: 1073.5, width: 385, height: 33.5))
        #expect(layout.expanded.maxY == screen.maxY)
        #expect(layout.expandedWithDrawer.maxY == screen.maxY)
        #expect(layout.expandedWithDrawer.contains(layout.expanded))
        #expect(NotchLayout.contains(CGPoint(x: 855, y: 1107), in: layout.notch))
        #expect(!NotchLayout.contains(CGPoint(x: 700, y: 1107), in: layout.notch))
    }

    @Test func screenWithoutNotch() {
        #expect(NotchLayout(screen: screen, topInset: 0, left: nil, right: nil) == nil)
    }
}

struct ClipboardHistoryTests {
    func png(width: Int) throws -> Data {
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: 10, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        return try #require(bitmap.representation(using: .png, properties: [:]))
    }

    /// Goes through a private pasteboard, never the user's.
    func item(_ values: [NSPasteboard.PasteboardType: Data]) -> ClipboardItem? {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.declareTypes(Array(values.keys), owner: nil)
        for (type, data) in values { pasteboard.setData(data, forType: type) }
        return ClipboardItem(pasteboard: pasteboard)
    }

    @Test func newestFirstWithoutDuplicates() throws {
        var history = ClipboardHistory()
        for text in ["a", "b", "a"] { history.add(try #require(ClipboardItem(text: text))) }
        #expect(history.items.map(\.content) == [.text("a"), .text("b")])
        #expect(ClipboardItem(text: "  \n") == nil)
    }

    @Test func removesOnlyTheChosenItem() throws {
        var history = ClipboardHistory()
        for text in ["a", "b", "c"] { history.add(try #require(ClipboardItem(text: text))) }
        history.remove(history.items[1])
        #expect(history.items.map(\.content) == [.text("c"), .text("a")])
        history.remove(history.items[0])
        history.remove(history.items[0])
        #expect(history.items.isEmpty)
    }

    @Test func dropsTheOldest() throws {
        var history = ClipboardHistory()
        for number in 0...history.limit { history.add(try #require(ClipboardItem(text: "\(number)"))) }
        #expect(history.items.count == history.limit)
        #expect(!history.items.contains { $0.content == .text("0") })
        history.limit = 1
        #expect(history.items.map(\.content) == [.text("20")])
    }

    @Test func imageSurvivesTheRoundTrip() throws {
        let data = try png(width: 20)
        let image = try #require(item([.png: data]))
        #expect(image.content == .image(data, .png))
        #expect(image.pixelSize == CGSize(width: 20, height: 10))
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        #expect(image.write(to: pasteboard))
        #expect(pasteboard.data(forType: .png) == data)
    }

    @Test func choosesBetweenTextAndImage() throws {
        let image = try png(width: 20), text = Data("hello".utf8)
        #expect(item([.png: image, .string: text])?.content == .text("hello"))
        #expect(item([.png: image, .string: text, .URL: Data("https://example.com".utf8)])?.content == .image(image, .png))
        #expect(item([.png: Data("broken".utf8)]) == nil)
        #expect(item([.png: image, .init("org.nspasteboard.ConcealedType"): Data()]) == nil)
    }

    @Test func oldImagesMakeRoomForNewOnes() throws {
        var history = ClipboardHistory()
        let old = try png(width: 20), new = try png(width: 30)
        history.add(try #require(ClipboardItem(image: old, type: .png)))
        history.add(try #require(ClipboardItem(text: "a")))
        history.add(try #require(ClipboardItem(image: new, type: .png)), maxBytes: new.count + 1)
        #expect(history.items.map(\.content) == [.image(new, .png), .text("a")])
        history.add(try #require(ClipboardItem(text: "long")), maxBytes: 4)
        #expect(history.items.map(\.content) == [.text("long")])
    }

    @Test func smallItemsSurviveWhenLargeOnesMakeRoom() throws {
        var history = ClipboardHistory()
        let old = String(repeating: "x", count: 1000), new = String(repeating: "y", count: 1000)
        for text in ["a", old, new] { history.add(try #require(ClipboardItem(text: text)), maxBytes: 1500) }
        #expect(history.items.map(\.content) == [.text(new), .text("a")])
    }

    @Test func ignoresTransientItems() {
        #expect(!ClipboardHistory.shouldStore(types: ["public.utf8-plain-text", "org.nspasteboard.TransientType"]))
        #expect(ClipboardHistory.shouldStore(types: ["public.utf8-plain-text"]))
    }

    @Test func passwordsStaySecret() throws {
        let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        let text = "https://example.com"
        let password = try #require(item([.string: Data(text.utf8), concealed: Data()]))
        #expect(password.isSecret && password.link == nil)
        var history = ClipboardHistory()
        history.add(password)
        #expect(history.items(matching: "example").isEmpty)
        // Copied again without the mark.
        history.add(try #require(ClipboardItem(text: text)))
        #expect(history.items.map(\.isSecret) == [true])
        #expect(history.items[0].link == nil)
        // Pasting gives the real text, still marked for other clipboard managers.
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        #expect(history.items[0].write(to: pasteboard))
        #expect(pasteboard.string(forType: .string) == text)
        #expect(pasteboard.types?.contains(concealed) == true)
    }
}
