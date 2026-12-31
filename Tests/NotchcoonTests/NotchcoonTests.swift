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

    @Test func theNoticeHangsFromTheNotch() throws {
        let layout = try #require(NotchLayout(
            screen: screen, topInset: 33.5,
            left: CGRect(x: 0, y: 1073.5, width: 762.5, height: 33.5),
            right: CGRect(x: 947.5, y: 1073.5, width: 762.5, height: 33.5), scale: Preferences.Size.small.scale))
        let notice = layout.closed(sideWidth: 0, showsNotice: true)
        #expect(notice.maxY == screen.maxY && notice.midX == layout.notch.midX)
        #expect(notice.minY == layout.notch.minY - layout.noticeHeight && notice.contains(layout.notch))
        // The same over a song, and inside even the smallest panel.
        #expect(layout.closed(sideWidth: NotchLayout.nowPlayingWidth, showsNotice: true) == notice)
        #expect(layout.expanded.contains(notice) && notice.width == layout.expanded.width)
        // Light on the sides and below, and nothing above the screen.
        #expect(layout.noticeGlow == CGRect(x: notice.minX - 40, y: notice.minY - 40, width: notice.width + 80, height: notice.height + 40))
    }

    @Test func theOutlineOfTheNoticeStandsOut() {
        // From the black of the notice and from the lightest wallpaper.
        for background in [RGB(0), RGB(0xFFFFFF)] { #expect(MeetingNotice.color.contrast(with: background) >= 3) }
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

struct PreferencesTests {
    @Test func choicesAreRemembered() throws {
        let suite = "notchcoon-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = Preferences(defaults: defaults)
        #expect(first.size == .medium && first.showsMusic && first.savesClipboard && first.historyLimit == 20)
        var sizeChanges = 0
        first.onSizeChange = { sizeChanges += 1 }
        first.size = .large
        first.style = try #require(Style.presets.last).style
        #expect(first.isWide)
        first.showsWeather = false
        #expect(!first.isWide)
        first.showsClock = false
        first.showsNowPlaying = false
        first.showsMusic = false
        first.savesClipboard = false
        first.showsTimer = false
        first.showsKeepAwake = false
        first.showsShelf = false
        first.showsMetrics = false
        first.showsTodos = false
        first.showsCoonie = false
        first.showsMeetings = false
        var soundChanges = 0
        first.onMeetingSoundChange = { soundChanges += 1 }
        first.showsMeetingNotice = false
        first.playsMeetingSound = false
        first.showsQuietNotice = false
        #expect(soundChanges == 1)
        var connectionChanges = 0
        first.onCalendarsChange = { connectionChanges += 1 }
        first.onPlayersChange = { connectionChanges += 1 }
        first.hiddenCalendars = ["work"]
        first.ignoredPlayers = [.music]
        #expect(connectionChanges == 2)
        var shortcutChanges = 0
        first.onShortcutChange = { shortcutChanges += 1 }
        first.shortcut = .off
        #expect(shortcutChanges == 1)
        #expect(first.weatherSite == .yr)
        first.weatherSite = .windy
        var placeChanges = 0
        first.onPlaceChange = { placeChanges += 1 }
        first.weatherPlace = Place(name: "Toledo", detail: "Spain", latitude: 39.86, longitude: -4.02)
        #expect(placeChanges == 1)
        first.historyLimit = 50
        #expect(first.hasChanges && first.saved.historyLimit == 20)
        #expect(!Preferences(defaults: defaults).hasChanges && Preferences(defaults: defaults).size == .medium)
        first.save()
        #expect(!first.hasChanges)
        let second = Preferences(defaults: defaults)
        // Every setting was changed above, so one that is not saved or read back shows up here.
        #expect(second.saved == first.saved)
        second.weatherPlace = nil
        second.save()
        #expect(Preferences(defaults: defaults).weatherPlace == nil)
        // The size, and one column less.
        #expect(sizeChanges == 2)
    }

    /// Both notices had one switch, saved as `showsMeetingNotice`.
    @Test(arguments: [(nil, nil, true, true), (false, nil, false, false), (true, nil, true, true), (false, true, false, true), (true, false, true, false)]
        as [(Bool?, Bool?, Bool, Bool)])
    func theOldSwitchTurnsOffBothNotices(big: Bool?, small: Bool?, showsBig: Bool, showsSmall: Bool) throws {
        let suite = "notchcoon-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        if let big { defaults.set(big, forKey: "showsMeetingNotice") }
        if let small { defaults.set(small, forKey: "showsQuietNotice") }
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.showsMeetingNotice == showsBig && preferences.showsQuietNotice == showsSmall)
        #expect(preferences.playsMeetingSound && !preferences.hasChanges)
    }

    @Test func discardGoesBackToWhatWasSaved() throws {
        let suite = "notchcoon-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        preferences.showsMusic = false
        preferences.save()
        preferences.showsMusic = true
        preferences.style.cornerRadius = 5
        preferences.size = .small
        preferences.discard()
        #expect(!preferences.hasChanges && !preferences.showsMusic)
        #expect(preferences.style == Style() && preferences.size == .medium)
    }

    @Test(arguments: Preferences.Size.allCases) func everySizeFitsAroundTheNotch(size: Preferences.Size) throws {
        // The notch is wider with more space on the display.
        for notch in [185.0, 208] {
            let side = (1710 - notch) / 2
            let layout = try #require(NotchLayout(
                screen: CGRect(x: 0, y: 0, width: 1710, height: 1107), topInset: 33.5,
                left: CGRect(x: 0, y: 1073.5, width: side, height: 33.5),
                right: CGRect(x: side + notch, y: 1073.5, width: side, height: 33.5), scale: size.scale))
            // Room for four 28 pt buttons, their margins and Coonie on each side of the notch.
            #expect((layout.expanded.width - layout.notch.width) / 2 > 168)
        }
    }
}

