import SwiftUI

struct ToolsView: View {
    let countdown: Countdown
    let keepAwake: KeepAwake
    /// Remembers the last one chosen.
    @AppStorage("customTimerMinutes") private var customMinutes = 10

    var body: some View {
        VStack(spacing: sized(12)) {
            timer.frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Keep awake").font(.ui(13, .semibold))
                    if let end = keepAwake.end { Text("Until \(ClockText.time(end))").font(.ui(10)).dimmed() }
                }
                Spacer()
                Picker("Keep awake", selection: Binding { keepAwake.mode } set: { keepAwake.set($0) }) {
                    Text("Off").tag(KeepAwake.Mode.off)
                    Text("1 hour").tag(KeepAwake.Mode.hour)
                    Text("Always").tag(KeepAwake.Mode.always)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            .frame(height: sized(34))
        }
        .padding(.horizontal, 6)
    }

    @ViewBuilder private var timer: some View {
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
