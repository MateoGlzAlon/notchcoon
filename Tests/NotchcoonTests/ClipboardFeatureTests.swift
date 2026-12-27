import AppKit
import Testing
@testable import Notchcoon

struct ClipboardFeatureTests {
    func history(_ texts: String..., pinned: Set<String> = []) throws -> ClipboardHistory {
        var history = ClipboardHistory()
        for text in texts {
            history.add(try #require(ClipboardItem(text: text)))
            if pinned.contains(text) { history.togglePin(history.items.first { $0.content == .text(text) }!) }
        }
        return history
    }

    func texts(_ items: [ClipboardItem]) -> [String] {
        items.map { if case .text(let text) = $0.content { text } else { "image" } }
    }

    @Test func pinsComeFirstAndOutliveTheLimit() throws {
        var history = try history("a", "b", "c", "d", pinned: ["a", "b"])
        #expect(texts(history.items) == ["b", "a", "d", "c"])
        history.limit = 1
        #expect(texts(history.items) == ["b", "a", "d"])
        history.add(try #require(ClipboardItem(text: "e")))
        #expect(texts(history.items) == ["b", "a", "e"])
        // The one just unpinned is the one that stays.
        history.togglePin(history.items[1])
        #expect(texts(history.items) == ["b", "a"])
        #expect(history.items.map(\.isPinned) == [true, false])
        history.remove(history.items[0])
        #expect(texts(history.items) == ["a"])
    }

    @Test func copyingAgainKeepsThePin() throws {
        var history = try history("a", "b", "c", pinned: ["a", "b"])
        history.add(try #require(ClipboardItem(text: "a")))
        history.add(try #require(ClipboardItem(text: "c")))
        #expect(texts(history.items) == ["a", "b", "c"])
        #expect(history.items.map(\.isPinned) == [true, true, false])
    }

    @Test func pinsOutliveLargeItems() throws {
        let pin = String(repeating: "p", count: 1000), old = String(repeating: "x", count: 1000)
        let new = String(repeating: "y", count: 1000)
        var history = try history(pin, "a", old, pinned: [pin])
        // Even when the pins alone are over the maximum, the newest item stays.
        history.add(try #require(ClipboardItem(text: new)), maxBytes: 900)
        #expect(texts(history.items) == [pin, new, "a"])
    }

    @Test func passwordsLeaveAfterAWhile() throws {
        var history = try history("text")
        let password = try #require(ClipboardItem(text: "secret", isSecret: true))
        history.add(password)
        let end = password.copiedAt + ClipboardHistory.secretLifetime
        history.removeOldSecrets(at: end - 1)
        #expect(texts(history.items) == ["secret", "text"])
        // Pasting it does not give it more time, but pinning it does.
        history.add(history.items[0])
        history.togglePin(history.items[0])
        history.removeOldSecrets(at: end)
        #expect(texts(history.items) == ["secret", "text"])
        history.togglePin(history.items[0])
        history.removeOldSecrets(at: end)
        #expect(texts(history.items) == ["text"])
    }

    @Test func clearsAPastedPasswordButNothingCopiedLater() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let password = try #require(ClipboardItem(text: "secret", isSecret: true))
        #expect(password.write(to: pasteboard))
        await Clipboard.clear(pasteboard, after: .milliseconds(10))
        #expect(pasteboard.string(forType: .string) == nil)
        #expect(password.write(to: pasteboard))
        let clearing = Task { await Clipboard.clear(pasteboard, after: .milliseconds(200)) }
        try await Task.sleep(for: .milliseconds(50))
        #expect(try #require(ClipboardItem(text: "later")).write(to: pasteboard))
        await clearing.value
        #expect(pasteboard.string(forType: .string) == "later")
        // Quitting: nothing without a pasted password, and only while it is still there.
        Clipboard.clear(pasteboard, ifStillAt: nil)
        #expect(pasteboard.string(forType: .string) == "later")
        #expect(password.write(to: pasteboard))
        Clipboard.clear(pasteboard, ifStillAt: pasteboard.changeCount)
        #expect(pasteboard.string(forType: .string) == nil)
    }

    @Test func clearRemovesPins() throws {
        var history = try history("a", pinned: ["a"])
        history.clear()
        #expect(history.items.isEmpty)
    }

    @Test func searchIgnoresCaseAndAccents() throws {
        var history = try history("Café con leche", "tea", "CAFE", pinned: ["tea"])
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 10, pixelsHigh: 10, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let png = try #require(bitmap.representation(using: .png, properties: [:]))
        history.add(try #require(ClipboardItem(image: png, type: .png)))
        #expect(texts(history.items(matching: " cafe ")) == ["CAFE", "Café con leche"])
        #expect(texts(history.items(matching: "TÉA")) == ["tea"])
        #expect(history.items(matching: "image").isEmpty)
        #expect(texts(history.items(matching: "")) == ["tea", "image", "CAFE", "Café con leche"])
    }

    @Test func searchesOnlyTheStartOfHugeTexts() throws {
        let filler = String(repeating: "x", count: ClipboardHistory.searchedLength)
        let history = try history("start " + filler + " end")
        #expect(history.items(matching: "start").count == 1 && history.items(matching: "end").isEmpty)
    }

    @Test(arguments: [
        "https://example.com", "http://localhost:3000/a?b=c#d", " \nHTTPS://Example.com/path\n", "https://example.com/a%20b",
    ])
    func findsLinks(text: String) throws {
        let item = try #require(ClipboardItem(text: text))
        #expect(item.link?.absoluteString == text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    @Test(arguments: [
        "file:///etc/passwd", "javascript:alert(1)", "javascript://example.com/%0Aalert(1)", "notchcoon://example.com",
        "data:text/html,hi", "mailto:a@example.com", "example.com", "//example.com", "https:", "https://", "https:///path",
        "https:example.com", "http://?q", "http://:80", "see https://example.com", "https://example.com is nice",
        "https://a.com\nhttps://b.com", "https://a.com\tb", "https://a.com\u{A0}b", "https://a.com/\u{0}b", "<https://example.com>",
    ])
    func refusesOtherLinks(text: String) throws {
        #expect(try #require(ClipboardItem(text: text)).link == nil)
    }

    @Test func searchReportsEachChangeOnce() {
        let clipboard = Clipboard()
        var changes: [Bool] = []
        clipboard.onSearchChange = {
            #expect(clipboard.isSearching == $0)
            changes.append($0)
        }
        clipboard.endSearch()
        clipboard.startSearch()
        clipboard.startSearch()
        clipboard.query = "a"
        clipboard.endSearch()
        clipboard.endSearch()
        #expect(changes == [true, false])
        #expect(clipboard.query.isEmpty)
    }
}
