import AppKit
import SwiftUI

struct MeetingsView: View {
    let meetings: Meetings

    var body: some View {
        Group {
            switch meetings.access {
            case .notAsked:
                Notice(text: "Shows your next meetings", action: ("Allow calendar", meetings.requestAccess))
            case .denied:
                Notice(text: "No calendar access",
                       action: ("Open Settings", { openPrivacySettings("Privacy_Calendars") }))
            case .allowed where meetings.upcoming.isEmpty:
                Notice(text: "No more meetings today")
            case .allowed:
                VStack(alignment: .leading, spacing: 4) {
                    Text("Meetings today").font(.ui(13, .semibold))
                        .padding(.horizontal, 6)
                        .frame(height: 22)
                    TimelineView(.everyMinute) { context in
                        ScrollView {
                            LazyVStack(spacing: 4) {
                                ForEach(meetings.upcoming) { MeetingRow(meeting: $0, date: context.date) }
                            }
                        }
                        .scrollIndicators(.never)
                    }
                }
            }
        }
        // Access may have been given in System Settings.
        .onAppear(perform: meetings.refresh)
    }
}

private struct MeetingRow: View {
    let meeting: Meeting
    let date: Date

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Circle().fill(meeting.color).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(meeting.title).font(.ui(12))
                    Text("\(ClockText.time(meeting.start)) – \(ClockText.time(meeting.end))").font(.ui(10)).monospacedDigit().dimmed()
                }
                Spacer(minLength: 0)
                if let countdown = meeting.countdown(at: date) {
                    Text(countdown).font(.ui(11)).monospacedDigit().fixedSize()
                }
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            if let url = meeting.joinURL {
                Button("Join") { NSWorkspace.shared.open(url) }
                    .buttonStyle(.bordered).buttonBorderShape(.capsule)
                    .accessibilityLabel("Join \(meeting.title)")
                    .help(url.host() ?? "")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
    }
}
