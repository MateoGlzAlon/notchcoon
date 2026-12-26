import Foundation
import Testing
@testable import Notchy

struct NotchLayoutTests {
    let screen = CGRect(x: 0, y: 0, width: 1710, height: 1107)

    @Test func framesFollowTheNotch() throws {
        let layout = try #require(NotchLayout(
            screen: screen, topInset: 33.5,
            left: CGRect(x: 0, y: 1073.5, width: 762.5, height: 33.5),
            right: CGRect(x: 947.5, y: 1073.5, width: 762.5, height: 33.5)))
        #expect(layout.notch == CGRect(x: 762.5, y: 1073.5, width: 185, height: 33.5))
        #expect(layout.expanded.midX == layout.notch.midX)
        #expect(layout.expanded.maxY == screen.maxY)
        #expect(layout.expandedWithClipboard.maxY == screen.maxY)
        #expect(layout.expandedWithClipboard.contains(layout.expanded))
        #expect(NotchLayout.contains(CGPoint(x: 855, y: 1107), in: layout.notch))
        #expect(!NotchLayout.contains(CGPoint(x: 700, y: 1107), in: layout.notch))
    }

    @Test func screenWithoutNotch() {
        #expect(NotchLayout(screen: screen, topInset: 0, left: nil, right: nil) == nil)
    }
}

struct ClipboardHistoryTests {
    @Test func newestFirstWithoutDuplicates() {
        var history = ClipboardHistory()
        for text in ["a", "b", "a", "  \n"] { history.add(text) }
        #expect(history.items == ["a", "b"])
    }

    @Test func dropsTheOldest() {
        var history = ClipboardHistory()
        for number in 0...ClipboardHistory.limit { history.add("\(number)") }
        #expect(history.items.count == ClipboardHistory.limit)
        #expect(!history.items.contains("0"))
    }

    @Test func ignoresSecrets() {
        #expect(!ClipboardHistory.shouldStore(types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"]))
        #expect(ClipboardHistory.shouldStore(types: ["public.utf8-plain-text"]))
    }
}

struct ForecastTests {
    @Test func decodesOpenMeteo() throws {
        let json = """
            {"current":{"time":"2026-12-26T18:45","interval":900,"temperature_2m":8.5,"weather_code":1,"is_day":0},
             "daily":{"time":["2026-12-26"],"temperature_2m_max":[15.0],"temperature_2m_min":[1.2]}}
            """
        let forecast = try JSONDecoder().decode(Forecast.self, from: Data(json.utf8))
        #expect(forecast.current.temperature_2m == 8.5)
        #expect(forecast.summary.symbol == "cloud.moon.fill")
    }

    @Test func sendsRoundedCoordinates() {
        let url = Forecast.url(latitude: 40.416775, longitude: -3.703790).absoluteString
        #expect(url.contains("latitude=40.42&longitude=-3.70&"))
    }
}
