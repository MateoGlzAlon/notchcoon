import Foundation
import IOKit.pwr_mgt
import Observation

/// Stops the Mac and its screen from sleeping on their own. Closing the lid still puts it to sleep.
@Observable
final class KeepAwake {
    enum Mode: Hashable { case off, minutes(Int), custom, until }

    private(set) var mode = Mode.off
    /// When it turns itself off.
    private(set) var end: Date?
    private var assertion = IOPMAssertionID(kIOPMNullAssertionID)
    private var task: Task<Void, Never>?

    func set(_ new: Mode, for length: Duration? = nil) {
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
        var duration = length
        if duration == nil, case .minutes(let minutes) = new { duration = .seconds(minutes * 60) }
        guard let duration, new != .off else { return }
        end = .now + duration / .seconds(1)
        task = Task {
            try? await Task.sleep(for: duration)
            if !Task.isCancelled { set(.off) }
        }
    }
}
