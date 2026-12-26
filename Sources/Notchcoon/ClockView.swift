import SwiftUI

struct ClockView: View {
    var body: some View {
        TimelineView(.everyMinute) { context in
            VStack(spacing: 8) {
                Text(ClockText.date(context.date)).font(.ui(12, .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(.tint.opacity(0.22), in: .capsule)
                Text(ClockText.time(context.date)).font(.ui(36, .bold)).monospacedDigit()
                    .foregroundStyle(.tint)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxHeight: .infinity)
            .accessibilityElement(children: .combine)
        }
    }
}

/// In English like the rest of the app, but with the 12 or 24 hours chosen in System Settings.
nonisolated enum ClockText {
    static func date(_ date: Date, timeZone: TimeZone = .current) -> String {
        var style = Date.FormatStyle(locale: Locale(identifier: "en_GB"), timeZone: timeZone)
        style = style.weekday(.abbreviated).day().month(.abbreviated)
        return date.formatted(style)
    }

    static func time(_ date: Date, hourCycle: Locale.HourCycle = Locale.current.hourCycle, timeZone: TimeZone = .current) -> String {
        var locale = Locale.Components(identifier: "en_GB")
        locale.hourCycle = hourCycle
        let style = Date.FormatStyle(locale: Locale(components: locale), timeZone: timeZone)
        return date.formatted(style.hour(.defaultDigits(amPM: .omitted)).minute())
    }
}
