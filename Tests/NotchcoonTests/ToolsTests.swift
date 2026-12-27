import Foundation
import Testing
@testable import Notchcoon

struct ToolsTests {
    @Test func customTimerStepsUpAndDownThroughTheSameLengths() {
        var up = [1]
        while let last = up.last, Countdown.step(last, up: true) != last { up.append(Countdown.step(last, up: true)) }
        #expect(up.prefix(12) == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 15, 20] && up.contains(60) && up.contains(75) && up.last == 600)
        var down = [600]
        while let last = down.last, Countdown.step(last, up: false) != last { down.append(Countdown.step(last, up: false)) }
        #expect(down == up.reversed())
        #expect([10, 60, 75].map(Countdown.text) == ["10 min", "1 h", "1 h 15 min"])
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
        keepAwake.set(.hour, hour: .milliseconds(30))
        #expect(keepAwake.mode == .hour && keepAwake.end != nil)
        while keepAwake.mode != .off { try await Task.sleep(for: .milliseconds(10)) }
        keepAwake.set(.hour, hour: .milliseconds(30))
        keepAwake.set(.always)
        try await Task.sleep(for: .milliseconds(80))
        #expect(keepAwake.mode == .always && keepAwake.end == nil)
        keepAwake.set(.off)
    }
}
