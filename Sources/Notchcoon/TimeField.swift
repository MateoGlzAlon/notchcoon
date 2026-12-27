import SwiftUI

/// Reads what is typed as an exact time: a length ("25", "1h 20m", "90s") or the time of a clock ("17:45", "5:45 pm").
nonisolated enum ExactTime {
    enum Kind {
        case any, length, clock

        var example: String {
            switch self {
            case .any: "25, 1h 20m or 17:45"
            case .length: "3h, 1h 20m or 47 min"
            case .clock: "18:30"
            }
        }
    }

    /// When it ends, at most a day later. Nil when it cannot be understood.
    static func end(_ text: String, as kind: Kind = .any, from now: Date, calendar: Calendar = .current, hourCycle: Locale.HourCycle = Locale.current.hourCycle) -> Date? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let end = (kind == .clock ? nil : length(text)).map(now.addingTimeInterval)
            ?? (kind == .length ? nil : clock(text, allowsHourAlone: kind == .clock, from: now, calendar: calendar, hourCycle: hourCycle))
        guard let end, end > now, end.timeIntervalSince(now) <= 25 * 3600 else { return nil }
        return end
    }

    /// In seconds. A number alone is minutes.
    private static func length(_ text: String) -> TimeInterval? {
        if text.count <= 4, let minutes = Int(text), text.allSatisfy(\.isASCII) { return TimeInterval(minutes * 60) }
        guard !text.isEmpty, let match = text.wholeMatch(of: #/(?:(\d{1,2})\s*h(?:ours?|rs?)?)?\s*(?:(\d{1,4})\s*m(?:in(?:utes?|s)?)?)?\s*(?:(\d{1,5})\s*s(?:ec(?:onds?|s)?)?)?/#) else { return nil }
        let (hours, minutes, seconds) = (match.1.flatMap { Int($0) }, match.2.flatMap { Int($0) }, match.3.flatMap { Int($0) })
        return TimeInterval((hours ?? 0) * 3600 + (minutes ?? 0) * 60 + (seconds ?? 0))
    }

    /// The next time a clock shows it, today or tomorrow.
    private static func clock(_ text: String, allowsHourAlone: Bool, from now: Date, calendar: Calendar, hourCycle: Locale.HourCycle) -> Date? {
        guard let match = text.wholeMatch(of: #/(\d{1,2})(?:[:.](\d{2}))?\s*(?:([ap])\.?m?\.?)?/#),
              allowsHourAlone || match.2 != nil || match.3 != nil, let hour = Int(match.1), let minute = Int(match.2 ?? "0"), minute < 60 else { return nil }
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
            HStack(spacing: 8) {
                if !keyboard.time.isEmpty {
                    Text(end.map { "Ends at \(ClockText.time($0))" } ?? "Not a time").font(.ui(10)).dimmed().lineLimit(1).fixedSize()
                }
                TextField("Exact time", text: $keyboard.time, prompt: Text(kind.example).foregroundStyle(.foreground.opacity(Style.dimmedOpacity)))
                    .textFieldStyle(.plain)
                    .font(.ui(12))
                    .focused($isFocused)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.foreground.opacity(0.1), in: .capsule)
                    .frame(width: sized(150))
                    .onSubmit(start)
                    .onExitCommand { keyboard.typing = nil }
                Button("Start", action: start).buttonStyle(.bordered).buttonBorderShape(.capsule).disabled(end == nil)
            }
        }
        .onAppear { isFocused = true }
        // The keyboard must go back when the card closes too.
        // Unless another field took it.
        .onDisappear { if keyboard.typing == kind { keyboard.typing = nil } }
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
