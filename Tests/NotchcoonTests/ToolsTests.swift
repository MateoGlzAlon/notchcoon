import Foundation
import Testing
@testable import Notchcoon

struct ToolsTests {
    @Test func readsExactTimes() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        let now = Date(timeIntervalSince1970: 1_798_311_900)  // 20:05 in Madrid
        func seconds(_ text: String, _ kind: ExactTime.Kind, _ cycle: Locale.HourCycle = .zeroToTwentyThree) -> Double? {
            ExactTime.end(text, as: kind, from: now, calendar: calendar, hourCycle: cycle)?.timeIntervalSince(now)
        }
        for (text, minutes) in [("00:05:00", 5.0), ("01:20:00", 80), ("00:01:30", 1.5), ("00:90:00", 90), ("24:00:00", 1440),
                                ("", nil), ("00:00:00", nil), ("soon", nil), ("99:00:00", nil)] as [(String, Double?)] {
            #expect(seconds(text, .length) == minutes.map { $0 * 60 }, "\(text)")
        }
        for (text, minutes) in [("20:45", 40), ("8:45 pm", 40), ("9pm", 55), ("20.45", 40), ("2045", 40), ("845pm", 40), ("705", 660), ("2060", nil), ("07:05", 660), ("7 am", 655), ("20:05", 1440),
                                ("", nil), ("soon", nil), ("25", nil), ("25:00", nil), ("20:60", nil), ("13 pm", nil), ("-5", nil)] as [(String, Double?)] {
            #expect(seconds(text, .clock) == minutes.map { $0 * 60 }, "\(text)")
        }
        // Only what each field asks for.
        func hours(_ text: String, _ kind: ExactTime.Kind) -> Double? {
            ExactTime.end(text, as: kind, from: now, calendar: calendar, hourCycle: .zeroToTwentyThree).map { $0.timeIntervalSince(now) / 3600 }
        }
        #expect(hours("3h", .clock) == nil && hours("22:05", .clock) == 2 && hours("6", .clock).map { $0 > 9 } == true)
        // The next one on a 12-hour clock, not tomorrow morning's.
        let evening = seconds("8:45", .clock, .oneToTwelve)
        #expect(evening == 2400)
    }

    @Test func lengthsFillFromTheRight() {
        // Each one is what the field holds just after a key.
        for (typed, shown) in [("5", "00:00:05"), ("00:00:050", "00:00:50"), ("00:00:500", "00:05:00"), ("000500", "00:05:00"),
                               ("00:05:0", "00:00:50"), ("00:00:0", ""), ("0", ""), ("00:05:00x", "00:05:00"), ("12:34:567", "12:34:56")] {
            #expect(ExactTime.masked(typed) == shown, "\(typed)")
        }
    }

    @Test(.timeLimit(.minutes(1))) func timerEndsOnceAndCanBeReplacedOrCancelled() async throws {
        let countdown = Countdown()
        var states: [Countdown.State] = []
        countdown.onChange = { states.append(countdown.state) }
        countdown.start(.milliseconds(30))
        // The first one must not end the second.
        countdown.start(.milliseconds(150))
        try await Task.sleep(for: .milliseconds(80))
        #expect(countdown.running != nil)
        while countdown.running != nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(countdown.state == .finished && states.count == 3)
        countdown.start(.milliseconds(30))
        countdown.stop()
        try await Task.sleep(for: .milliseconds(80))
        #expect(countdown.state == .idle)
    }

    @Test(.timeLimit(.minutes(1))) func keepAwakeTurnsItselfOffOnlyInHourMode() async throws {
        let keepAwake = KeepAwake()
        keepAwake.set(.minutes(15), for: .milliseconds(30))
        #expect(keepAwake.mode == .minutes(15) && keepAwake.end != nil)
        while keepAwake.mode != .off { try await Task.sleep(for: .milliseconds(10)) }
        keepAwake.set(.minutes(15), for: .milliseconds(30))
        keepAwake.set(.until, for: .seconds(60))
        try await Task.sleep(for: .milliseconds(80))
        #expect(keepAwake.mode == .until && keepAwake.end != nil)
        keepAwake.set(.minutes(30), for: .seconds(1800))
        let left = try #require(keepAwake.end).timeIntervalSinceNow
        #expect(left > 1790 && left <= 1800)
        keepAwake.set(.off)
    }
}
