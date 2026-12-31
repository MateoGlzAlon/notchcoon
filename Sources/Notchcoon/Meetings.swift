import EventKit
import Observation
import SwiftUI

nonisolated struct Meeting: Identifiable, Equatable {
    /// With the start, because every repetition of an event shares its identifier.
    struct ID: Hashable {
        let event: String
        let start: Date
    }

    let id: ID
    let title: String
    let start: Date
    let end: Date
    let joinURL: URL?
    let color: Color

    /// Nil once it has ended. Rounded up, so it only says "now" when it has really started.
    func countdown(at date: Date) -> String? {
        guard date < end else { return nil }
        guard date < start else { return "now" }
        let minutes = Int((start.timeIntervalSince(date) / 60).rounded(.up))
        if minutes < 60 { return "in \(minutes) min" }
        return minutes % 60 == 0 ? "in \(minutes / 60) h" : "in \(minutes / 60) h \(minutes % 60) min"
    }

    /// Starts within the next hour or is in progress.
    func isNear(at date: Date) -> Bool {
        countdown(at: date) != nil && start.timeIntervalSince(date) <= 60 * 60
    }

    /// The one that starts or started closest to now, so a block of all morning does not hide the others.
    static func next(_ meetings: [Meeting], at date: Date) -> Meeting? {
        meetings.filter { $0.isNear(at: date) }
            .min { abs($0.start.timeIntervalSince(date)) < abs($1.start.timeIntervalSince(date)) } ?? meetings.first
    }

    /// The one for the notice in the closed notch, from a minute before it starts until it ends, or until some minutes after the start:
    /// 5 with a link to join, and 1 without it. The ones with a link go first.
    /// A kind that is off does not hide the other.
    static func toAnnounce(_ meetings: [Meeting], at date: Date, dismissed: Set<ID>, withLink: Bool = true, withoutLink: Bool = true) -> Meeting? {
        let current = meetings.filter {
            let minutes: TimeInterval = $0.joinURL == nil ? 1 : 5
            return ($0.joinURL == nil ? withoutLink : withLink) && !dismissed.contains($0.id)
                && date >= $0.start - 60 && date < min($0.start + minutes * 60, $0.end)
        }
        return next(current.filter { $0.joinURL != nil }, at: date) ?? next(current, at: date)
    }
}

/// What the calendar says about an event, before choosing which ones are shown.
nonisolated struct CalendarEvent {
    let meeting: Meeting
    var isAllDay = false
    var isCancelled = false
    var isDeclined = false

    /// The rest of the day, and always the next hour: a meeting just after midnight is near too.
    static func windowEnd(from now: Date, calendar: Calendar = .current) -> Date {
        let nextHour = now + 60 * 60
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)).map { max($0, nextHour) } ?? nextHour
    }

    static func upcoming(_ events: [CalendarEvent], at date: Date) -> [Meeting] {
        events
            .filter { !$0.isAllDay && !$0.isCancelled && !$0.isDeclined && $0.meeting.countdown(at: date) != nil }
            .map(\.meeting)
            .sorted { ($0.start, $0.end) < ($1.start, $1.end) }
    }
}

/// An account added in System Settings, such as iCloud or Google.
nonisolated struct CalendarAccount: Identifiable {
    struct Entry: Identifiable {
        let id: String
        let title: String
        let color: Color
    }

    let id: String
    let name: String
    let calendars: [Entry]

    /// The calendars to read. Nil when there are none, because EventKit takes an empty list as all of them.
    static func shown(_ calendars: [String], hidden: Set<String>) -> Set<String>? {
        let shown = Set(calendars).subtracting(hidden)
        return shown.isEmpty ? nil : shown
    }
}

/// Finds the link of the video call. Anyone can send an invitation, so only known services are accepted.
nonisolated enum JoinLink {
    private static let hosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com",
                                "whereby.com", "meet.jit.si", "facetime.apple.com", "app.slack.com"]
    /// Here every page is a room.
    private static let roomHosts = ["meet.google.com", "whereby.com", "meet.jit.si"]
    private static let roomPaths = ["/j/", "/my/", "/w/", "/l/meetup-join/", "/meet/", "/join", "/j.php", "/joinservice/", "/huddle/"]

    /// Prefers a link that joins over the ones for help, options or phone numbers.
    static func find(url: URL?, location: String?, notes: String?) -> URL? {
        let links = [url?.absoluteString, location, notes].compactMap(\.self).flatMap(links)
        return links.first(where: isRoom) ?? links.first
    }

    private static func links(in text: String) -> [URL] {
        // The notes may be HTML. The ampersand goes last, to decode only once.
        let text = [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&amp;", "&")]
            .reduce(text) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
        return text.matches(of: #/https://[^\s<>"'\\\[\]]+/#.ignoresCase()).compactMap { match in
            var link = match.output
            while let last = link.last, ".,;:!?)*".contains(last) { link.removeLast() }
            return URL(string: String(link)).flatMap { isTrusted($0) ? $0 : nil }
        }
    }

    private static func isTrusted(_ url: URL) -> Bool {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
              parts.scheme?.lowercased() == "https", parts.user == nil, parts.password == nil,
              parts.port == nil || parts.port == 443,
              let host = parts.host?.lowercased(),
              // An escaped character could make the browser see another host.
              host.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }),
              parts.path.count > 1,
              // Google Meet's way out to any other website.
              !parts.path.lowercased().contains("linkredirect")
        else { return false }
        if host == "app.slack.com" { return parts.path.hasPrefix("/huddle/") }
        return belongs(host, to: hosts)
    }

    private static func isRoom(_ url: URL) -> Bool {
        belongs(url.host()?.lowercased() ?? "", to: roomHosts) || roomPaths.contains(where: url.path().contains)
    }

    private static func belongs(_ host: String, to hosts: [String]) -> Bool {
        hosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }
}

