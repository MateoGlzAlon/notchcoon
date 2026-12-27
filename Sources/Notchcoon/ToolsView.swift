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
            VStack(alignment: .leading, spacing: sized(10)) {
                HStack {
                    Text("Timer").font(.ui(13, .semibold))
                    Spacer()
                    if keyboard.typing == .any {
                        TimeField(keyboard: keyboard, kind: .any) { countdown.start(.seconds($0.timeIntervalSinceNow)) }
                    } else {
                        Button("Exact time…") { keyboard.typing = .any }.buttonStyle(.bordered).buttonBorderShape(.capsule)
                    }
                }
                .frame(height: sized(28))
                HStack(spacing: 8) {
                    ForEach([5, 15, 25, 45], id: \.self) { minutes in
                        TileButton("\(minutes) min") { countdown.start(.seconds(minutes * 60)) }
                        .accessibilityLabel("Start a timer of \(minutes) minutes")
                    }
                }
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
            Group {
                if keyboard.typing == .length {
                    TimeField(keyboard: keyboard, kind: .length) { start(.custom, until: $0) }
                } else {
                    HStack(spacing: 8) {
                        ForEach([15, 30, 45, 60], id: \.self) { minutes in
                            TileButton(minutes == 60 ? "1 hour" : "\(minutes) min", isOn: keepAwake.mode == .minutes(minutes)) {
                                keepAwake.set(.minutes(minutes))
                            }
                        }
                        TileButton("Custom", isOn: keepAwake.mode == .custom) { keyboard.typing = .length }
                    }
                }
            }
            .frame(height: sized(42))
            Group {
                if keyboard.typing == .clock {
                    TimeField(keyboard: keyboard, kind: .clock) { start(.until, until: $0) }
                } else {
                    TileButton("Until an exact time", isOn: keepAwake.mode == .until) { keyboard.typing = .clock }
                }
            }
            .frame(height: sized(42))
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func start(_ mode: KeepAwake.Mode, until end: Date) {
        keepAwake.set(mode, for: .seconds(end.timeIntervalSinceNow))
    }
}
