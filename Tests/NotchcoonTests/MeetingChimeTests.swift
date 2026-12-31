import Foundation
import Testing
@testable import Notchcoon

/// Only the rule: `MeetingChime` would make noise.
struct MeetingChimeTests {
    private static let start = Date(timeIntervalSinceReferenceDate: 0)

    private func meeting(_ event: String) -> Meeting {
        Meeting(id: .init(event: event, start: Self.start), title: event, start: Self.start, end: Self.start + 3600,
                joinURL: nil, color: .gray)
    }

    /// Each step is the meeting of the notice, or "-" for none, and the seconds since the start.
    @Test(arguments: [
        // Appears, and starts exactly on time.
        ([("A", -60.0), ("A", -58), ("A", -1), ("A", 0), ("A", 2)], [.play, .nothing, .nothing, .play, .nothing]),
        // Seen late.
        ([("A", 30), ("A", 32), ("A", 200)], [.play, .nothing, .nothing]),
        // Another meeting and back, before and after the start.
        ([("A", -60), ("B", -50), ("A", -40), ("A", -38), ("A", 0), ("B", 2), ("A", 4)],
         [.play, .play, .stop, .nothing, .play, .play, .stop]),
        // The notice leaves and comes back.
        ([("-", -90), ("A", -60), ("-", -50), ("A", -40), ("-", -30), ("A", 1), ("-", 5)],
         [.stop, .play, .stop, .stop, .stop, .play, .stop]),
    ] as [([(String, Double)], [ChimeRule.Action])])
    func playsEachMomentOnce(steps: [(String, Double)], expected: [ChimeRule.Action]) {
        var rule = ChimeRule()
        let actions = steps.map { name, seconds in
            rule.action(for: name == "-" ? nil : meeting(name), at: Self.start + seconds)
        }
        #expect(actions == expected)
    }

    /// The same event repeated later is another meeting.
    @Test func playsForEveryRepetition() {
        var rule = ChimeRule()
        let later = Self.start + 86400
        let next = Meeting(id: .init(event: "A", start: later), title: "A", start: later, end: later + 3600, joinURL: nil, color: .gray)
        #expect(rule.action(for: meeting("A"), at: Self.start) == .play)
        #expect(rule.action(for: next, at: later) == .play)
    }
}