/// The rest of today's meetings, and the ones in the next hour.
@Observable
final class Meetings {
    enum Access { case notAsked, denied, allowed }

    private(set) var access = Access.notAsked
    private(set) var upcoming: [Meeting] = []
    /// With all their calendars, also the hidden ones.
    private(set) var accounts: [CalendarAccount] = []
    /// Joined or dismissed: never announced again.
    private(set) var dismissed: Set<Meeting.ID> = []
    /// For the clock.
    var next: Meeting? { Meeting.next(upcoming, at: .now) }
    /// Kept alive, because without a store there are no notifications of changes.
    private var calendar: CalendarReader?
    private var task: Task<Void, Never>?

    /// Never asks for access.
    func start() {
        // The day changes with the Mac asleep too: then it is posted when it wakes up.
        for name in [Notification.Name.EKEventStoreChanged, .NSCalendarDayChanged] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
        refresh()
    }

    func join(_ meeting: Meeting) {
        guard let url = meeting.joinURL else { return }
        NSWorkspace.shared.open(url)
        dismiss(meeting)
    }

    func dismiss(_ meeting: Meeting) { dismissed.insert(meeting.id) }

    func requestAccess() {
        Task {
            _ = try? await EKEventStore().requestFullAccessToEvents()
            refresh()
        }
    }

    func refresh() {
        task?.cancel()
        access = switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined: .notAsked
        case .fullAccess: .allowed
        default: .denied
        }
        guard access == .allowed else {
            calendar = nil
            upcoming = []
            accounts = []
            return
        }
        // A store created before the access was granted stays empty.
        let calendar = calendar ?? CalendarReader()
        self.calendar = calendar
        let hidden = Preferences.shared.hiddenCalendars
        task = Task {
            let accounts = await calendar.accounts()
            let meetings = await calendar.today(hidden: hidden)
            guard !Task.isCancelled else { return }
            self.accounts = accounts
            upcoming = meetings
            // Ended meetings leave without a change in the calendar.
            while let end = upcoming.map(\.end).min() {
                try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
                guard !Task.isCancelled else { return }
                upcoming.removeAll { $0.countdown(at: .now) == nil }
            }
        }
    }
}

/// Off the main thread: reading a big calendar is slow.
private actor CalendarReader {
    private let store = EKEventStore()

    func accounts() -> [CalendarAccount] {
        Dictionary(grouping: store.calendars(for: .event)) { $0.source?.sourceIdentifier ?? "" }
            .map { id, calendars in
                CalendarAccount(
                    id: id,
                    name: calendars.first?.source?.title ?? "Other",
                    calendars: calendars
                        .map { .init(id: $0.calendarIdentifier, title: $0.title, color: Color($0)) }
                        .sorted { ($0.title, $0.id) < ($1.title, $1.id) })
            }
            .sorted { ($0.name, $0.id) < ($1.name, $1.id) }
    }

    func today(hidden: Set<String>) -> [Meeting] {
        let now = Date.now
        guard !Task.isCancelled else { return [] }
        let calendars = store.calendars(for: .event)
        guard let shown = CalendarAccount.shown(calendars.map(\.calendarIdentifier), hidden: hidden) else { return [] }
        let events = store.events(matching: store.predicateForEvents(
            withStart: now, end: CalendarEvent.windowEnd(from: now), calendars: calendars.filter { shown.contains($0.calendarIdentifier) }))
        return CalendarEvent.upcoming(events.map(CalendarEvent.init), at: now)
    }
}

private nonisolated extension Color {
    init(_ calendar: EKCalendar) { self = calendar.cgColor.map { Color(cgColor: $0) } ?? .gray }
}

private nonisolated extension CalendarEvent {
    init(_ event: EKEvent) {
        let title = event.title ?? ""
        meeting = Meeting(
            id: .init(event: event.eventIdentifier ?? event.calendarItemIdentifier, start: event.startDate),
            title: title.isEmpty ? "Untitled" : title,
            start: event.startDate,
            end: event.endDate,
            joinURL: JoinLink.find(url: event.url, location: event.location, notes: event.notes),
            color: event.calendar.map { Color($0) } ?? .gray)
        isAllDay = event.isAllDay
        isCancelled = event.status == .canceled
        isDeclined = event.attendees?.contains { $0.isCurrentUser && $0.participantStatus == .declined } ?? false
    }
}
