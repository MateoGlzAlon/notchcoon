import SwiftUI

/// Reads what is typed as an exact time: a length ("00:05:00") or the time of a clock ("17:45", "5:45 pm").
nonisolated enum ExactTime {
    enum Kind {
        case length, clock

        var example: String {
            switch self {
            case .length: "__:__:__"
            case .clock: "18:30"
            }
        }
    }

    /// When it ends, at most a day later. Nil when it cannot be understood.
    static func end(_ text: String, as kind: Kind, from now: Date, calendar: Calendar = .current, hourCycle: Locale.HourCycle = Locale.current.hourCycle) -> Date? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let end = switch kind {
        case .length: length(text).map(now.addingTimeInterval)
        case .clock: clock(text, from: now, calendar: calendar, hourCycle: hourCycle)
        }
        guard let end, end > now, end.timeIntervalSince(now) <= 25 * 3600 else { return nil }
        return end
    }

    /// What is typed as a length, always as 00:05:00. It fills from the right, so 500 is five minutes. Empty without any digit but zeros.
    static func masked(_ text: String) -> String {
        let digits = text.filter { ("0"..."9").contains($0) }.drop { $0 == "0" }.prefix(6)
        guard !digits.isEmpty else { return "" }
        let all = Array(String(repeating: "0", count: 6 - digits.count) + digits)
        return [all[0...1], all[2...3], all[4...5]].map { String($0) }.joined(separator: ":")
    }

    /// In seconds.
    private static func length(_ text: String) -> TimeInterval? {
        let parts = masked(text).split(separator: ":").compactMap { Double($0) }
        return parts.count == 3 ? parts[0] * 3600 + parts[1] * 60 + parts[2] : nil
    }

    /// The next time a clock shows it, today or tomorrow.
    private static func clock(_ text: String, from now: Date, calendar: Calendar, hourCycle: Locale.HourCycle) -> Date? {
        guard let match = text.wholeMatch(of: #/(\d{1,2})(?:[:.](\d{2}))?\s*(?:([ap])\.?m?\.?)?/#),
              let hour = Int(match.1), let minute = Int(match.2 ?? "0"), minute < 60 else { return nil }
        let hours: [Int]
        if let half = match.3 {
            guard (1...12).contains(hour) else { return nil }
            hours = [hour % 12 + (half == "p" ? 12 : 0)]
        } else {
            guard hour < 24 else { return nil }
            let usesHalves = hourCycle == .oneToTwelve || hourCycle == .zeroToEleven
            // On a 12-hour clock 5:45 is the next one, morning or evening.
            hours = usesHalves && (1...12).contains(hour) ? [hour % 12, hour % 12 + 12] : [hour]
        }
        return hours.compactMap {
            calendar.nextDate(after: now, matching: DateComponents(hour: $0, minute: minute, second: 0), matchingPolicy: .nextTime)
        }.min()
    }
}

/// To type an exact time. Only shown while it is used, because it takes the keyboard.
struct TimeField: View {
    @Bindable var keyboard: Keyboard
    let kind: ExactTime.Kind
    let action: (Date) -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let end = ExactTime.end(keyboard.time, as: kind, from: context.date)
            if kind == .length {
                VStack(spacing: sized(8)) {
                    field.multilineTextAlignment(.center)
                        // macOS does not center the prompt of a field.
                        .overlay { if keyboard.time.isEmpty { Text(kind.example).dimmed().allowsHitTesting(false).accessibilityHidden(true) } }
                        .font(.ui(64, .bold)).foregroundStyle(.tint)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
                    HStack(spacing: 8) {
                        ending(end)
                        Spacer()
                        Button("Cancel") { keyboard.typing = nil }.buttonStyle(.bordered).buttonBorderShape(.capsule)
                        startButton(end)
                    }
                    .frame(height: sized(26))
                }
            } else {
                HStack(spacing: 8) {
                    ending(end)
                    field.font(.ui(12))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(.foreground.opacity(0.1), in: .capsule)
                        .frame(width: sized(150))
                    startButton(end)
                }
            }
        }
        .onAppear { isFocused = true }
        // The keyboard must go back when the card closes too.
        // Unless another field took it.
        .onDisappear { if keyboard.typing == kind { keyboard.typing = nil } }
    }

    private var field: some View {
        TextField(kind == .length ? "Hours, minutes and seconds" : "Exact time", text: $keyboard.time, prompt: Text(kind == .length ? "" : kind.example).foregroundStyle(.foreground.opacity(Style.dimmedOpacity)))
            .textFieldStyle(.plain)
            .monospacedDigit()
            .focused($isFocused)
            .onChange(of: keyboard.time) { if kind == .length { keyboard.time = ExactTime.masked(keyboard.time) } }
            .onSubmit(start)
            .onExitCommand { keyboard.typing = nil }
    }

    @ViewBuilder private func ending(_ end: Date?) -> some View {
        if !keyboard.time.isEmpty {
            Text(end.map { "Ends at \(ClockText.time($0))" } ?? "Not a time").font(.ui(10)).dimmed().lineLimit(1).fixedSize()
        }
    }

    private func startButton(_ end: Date?) -> some View {
        Button("Start", action: start).buttonStyle(.bordered).buttonBorderShape(.capsule).disabled(end == nil)
    }

    private func start() {
        guard let end = ExactTime.end(keyboard.time, as: kind, from: .now) else { return }
        keyboard.typing = nil
        action(end)
    }
}

/// Which time is being typed, which needs the keyboard that the panel otherwise leaves to the app in use.
@Observable
final class Keyboard {
    var typing: ExactTime.Kind? {
        didSet {
            guard typing != oldValue else { return }
            time = ""
            onChange(typing != nil)
        }
    }
    var time = ""
    @ObservationIgnored var onChange: (Bool) -> Void = { _ in }
}
