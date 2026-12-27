import SwiftUI

struct ClockView: View {
    var nextMeeting: Meeting?
    /// Nil when the meetings are turned off: then it is only a clock.
    var onOpen: (() -> Void)?

    var body: some View {
        Button { onOpen?() } label: {
            TimelineView(.everyMinute) { context in
                VStack(spacing: 8) {
                    Text(ClockText.date(context.date)).font(.ui(12, .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(.tint.opacity(0.22), in: .capsule)
                    Text(ClockText.time(context.date, amPM: .omitted)).font(.ui(36, .bold)).monospacedDigit()
                        .foregroundStyle(.tint)
                    if let nextMeeting, nextMeeting.isNear(at: context.date), let countdown = nextMeeting.countdown(at: context.date) {
                        HStack(spacing: 3) {
                            Text(nextMeeting.title)
                            // A long title must not hide it.
                            Text(countdown).fixedSize()
                        }
                        .font(.ui(10)).minimumScaleFactor(1)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
                .accessibilityElement(children: .combine)
            }
        }
        .buttonStyle(PressStyle())
        .disabled(onOpen == nil)
        .accessibilityHint(onOpen == nil ? "" : "Shows your next meetings")
        .help(onOpen == nil ? "" : "Show your next meetings")
    }
}

/// In English like the rest of the app, but with the 12 or 24 hours chosen in System Settings.
nonisolated enum ClockText {
    static func date(_ date: Date, showsYear: Bool = false, timeZone: TimeZone = .current) -> String {
        var style = Date.FormatStyle(locale: Locale(identifier: "en_GB"), timeZone: timeZone)
        style = style.weekday(.abbreviated).day().month(.abbreviated)
        return date.formatted(showsYear ? style.year() : style)
    }

    /// `amPM` only shows on a 12-hour clock.
    static func time(_ date: Date, amPM: Date.FormatStyle.Symbol.Hour.AMPMStyle = .abbreviated,
                     hourCycle: Locale.HourCycle = Locale.current.hourCycle, timeZone: TimeZone = .current) -> String {
        let style = Date.FormatStyle(locale: locale(hourCycle), timeZone: timeZone)
        return date.formatted(style.hour(.defaultDigits(amPM: amPM)).minute())
    }

    static func locale(_ hourCycle: Locale.HourCycle = Locale.current.hourCycle) -> Locale {
        var locale = Locale.Components(identifier: "en_GB")
        locale.hourCycle = hourCycle
        return Locale(components: locale)
    }
}
