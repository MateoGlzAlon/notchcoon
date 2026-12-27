import Foundation
import Testing
@testable import Notchcoon

struct CoonieTests {
    @Test(arguments: [(16, 61.0), (0, 48), (80, 64)]) func staysInsideTheDock(icons: Int, iconSize: Double) {
        let screen = CGRect(x: 100, y: 0, width: 1710, height: 1107)
        let track = DockTrack.frame(screen: screen, visible: CGRect(x: 100, y: 87, width: 1710, height: 986),
                                    icons: icons, iconSize: iconSize)
        #expect(track.minY > 0 && track.maxY < 87 && screen.contains(track))
        #expect(abs(track.midX - screen.midX) <= 1)
        // Room to walk.
        #expect(track.width >= 200)
    }

    @Test func standsOnTheEdgeOfTheScreenWithoutADockBelow() {
        let screen = CGRect(x: 0, y: 0, width: 1710, height: 1107)
        let track = DockTrack.frame(screen: screen, visible: screen, icons: 16, iconSize: 61)
        #expect(track.minY == 0 && track.height == 61)
    }
}