struct StyleTests {
    @Test func unreadableSavedStyleFallsBackToTheDefault() throws {
        let suite = "notchcoon-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Data("nonsense".utf8), forKey: "style")
        #expect(Preferences(defaults: defaults).style == Style())
    }

    @Test func styleSavedBeforeAnOptionExistedKeepsTheRest() throws {
        let style = Style(material: .solid, accent: RGB(0xFF0000), cornerRadius: 12, blendsIntoNotch: false)
        var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(style)) as? [String: Any])
        json["blendsIntoNotch"] = nil
        var expected = style
        expected.blendsIntoNotch = true
        #expect(Style(saved: try JSONSerialization.data(withJSONObject: json)) == expected)
    }

    @Test func coverColorsApplyOnlyWhenAsked() {
        let red = RGB(0xC02020)
        var style = Style()
        #expect(style.resolved(cover: red) == style)
        style.matchesCover = true
        #expect(style.resolved(cover: nil) == style)
        let resolved = style.resolved(cover: red)
        #expect(resolved.background.red > resolved.background.blue)
        #expect(!resolved.background.isLight && resolved.text.isLight)
    }

    @Test func averagesTheCover() throws {
        let image = NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
            NSColor(srgbRed: 1, green: 0, blue: 0, alpha: 1).setFill()
            rect.fill()
            return true
        }
        let data = try #require(image.tiffRepresentation)
        let average = try #require(RGB(averageOf: data))
        #expect(average.red > 0.85 && average.green < 0.25 && average.blue < 0.25)
        #expect(RGB(averageOf: Data("broken".utf8)) == nil)
    }

    /// Glass shows whatever is behind it, so only its own color is checked.
    @Test(arguments: Style.presets.map(\.style) + [0xFFFF00, 0x00FF00, 0xFFFFFF, 0x4060C0].map {
        Style(material: .solid, matchesCover: true).resolved(cover: RGB($0))
    }) func everythingIsReadable(style: Style) {
        for background in [style.background, style.usesGradient ? style.secondBackground : style.background] {
            let dimmed = background.mixed(with: style.text, amount: Style.dimmedOpacity)
            #expect(style.text.contrast(with: background) >= 4.5)
            #expect(dimmed.contrast(with: background) >= 4.5)
            #expect(style.accent.contrast(with: background) >= 3)
        }
    }
}

struct ColorEditorTests {
    @Test(arguments: [0xFF0000, 0x30D158, 0x5E5CE6, 0xFFFFFF, 0x808080] as [UInt32])
    func wheelPositionLeadsBackToTheColor(hex: UInt32) {
        let original = HSB(RGB(hex))
        var picked = original
        picked.pick(original.position(diameter: 140), diameter: 140)
        #expect(abs(picked.saturation - original.saturation) < 0.001)
        let a = picked.rgb, b = RGB(hex)
        #expect(abs(a.red - b.red) < 0.01 && abs(a.green - b.green) < 0.01 && abs(a.blue - b.blue) < 0.01)
    }

    @Test func outsideTheWheelIsFullSaturation() {
        var hsb = HSB(RGB(0xFFFFFF))
        hsb.pick(CGPoint(x: 500, y: 70), diameter: 140)
        #expect(hsb.saturation == 1 && hsb.hue == 0)
    }

    @Test func hueSurvivesGoingThroughBlack() {
        let editor = ColorEditor()
        var hsb = HSB(RGB(0x0000FF))
        hsb.brightness = 0
        let black = editor.picked(hsb)
        #expect(black == RGB(0x000000))
        #expect(editor.hsb(for: black).hue == hsb.hue)
        #expect(editor.hsb(for: RGB(0xFF0000)).hue != hsb.hue)
    }
}

