import Foundation
import IOKit.pwr_mgt
import Observation

/// Stops the Mac and its screen from sleeping on their own. Closing the lid still puts it to sleep.
@Observable
final class KeepAwake {
    enum Mode: Hashable { case off, hour, always }

    private(set) var mode = Mode.off
    /// When it turns itself off.
    private(set) var end: Date?
    private var assertion = IOPMAssertionID(kIOPMNullAssertionID)
    private var task: Task<Void, Never>?

    func set(_ new: Mode, hour: Duration = .seconds(3600)) {
        task?.cancel()
        end = nil
        if new == .off {
            IOPMAssertionRelease(assertion)
            assertion = IOPMAssertionID(kIOPMNullAssertionID)
        } else if assertion == kIOPMNullAssertionID {
            // macOS releases it by itself if Notchcoon quits or crashes.
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Keep awake is on in Notchcoon" as CFString, &assertion)
            guard result == kIOReturnSuccess else { return mode = .off }
        }
        mode = new
        guard new == .hour else { return }
        end = .now + TimeInterval(hour.components.seconds)
        task = Task {
            try? await Task.sleep(for: hour)
            if !Task.isCancelled { set(.off) }
        }
    }
}
