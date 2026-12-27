import SwiftUI

struct TimerView: View {
    let countdown: Countdown
    /// Remembers the last one chosen.
    @AppStorage("customTimerMinutes") private var customMinutes = 10

    var body: some View {
        content.padding(.horizontal, 6).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var content: some View {
        switch countdown.state {
        case .idle:
            VStack(alignment: .leading, spacing: sized(10)) {
                HStack(spacing: 2) {
                    Text("Timer").font(.ui(13, .semibold))
                    Spacer()
                    // Buttons and not a text field, which would take the keyboard from the app in use.
                    // Holding one goes faster.
                    IconButton("Shorter", symbol: "minus") { customMinutes = Countdown.step(customMinutes, up: false) }.buttonRepeatBehavior(.enabled)
                    Text(Countdown.text(minutes: customMinutes))
                        .font(.ui(13, .medium)).monospacedDigit().frame(minWidth: sized(76))
                    IconButton("Longer", symbol: "plus") { customMinutes = Countdown.step(customMinutes, up: true) }.buttonRepeatBehavior(.enabled)
                    Button("Start") { countdown.start(.seconds(customMinutes * 60)) }
                        .buttonStyle(.bordered).buttonBorderShape(.capsule)
                        .padding(.leading, 6)
                }
                HStack(spacing: 8) {
                    ForEach([5, 15, 25, 45], id: \.self) { minutes in
                        Button { countdown.start(.seconds(minutes * 60)) } label: {
                            Text("\(minutes) min").font(.ui(13, .medium))
                                .frame(maxWidth: .infinity).padding(.vertical, sized(12))
                                .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
                                .contentShape(.rect)
                        }
                        .buttonStyle(PressStyle())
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

    var body: some View {
        VStack(spacing: sized(10)) {
            Text("Keep awake").font(.ui(13, .semibold))
            Picker("Keep awake", selection: Binding { keepAwake.mode } set: { keepAwake.set($0) }) {
                Text("Off").tag(KeepAwake.Mode.off)
                Text("1 hour").tag(KeepAwake.Mode.hour)
                Text("Always").tag(KeepAwake.Mode.always)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Text(status).font(.ui(10)).dimmed()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var status: String {
        if let end = keepAwake.end { return "The Mac stays awake until \(ClockText.time(end))" }
        return keepAwake.mode == .off ? "The Mac sleeps as usual" : "The Mac stays awake until you turn this off"
    }
}
