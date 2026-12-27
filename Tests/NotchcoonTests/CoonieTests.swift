import Foundation
import Testing
@testable import Notchcoon

struct CoonieTests {
    @Test func neverStopsBehindTheCamera() {
        #expect(CoonieNSView.spots(from: 0, to: 350, width: 30, hidden: 80...270) == [0...50, 270...320])
        // With fewer buttons on one side, or no room on the other.
        #expect(CoonieNSView.spots(from: 0, to: 300, width: 30, hidden: 20...210) == [210...270])
        #expect(CoonieNSView.spots(from: 0, to: 100, width: 30, hidden: -20...120).isEmpty)
    }

    @Test func finishesEveryGestureBeforeWalkingAgain() {
        #expect(Raccoon.Gesture.allCases.allSatisfy { $0.duration <= Raccoon.longestRest })
    }
}
