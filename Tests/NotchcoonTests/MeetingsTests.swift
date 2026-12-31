import Foundation
import Testing
@testable import Notchcoon

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func meeting(_ title: String = "Standup", from start: TimeInterval, to end: TimeInterval, event: String = "same", hasLink: Bool = true) -> Meeting {
    Meeting(id: .init(event: event, start: now + start), title: title, start: now + start, end: now + end,
            joinURL: hasLink ? URL(string: "https://meet.google.com/abc-defg-hij") : nil, color: .red)
}

struct MeetingTests {
    @Test(arguments: [
        (0, "now"), (1, "in 1 min"), (59, "in 1 min"), (60, "in 1 min"), (61, "in 2 min"), (59 * 60, "in 59 min"),
        (59 * 60 + 1, "in 1 h"), (60 * 60, "in 1 h"), (125 * 60, "in 2 h 5 min"), (-60, "now"), (-1799, "now"),
        (-1800, nil), (-4000, nil),
    ] as [(TimeInterval, String?)])
    func countdown(start: TimeInterval, text: String?) {
        #expect(meeting(from: start, to: start + 1800).countdown(at: now) == text)
    }

    @Test func nearMeansWithinTheHourOrInProgress() {
        #expect(meeting(from: 3600, to: 7200).isNear(at: now))
        #expect(!meeting(from: 3601, to: 7200).isNear(at: now))
        #expect(meeting(from: -7200, to: 1).isNear(at: now))
        #expect(!meeting(from: -7200, to: 0).isNear(at: now))
    }

    @Test func aLongBlockDoesNotHideTheNextMeeting() {
        let block = meeting("Focus", from: -7200, to: 7200)
        let soon = meeting("Soon", from: 300, to: 900)
        let started = meeting("Started", from: -60, to: 900)
        let later = meeting("Later", from: 7000, to: 9000)
        #expect(Meeting.next([block, soon], at: now) == soon)
        #expect(Meeting.next([block, started, soon], at: now) == started)
        #expect(Meeting.next([block, later], at: now) == block)
        #expect(Meeting.next([later], at: now) == later)
        #expect(Meeting.next([], at: now) == nil)
    }

    @Test(arguments: [
        (61, 1800, true, false), (60, 1800, true, true), (0, 1800, true, true), (-299, 1800, true, true), (-300, 1800, true, false),
        // Without a link, only until a minute after.
        (61, 1800, false, false), (60, 1800, false, true), (0, 1800, false, true), (-59, 1800, false, true), (-60, 1800, false, false),
        // Short ones leave when they end.
        (-119, 120, true, true), (-120, 120, true, false), (-29, 30, false, true), (-30, 30, false, false),
    ] as [(TimeInterval, TimeInterval, Bool, Bool)])
    func announcedAroundTheStart(start: TimeInterval, length: TimeInterval, hasLink: Bool, isAnnounced: Bool) {
        let meeting = meeting(from: start, to: start + length, hasLink: hasLink)
        #expect(Meeting.toAnnounce([meeting], at: now, dismissed: []) == (isAnnounced ? meeting : nil))
        #expect(Meeting.toAnnounce([meeting], at: now, dismissed: [meeting.id]) == nil)
    }

    @Test func announcesOneMeetingAtATime() {
        let first = meeting("First", from: 30, to: 1800, event: "a")
        let second = meeting("Second", from: 30, to: 1800, event: "b")
        let started = meeting("Started", from: -200, to: 1800, event: "c")
        let all = [started, first, second]
        #expect(Meeting.toAnnounce(all, at: now, dismissed: []) == first)
        #expect(Meeting.toAnnounce(all, at: now, dismissed: [first.id]) == second)
        #expect(Meeting.toAnnounce(all, at: now, dismissed: [first.id, second.id]) == started)
        #expect(Meeting.toAnnounce(all, at: now, dismissed: Set(all.map(\.id))) == nil)
    }

    @Test func theOnesWithALinkGoFirst() {
        let quiet = meeting("Dentist", from: 0, to: 1800, event: "a", hasLink: false)
        let big = meeting("Standup", from: -240, to: 1800, event: "b")
        #expect(Meeting.toAnnounce([quiet, big], at: now, dismissed: []) == big)
        #expect(Meeting.toAnnounce([quiet, big], at: now, dismissed: [big.id]) == quiet)
    }

    @Test func aKindThatIsOffDoesNotHideTheOther() {
        let quiet = meeting("Dentist", from: 0, to: 1800, event: "a", hasLink: false)
        let big = meeting("Standup", from: 0, to: 1800, event: "b")
        #expect(Meeting.toAnnounce([quiet, big], at: now, dismissed: [], withLink: false) == quiet)
        #expect(Meeting.toAnnounce([quiet, big], at: now, dismissed: [], withoutLink: false) == big)
        // Never as the other kind.
        #expect(Meeting.toAnnounce([big], at: now, dismissed: [], withLink: false) == nil)
        #expect(Meeting.toAnnounce([quiet], at: now, dismissed: [], withoutLink: false) == nil)
    }

    @Test func dismissedForGood() {
        let meetings = Meetings()
        let meeting = meeting(from: 30, to: 1800)
        meetings.dismiss(meeting)
        #expect(Meeting.toAnnounce([meeting], at: now, dismissed: meetings.dismissed) == nil)
    }

    @Test func readsTheNextHourAcrossMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        let midnight = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 16)))
        #expect(CalendarEvent.windowEnd(from: midnight - 600, calendar: calendar) == midnight + 3000)
        #expect(CalendarEvent.windowEnd(from: midnight - 7200, calendar: calendar) == midnight)
    }

    @Test func onlyMeetingsStillToAttendSortedByStart() {
        let events = [
            CalendarEvent(meeting: meeting("Later", from: 600, to: 900)),
            CalendarEvent(meeting: meeting("All day", from: -600, to: 900), isAllDay: true),
            CalendarEvent(meeting: meeting("Cancelled", from: 60, to: 900), isCancelled: true),
            CalendarEvent(meeting: meeting("Declined", from: 60, to: 900), isDeclined: true),
            CalendarEvent(meeting: meeting("Ended", from: -600, to: 0)),
            CalendarEvent(meeting: meeting("Soon", from: 60, to: 900)),
            CalendarEvent(meeting: meeting("In progress", from: -600, to: 60)),
        ]
        let upcoming = CalendarEvent.upcoming(events, at: now)
        #expect(upcoming.map(\.title) == ["In progress", "Soon", "Later"])
        #expect(Set(upcoming.map(\.id)).count == 3)
    }
}

struct CalendarAccountTests {
    @Test(arguments: [
        ([], ["home", "work"]), (["work"], ["home"]), (["removed"], ["home", "work"]), (["work", "removed"], ["home"]),
        (["home", "work"], nil), (["home", "work", "removed"], nil),
    ] as [(Set<String>, Set<String>?)])
    func hiddenCalendarsAreNotRead(hidden: Set<String>, shown: Set<String>?) {
        #expect(CalendarAccount.shown(["home", "work"], hidden: hidden) == shown)
    }

    @Test func withoutCalendarsNothingIsRead() {
        #expect(CalendarAccount.shown([], hidden: []) == nil)
    }
}

struct JoinLinkTests {
    private func find(_ notes: String) -> String? {
        JoinLink.find(url: nil, location: nil, notes: notes)?.absoluteString
    }

    @Test(arguments: [
        "https://zoom.us/j/123?pwd=abc", "https://us02web.zoom.us/j/123", "https://meet.google.com/abc-defg-hij",
        "https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0?context=%7b%7d",
        "https://teams.live.com/meet/123", "https://acme.webex.com/acme/j.php?MTID=1", "https://whereby.com/room",
        "https://meet.jit.si/Room", "https://facetime.apple.com/join#v=1&p=2", "https://app.slack.com/huddle/T1/C1",
        "HTTPS://ZOOM.US/j/123",
    ])
    func acceptsKnownServices(link: String) {
        #expect(find("Join here: \(link).\nThanks")?.lowercased() == link.lowercased())
    }

    @Test(arguments: [
        "http://zoom.us/j/1", "https://zoom.us@evil.com/j/1", "https://zoom.us:pass@evil.com/j/1", "https://evil.com@zoom.us/j/1",
        "https://@zoom.us/j/1", "https://zoom.us.evil.com/j/1", "https://evilzoom.us/j/1", "https://evil.com/zoom.us/j/1",
        "https://evil.com/?u=https://zoom.us/j/1", "https://evil.com#.zoom.us/j/1", "https://evil.com\\@zoom.us/j/1",
        "https://evil.com\\.zoom.us/j/1", "https://evil.com%2F.zoom.us/j/1", "https://evil.com%23.zoom.us/j/1",
        "https://zoom.us。evil.com/j/1", "https://zооm.us/j/1", "https://zoom.us:8443/j/1", "https://zoom.us", "https://zoom.us/",
        "https://meet.google.com/linkredirect?dest=https://evil.com", "https://meet.google.com/%6CinkRedirect?dest=https://evil.com",
        "https://app.slack.com/client/T1/C1", "https://slack.com/huddle/T1", "javascript:alert('https')", "zoom.us/j/1", "",
    ])
    func rejectsEverythingElse(link: String) {
        #expect(find(link) == nil)
        #expect(JoinLink.find(url: URL(string: link), location: link, notes: nil) == nil)
    }

    @Test func readsLinksInsideHTML() {
        #expect(find(#"<a href="https://zoom.us/j/1?pwd=a&amp;from=b">https://zoom.us/j/1</a>"#) == "https://zoom.us/j/1?pwd=a&from=b")
        #expect(find("Teams&lt;https://teams.live.com/meet/1&gt;&nbsp;") == "https://teams.live.com/meet/1")
        #expect(find("https://zoom.us/j/1&nbsp;or call") == "https://zoom.us/j/1")
        #expect(find("[https://zoom.us/j/1](https://zoom.us/j/1)") == "https://zoom.us/j/1")
    }

    @Test func prefersTheLinkThatJoins() {
        #expect(find("https://zoom.us/u/abc https://zoom.us/j/1") == "https://zoom.us/j/1")
        #expect(find("https://teams.microsoft.com/meetingOptions/?id=1 https://teams.microsoft.com/l/meetup-join/1")
            == "https://teams.microsoft.com/l/meetup-join/1")
        #expect(find("https://zoom.us/u/abc") == "https://zoom.us/u/abc")
        let zoom = URL(string: "https://zoom.us/j/1")
        #expect(JoinLink.find(url: URL(string: "https://acme.com/event"), location: "https://zoom.us/j/1", notes: "https://zoom.us/j/2") == zoom)
        #expect(JoinLink.find(url: zoom, location: "https://zoom.us/j/2", notes: nil) == zoom)
    }
}
