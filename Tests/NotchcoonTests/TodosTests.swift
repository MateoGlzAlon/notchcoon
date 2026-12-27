import Foundation
import Testing
@testable import Notchcoon

struct TodosTests {
    private func withDefaults(_ body: (UserDefaults) throws -> Void) throws {
        let suite = "notchcoon-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    @Test func areStillThereAfterQuitting() throws {
        try withDefaults { defaults in
            let todos = Todos(defaults: defaults)
            todos.edit()
            todos.draft.title = "  "
            todos.save()
            #expect(todos.items.isEmpty && todos.isEditing)
            todos.draft = Todo(title: " Pay rent ", notes: "Account 1234", due: Todo.day(1))
            todos.save()
            // Return pressed twice.
            todos.save()
            let first = try #require(todos.items.first)
            #expect(todos.items.count == 1 && first.title == "Pay rent" && !todos.isEditing)
            todos.edit(first)
            todos.draft.notes = "Account 5678"
            todos.save()
            todos.toggleDone(first)

            let again = Todos(defaults: defaults)
            #expect(again.items == todos.items && again.items.count == 1)
            #expect(again.items[0].notes == "Account 5678" && again.items[0].isDone)
            again.remove(first)
            #expect(Todos(defaults: defaults).items.isEmpty)
        }
    }

    @Test func keepsAListItCannotRead() throws {
        try withDefaults { defaults in
            defaults.set(Data("newer format".utf8), forKey: "todos")
            let todos = Todos(defaults: defaults)
            todos.edit()
            todos.draft.title = "New"
            todos.save()
            #expect(defaults.data(forKey: "unreadableTodos") == Data("newer format".utf8))
        }
    }

    @Test func sortsAndCountsDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        let night = Date(timeIntervalSince1970: 1_798_325_700)  // 23:55 in Madrid
        for days in [-1, 0, 1, 120] {
            #expect(Todo(due: Todo.day(days, after: night, calendar: calendar)).daysLeft(from: night, calendar: calendar) == days)
        }
        let late = Todo(title: "late", due: Todo.day(-1)), someday = Todo(title: "someday"), soon = Todo(title: "soon", due: Todo.day(1))
        let done = Todo(title: "done", due: Todo.day(-5), isDone: true)
        #expect([done, someday, soon, late].sorted(by: Todo.comesFirst).map(\.title) == ["late", "soon", "someday", "done"])
    }

    @Test func givesTheKeyboardBackOnce() throws {
        try withDefaults { defaults in
            let todos = Todos(defaults: defaults)
            var changes: [Bool] = []
            todos.onFormChange = { changes.append($0) }
            todos.isFormShown = true
            todos.isTyping = true
            todos.isFormShown = false
            // The view goes away after the panel closed: another field may have the keyboard by then.
            todos.isFormShown = false
            #expect(changes == [true, false] && !todos.isTyping)
        }
    }
}
