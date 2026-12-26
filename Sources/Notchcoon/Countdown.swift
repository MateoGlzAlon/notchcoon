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

    private func update(_ new: State) {
        state = new
        onChange()
    }
}
