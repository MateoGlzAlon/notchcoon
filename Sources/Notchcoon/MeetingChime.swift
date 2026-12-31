import AppKit

/// What the sound has to do, asked again and again with the meeting of the notice.
nonisolated struct ChimeRule {
    enum Action { case play, stop, nothing }

    private struct Moment: Hashable {
        let meeting: Meeting.ID
        let hasStarted: Bool
    }

    private var played: Set<Moment> = []
    private var shown: Meeting.ID?

    mutating func action(for meeting: Meeting?, at date: Date) -> Action {
        let hasChanged = meeting?.id != shown
        shown = meeting?.id
        guard let meeting else { return .stop }
        if played.insert(Moment(meeting: meeting.id, hasStarted: date >= meeting.start)).inserted { return .play }
        // The sound of the other meeting must not go on under this notice.
        return hasChanged ? .stop : .nothing
    }
}

/// The sound of the meeting notice.
final class MeetingChime {
    private var rule = ChimeRule()
    private let sound = NSSound(named: "Ping")
    private var task: Task<Void, Never>?

    func update(_ meeting: Meeting?, at date: Date = .now) {
        switch rule.action(for: meeting, at: date) {
        case .play: play()
        case .stop: stop()
        case .nothing: break
        }
    }

    func stop() {
        task?.cancel()
        sound?.stop()
    }

    private func play() {
        stop()
        task = Task {
            for _ in 1...3 {
                guard !Task.isCancelled else { return }
                // Still playing, it would ignore the next one.
                sound?.stop()
                sound?.play()
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
    }
}
