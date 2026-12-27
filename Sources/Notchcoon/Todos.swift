import Foundation
import Observation

nonisolated struct Todo: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var notes = ""
    /// Without a time only the day counts, and it is kept at noon to be the same day in nearby time zones.
    var due: Date?
    /// Nil in the lists saved before there were times.
    var hasTime: Bool?
    var isDone = false

    static func day(_ days: Int, after now: Date = .now, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .day, value: days, to: now).flatMap { calendar.date(bySettingHour: 12, minute: 0, second: 0, of: $0) }
    }

    /// Moves it to a day, at the same time if it has one.
    mutating func move(to days: Int, after now: Date = .now, calendar: Calendar = .current) {
        let day = Self.day(days, after: now, calendar: calendar)
        guard hasTime == true, let day, let due else { return self.due = day }
        let time = calendar.dateComponents([.hour, .minute], from: due)
        self.due = calendar.date(bySettingHour: time.hour ?? 12, minute: time.minute ?? 0, second: 0, of: day)
    }

    /// The end of the day already chosen, or of today.
    mutating func addTime(now: Date = .now, calendar: Calendar = .current) {
        guard hasTime != true else { return }
        due = calendar.date(bySettingHour: 23, minute: 59, second: 0, of: due ?? now)
        hasTime = true
    }

    func isLate(at now: Date, calendar: Calendar = .current) -> Bool {
        guard !isDone, let due, let days = daysLeft(from: now, calendar: calendar) else { return false }
        return hasTime == true ? due < now : days < 0
    }

    func dueText(at now: Date, calendar: Calendar = .current, hourCycle: Locale.HourCycle = Locale.current.hourCycle) -> String? {
        guard let due, let days = daysLeft(from: now, calendar: calendar) else { return nil }
        let isOtherYear = !calendar.isDate(due, equalTo: now, toGranularity: .year)
        let day = days == 0 ? "Today" : days == 1 ? "Tomorrow" : ClockText.date(due, showsYear: isOtherYear, timeZone: calendar.timeZone)
        let time = hasTime == true ? " " + ClockText.time(due, hourCycle: hourCycle, timeZone: calendar.timeZone) : ""
        return (isLate(at: now, calendar: calendar) ? "Late · " : "") + day + time
    }

    /// Negative when it is late.
    func daysLeft(from now: Date, calendar: Calendar = .current) -> Int? {
        due.flatMap { calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: $0)).day }
    }

    /// What is left first, and of that what is due sooner.
    static func comesFirst(_ a: Todo, _ b: Todo) -> Bool {
        a.isDone == b.isDone ? (a.due ?? .distantFuture) < (b.due ?? .distantFuture) : b.isDone
    }
}

/// The to-do list. Unlike the clipboard it is saved, and stays after quitting.
@Observable
final class Todos {
    private(set) var items: [Todo] = [] {
        didSet { if let data = try? JSONEncoder().encode(items) { defaults.set(data, forKey: "todos") } }
    }
    /// The ones deleted while the list is open, to bring them back.
    private(set) var removed: [Todo] = []
    /// What the form edits. It survives when the panel closes halfway.
    var draft = Todo()
    private(set) var isEditing = false
    /// The form is on screen, so the panel can take the keyboard.
    var isFormShown = false {
        didSet {
            guard isFormShown != oldValue else { return }
            onFormChange(isFormShown)
            if !isFormShown { isTyping = false }
        }
    }
    /// The panel has the keyboard, and must stay open.
    @ObservationIgnored var isTyping = false
    @ObservationIgnored var onFormChange: (Bool) -> Void = { _ in }
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let data = defaults.data(forKey: "todos") else { return }
        if let saved = try? JSONDecoder().decode([Todo].self, from: data) {
            items = saved
        } else {
            // The next change would write over them.
            defaults.set(data, forKey: "unreadableTodos")
        }
    }

    var canSave: Bool { !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var isNew: Bool { !items.contains { $0.id == draft.id } }

    /// A new one without `todo`.
    func edit(_ todo: Todo = Todo()) {
        draft = todo
        isEditing = true
    }

    func cancel() { isEditing = false }

    func save() {
        guard isEditing, canSave else { return }
        draft.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = items.firstIndex(where: { $0.id == draft.id }) { items[index] = draft } else { items.append(draft) }
        isEditing = false
    }

    func toggleDone(_ todo: Todo) {
        guard let index = items.firstIndex(where: { $0.id == todo.id }) else { return }
        items[index].isDone.toggle()
    }

    func remove(_ todo: Todo) { remove { $0.id == todo.id } }

    func removeDone() { remove(where: \.isDone) }

    private func remove(where isRemoved: (Todo) -> Bool) {
        removed += items.filter(isRemoved)
        items.removeAll(where: isRemoved)
    }

    func undoRemove() {
        items += removed
        removed = []
    }

    func forgetRemoved() { removed = [] }
}
