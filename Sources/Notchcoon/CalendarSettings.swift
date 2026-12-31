import AppKit
import SwiftUI

/// Sections of the settings. Every account comes from macOS, so Notchcoon never sees a password.
struct CalendarSettings: View {
    @Bindable var preferences: Preferences
    let meetings: Meetings

    var body: some View {
        Section("Calendars") {
            switch meetings.access {
            case .notAsked:
                LabeledContent("See your next meetings") {
                    Button("Connect", action: meetings.requestAccess)
                }
            case .denied:
                LabeledContent("No calendar access") {
                    Button("Open Settings") { openPrivacySettings("Privacy_Calendars") }
                }
            case .allowed: EmptyView()
            }
            LabeledContent {
                Button("Add account…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")!)
                }
            } label: {
                Text("Google, Outlook and others")
                Text("Calendars added there show up here")
            }
            if !preferences.showsMeetings {
                Text("Meetings are off in General").foregroundStyle(.secondary)
            } else if !preferences.showsClock {
                Text("Only the notices: the date and time are off in General").foregroundStyle(.secondary)
            }
        }
        ForEach(meetings.accounts) { account in
            Section(account.name) {
                ForEach(account.calendars) { calendar in
                    Toggle(isOn: isShown(calendar.id)) {
                        HStack {
                            Circle().fill(calendar.color).frame(width: 8, height: 8)
                            Text(calendar.title)
                        }
                    }
                }
            }
        }
    }

    private func isShown(_ id: String) -> Binding<Bool> {
        Binding {
            !preferences.hiddenCalendars.contains(id)
        } set: { isShown in
            if isShown { preferences.hiddenCalendars.remove(id) } else { preferences.hiddenCalendars.insert(id) }
        }
    }
}
