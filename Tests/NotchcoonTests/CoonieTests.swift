import Foundation
import Testing
@testable import Notchcoon

struct CoonieTests {
    @Test(arguments: [(16, 61.0), (0, 48), (80, 64)]) func staysOnTheScreenAndOnTopOfTheDock(icons: Int, iconSize: Double) {
        let screen = CGRect(x: 100, y: 0, width: 1710, height: 1107)
        let track = DockTrack.frame(screen: screen, visible: CGRect(x: 100, y: 87, width: 1710, height: 986),
                                    icons: icons, iconSize: iconSize, height: 52)
        #expect(track.minY == 87 && screen.contains(track))
        #expect(abs(track.midX - screen.midX) <= 1)
        // Room to walk.
        #expect(track.width >= 200)
    }
}
