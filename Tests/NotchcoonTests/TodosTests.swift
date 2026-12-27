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

    @Test func bringsBackWhatWasDeleted() throws {
        try withDefaults { defaults in
            let todos = Todos(defaults: defaults)
            for title in ["Milk", "Rent", "Call"] {
                todos.edit()
                todos.draft.title = title
                todos.save()
            }
            todos.toggleDone(todos.items[0])
            todos.toggleDone(todos.items[1])
            let before = Set(todos.items.map(\.id))
            todos.removeDone()
            #expect(todos.items.map(\.title) == ["Call"])
            todos.undoRemove()
            // Pressed twice, it must not bring them back twice.
            todos.undoRemove()
            #expect(todos.items.count == 3 && Set(todos.items.map(\.id)) == before)
            #expect(Todos(defaults: defaults).items == todos.items)
            // Deleted one after the other, all come back.
            todos.remove(todos.items[0])
            todos.remove(todos.items[0])
            todos.undoRemove()
            #expect(Set(todos.items.map(\.id)) == before)
            todos.remove(todos.items[0])
            todos.forgetRemoved()
            todos.undoRemove()
            #expect(todos.items.count == 2)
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

    @Test func readsListsSavedBeforeThereWereTimes() throws {
        try withDefaults { defaults in
            defaults.set(Data(#"[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","title":"Old","notes":"","due":800000000,"isDone":false}]"#.utf8), forKey: "todos")
            #expect(Todos(defaults: defaults).items.map(\.title) == ["Old"])
        }
    }

    @Test func dueAtATime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Madrid"))
        let now = Date(timeIntervalSince1970: 1_798_311_900)  // Saturday 26 December, 20:05 in Madrid
        func text(_ todo: Todo) -> String? { todo.dueText(at: now, calendar: calendar, hourCycle: .zeroToTwentyThree) }
        var todo = Todo(due: now + 1500, hasTime: true)
        #expect(text(todo) == "Today 20:30")
        // The day changes and the time stays.
        todo.move(to: 1, after: now, calendar: calendar)
        #expect(text(todo) == "Tomorrow 20:30")
        todo.due = now - 300
        #expect(text(todo) == "Late · Today 20:00")
        todo.isDone = true
        #expect(text(todo) == "Today 20:00")
        var new = Todo()
        new.addTime(now: now, calendar: calendar)
        #expect(text(new) == "Today 23:59")
        // A time already chosen stays.
        new.due = now + 1500
        new.addTime(now: now, calendar: calendar)
        #expect(text(new) == "Today 20:30")
        var tomorrow = Todo(due: Todo.day(1, after: now, calendar: calendar))
        tomorrow.addTime(now: now, calendar: calendar)
        #expect(text(tomorrow) == "Tomorrow 23:59")
        // Without a time it is not late until the day is over.
        #expect(text(Todo(due: Todo.day(0, after: now, calendar: calendar))) == "Today")
        #expect(text(Todo(due: Todo.day(-1, after: now, calendar: calendar))) == "Late · Fri 25 Dec")
        #expect(text(Todo(due: Todo.day(6, after: now, calendar: calendar))) == "Fri, 1 Jan 2027")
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
