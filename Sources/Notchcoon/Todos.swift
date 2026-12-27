import Foundation
import Observation

nonisolated struct Todo: Codable, Identifiable, Equatable {
    var id = UUID()
    var title = ""
    var notes = ""
    /// Only the day counts. Kept at noon, so it is the same day in nearby time zones.
    var due: Date?
    var isDone = false

    static func day(_ days: Int, after now: Date = .now, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .day, value: days, to: now).flatMap { calendar.date(bySettingHour: 12, minute: 0, second: 0, of: $0) }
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

    func remove(_ todo: Todo) { items.removeAll { $0.id == todo.id } }
}
