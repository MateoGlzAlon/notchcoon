import Foundation
import Observation

/// A timer. It keeps the moment it ends, not the seconds left, so it is right after the Mac sleeps.
@Observable
final class Countdown {
    enum State: Equatable { case idle, running(ClosedRange<Date>), finished }

    private(set) var state = State.idle
    @ObservationIgnored var onChange: () -> Void = {}
    private var task: Task<Void, Never>?

    var running: ClosedRange<Date>? { if case .running(let range) = state { range } else { nil } }

    func start(_ duration: Duration) {
        task?.cancel()
        let now = Date.now
        update(.running(now...now + duration / .seconds(1)))
        task = Task {
            try? await Task.sleep(for: duration)
            if !Task.isCancelled { update(.finished) }
        }
    }

    /// Cancels it, or dismisses the notice that it ended.
    func stop() {
        task?.cancel()
        update(.idle)
    }

    static func text(minutes: Int) -> String {
        let (hours, rest) = (minutes / 60, minutes % 60)
        return hours == 0 ? "\(rest) min" : rest == 0 ? "\(hours) h" : "\(hours) h \(rest) min"
    }

    /// The next length to choose: finer steps for short timers, up to 10 hours.
    static func step(_ minutes: Int, up: Bool) -> Int {
        // Going down from 10 or 60 already uses the finer step.
        let reference = up ? minutes : minutes - 1
        let step = reference < 10 ? 1 : reference < 60 ? 5 : 15
        return min(max(1, up ? (minutes / step + 1) * step : (minutes - 1) / step * step), 600)
    }

    private func update(_ new: State) {
        state = new
        onChange()
    }
}
