import SwiftUI

struct TimerView: View {
    let countdown: Countdown
    let keyboard: Keyboard

    var body: some View {
        content.padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var content: some View {
        switch countdown.state {
        case .idle:
            VStack(alignment: .leading, spacing: sized(8)) {
                Text("Timer").font(.ui(13, .semibold)).frame(height: sized(26))
                TimeTiles(keyboard: keyboard, minutes: [5, 15, 25, 45]) { countdown.start($1) }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Start a timer")
            }
        case .running(let range):
            HStack {
                Text(timerInterval: range, countsDown: true).font(.ui(36, .bold)).monospacedDigit().foregroundStyle(.tint)
                Spacer()
                Button("Cancel", action: countdown.stop).buttonStyle(.bordered).buttonBorderShape(.capsule)
            }
        case .finished:
            HStack {
                Text("Time’s up").font(.ui(28, .bold)).foregroundStyle(.tint)
                Spacer()
                Button("OK", action: countdown.stop).buttonStyle(.bordered).buttonBorderShape(.capsule)
            }
        }
    }
}

struct KeepAwakeView: View {
    let keepAwake: KeepAwake
    let keyboard: Keyboard

    var body: some View {
        VStack(alignment: .leading, spacing: sized(8)) {
            HStack(spacing: 10) {
                Text("Keep awake").font(.ui(13, .semibold))
                Spacer()
                Text(keepAwake.end.map { "Awake until \(ClockText.time($0))" } ?? "The Mac sleeps as usual").font(.ui(10)).dimmed()
                if keepAwake.mode != .off {
                    Button("Turn off") { keepAwake.set(.off) }.buttonStyle(.bordered).buttonBorderShape(.capsule)
                }
            }
            .frame(height: sized(26))
            TimeTiles(keyboard: keyboard, minutes: [15, 30, 45, 60], mode: keepAwake.mode) { keepAwake.set($0, for: $1) }
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The lengths to choose from, and the fields to type any other.
private struct TimeTiles: View {
    let keyboard: Keyboard
    let minutes: [Int]
    /// The one that is on.
    var mode = KeepAwake.Mode.off
    let action: (KeepAwake.Mode, Duration) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: sized(8)) {
            Group {
                if keyboard.typing == .length {
                    TimeField(keyboard: keyboard, kind: .length) { start(.custom, until: $0) }
                } else {
                    HStack(spacing: 8) {
                        ForEach(minutes, id: \.self) { minutes in
                            TileButton(minutes == 60 ? "1 hour" : "\(minutes) min", isOn: mode == .minutes(minutes)) {
                                action(.minutes(minutes), .seconds(minutes * 60))
                            }
                        }
                        TileButton("Custom", isOn: mode == .custom) { keyboard.typing = .length }
                    }
                }
            }
            .frame(height: sized(42))
            Group {
                if keyboard.typing == .clock {
                    TimeField(keyboard: keyboard, kind: .clock) { start(.until, until: $0) }
                } else {
                    TileButton("Until an exact time", isOn: mode == .until) { keyboard.typing = .clock }
                }
            }
            .frame(height: sized(42))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func start(_ mode: KeepAwake.Mode, until end: Date) {
        // It may have just passed, and a timer cannot end before it starts.
        action(mode, .seconds(max(0, end.timeIntervalSinceNow)))
    }
}