struct ClockTests {
    @Test func followsTheChosenHours() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Madrid"))
        let evening = Date(timeIntervalSince1970: 1_798_311_900)  // 2026-12-26 20:05 in Madrid
        #expect(ClockText.time(evening, hourCycle: .zeroToTwentyThree, timeZone: zone) == "20:05")
        #expect(ClockText.time(evening, hourCycle: .oneToTwelve, timeZone: zone) == "8:05\u{202F}pm")
        #expect(ClockText.time(evening, amPM: .omitted, hourCycle: .oneToTwelve, timeZone: zone) == "8:05")
        #expect(ClockText.date(evening, timeZone: zone) == "Sat 26 Dec")
        #expect(ClockText.time(evening - 11 * 3600, hourCycle: .zeroToTwentyThree, timeZone: zone) == "09:05")
    }
}

struct OldIdentifierTests {
    @Test func movesTheOldSettingsOnce() throws {
        let suite = "notchcoon-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("large", forKey: "size")
        defaults.moveIn(["size": "small", "historyLimit": 50, "loginItemWasSetUp": true])
        #expect(defaults.string(forKey: "size") == "large")
        #expect(defaults.integer(forKey: "historyLimit") == 50)
        #expect(defaults.object(forKey: "loginItemWasSetUp") == nil)
        // Removed later, it must not come back.
        defaults.removeObject(forKey: "historyLimit")
        defaults.moveIn(["historyLimit": 50])
        #expect(defaults.object(forKey: "historyLimit") == nil)
    }
}

struct LoginItemTests {
    @Test func isTurnedOnOnlyOnce() throws {
        let suite = "notchcoon-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var attempts = 0
        for works in [false, true, true] {
            LoginItem.turnOnAtFirstLaunch(defaults: defaults) {
                attempts += 1
                return works
            }
        }
        // Retried after the failure, and never again after it worked.
        #expect(attempts == 2)
    }
}

struct PlaceTests {
    @Test func decodesTheSearch() throws {
        let found = try Place.decode(Data("""
            {"results":[{"id":1,"name":"Toledo","latitude":39.8581,"longitude":-4.02263,"country":"Spain","admin1":"Castille-La Mancha"},
                        {"id":2,"name":"Monaco","latitude":43.7,"longitude":7.4}]}
            """.utf8))
        #expect(found.map(\.fullName) == ["Toledo, Castille-La Mancha, Spain", "Monaco"])
        #expect(try Place.decode(Data(#"{"generationtime_ms":0.05}"#.utf8)).isEmpty)
        #expect(Place.searchURL("A Coruña & más").query(percentEncoded: true)?.contains("name=A%20Coru%C3%B1a%20%26%20m%C3%A1s") == true)
    }
}

struct ForecastTests {
    @Test(arguments: WeatherSite.allCases) func sitesGetOnlyTheRoundedPosition(site: WeatherSite) {
        let address = site.page(latitude: 40.41678, longitude: -3.70379).absoluteString
        #expect(address.contains("40.42") && address.contains("-3.70") && !address.contains("40.416"))
    }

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

/// Answers for Open-Meteo without using the network, and remembers what was asked.
private nonisolated final class FakeOpenMeteo: URLProtocol {
    static let requests = Mutex<[String]>([])

    override class func canInit(with request: URLRequest) -> Bool { request.url?.host == "api.open-meteo.com" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let url = request.url!
        Self.requests.withLock { $0.append(url.absoluteString) }
        let json = #"{"current":{"temperature_2m":8,"weather_code":0,"is_day":1},"daily":{"temperature_2m_max":[9],"temperature_2m_min":[1]}}"#
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!,
                            cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

struct WeatherTests {
    @Test(.timeLimit(.minutes(1))) func chosenCityKeepsThePositionPrivateAndOldForecastsAreHidden() async throws {
        URLProtocol.registerClass(FakeOpenMeteo.self)
        defer {
            URLProtocol.unregisterClass(FakeOpenMeteo.self)
            Preferences.shared.discard()
        }
        Preferences.shared.showsWeather = true
        Preferences.shared.weatherPlace = Place(name: "Toledo", detail: "Spain", latitude: 39.86, longitude: -4.02)
        let weather = Weather()
        // The position arrives after the city was chosen.
        weather.locationManager(CLLocationManager(), didUpdateLocations: [CLLocation(latitude: 40.42, longitude: -3.70)])
        weather.refreshIfStale()
        while !weather.isLoaded { try await Task.sleep(for: .milliseconds(10)) }
        let requests = FakeOpenMeteo.requests.withLock { $0 }
        #expect(requests.count == 1 && requests.allSatisfy { $0.contains("latitude=39.86") })

        weather.lastUpdate = .now - 3600
        weather.refreshIfStale()
        #expect(weather.isLoaded)
        while weather.lastUpdate < .now - 60 { try await Task.sleep(for: .milliseconds(10)) }
        weather.lastUpdate = .now - 4 * 3600
        weather.refreshIfStale()
        #expect(!weather.isLoaded)
    }
}

private extension Weather {
    var isLoaded: Bool { if case .loaded = state { true } else { false } }
}
