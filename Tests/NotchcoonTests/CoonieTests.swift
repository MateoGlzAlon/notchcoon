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

    @Test func runsBehindTheCamera() {
        for (start, end) in [(20.0, 300.0), (300, 20)] {
            let route = CoonieNSView.route(from: start, to: end, covered: 80...240)
            #expect(route.map(\.x) == (start < end ? [20, 80, 240, 300] : [300, 240, 80, 20]))
            #expect(abs(route[2].time - route[1].time - 0.5) < 0.001)
            // The rest at his usual pace.
            #expect(abs(route[3].time - 0.5 - 120 / 26) < 0.001)
        }
        #expect(CoonieNSView.route(from: 20, to: 60, covered: 80...240).map(\.x) == [20, 60])
    }

    @Test func finishesEveryGestureBeforeWalkingAgain() {
        #expect(Raccoon.Gesture.allCases.allSatisfy { $0.duration <= Raccoon.longestRest })
    }
}
