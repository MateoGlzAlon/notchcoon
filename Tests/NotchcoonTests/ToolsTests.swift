import Foundation
import Testing
@testable import Notchcoon

struct ToolsTests {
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
