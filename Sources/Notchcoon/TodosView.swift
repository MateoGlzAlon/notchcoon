import SwiftUI

struct TodosView: View {
    let todos: Todos

    var body: some View {
        if todos.isEditing {
            TodoForm(todos: todos)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("To-dos").font(.ui(13, .semibold))
                    Spacer()
                    if !todos.removed.isEmpty {
                        headerButton("Undo", help: "Bring back what you just deleted", action: todos.undoRemove)
                    }
                    if todos.items.contains(where: \.isDone) {
                        headerButton("Clear done", help: "Delete the to-dos that are done", action: todos.removeDone)
                    }
                    IconButton("New to-do", symbol: "plus", size: 13, area: 22) { todos.edit() }
                }
                .padding(.horizontal, 6)
                .frame(height: 22)
                if todos.items.isEmpty {
                    Notice(text: "Nothing to do", action: ("Add a to-do", { todos.edit() }))
                } else {
                    ScrollView {
                        LazyVStack(spacing: 4) {
                            ForEach(todos.items.sorted(by: Todo.comesFirst), content: row)
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
            .onDisappear(perform: todos.forgetRemoved)
        }
    }

    private func headerButton(_ title: String, help: String, action: @escaping () -> Void) -> some View {
        Button(title) { withAnimation(.smooth(duration: 0.25), action) }
            .buttonStyle(PressStyle())
            .font(.ui(11)).padding(.trailing, 4)
            .help(help)
    }

    private func row(_ todo: Todo) -> some View {
        HStack(spacing: 2) {
            IconButton(todo.isDone ? "Mark as not done" : "Mark as done", symbol: todo.isDone ? "checkmark.circle.fill" : "circle", size: 14) {
                withAnimation(.smooth(duration: 0.25)) { todos.toggleDone(todo) }
            }
            Button { todos.edit(todo) } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(todo.title).font(.ui(12)).strikethrough(todo.isDone).lineLimit(1)
                        if !todo.notes.isEmpty { Text(todo.notes).font(.ui(10)).dimmed().lineLimit(2) }
                    }
                    Spacer(minLength: 0)
                    if let due = todo.dueText(at: .now) {
                        Text(due)
                            .font(.ui(10, .semibold)).fixedSize()
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(.tint.opacity(todo.isLate(at: .now) || todo.daysLeft(from: .now) == 0 ? 0.4 : 0.15), in: .capsule)
                    }
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, 8)
                .contentShape(.rect)
            }
            .buttonStyle(PressStyle())
            .help("Edit")
            IconButton("Delete", symbol: "xmark", size: 10) {
                withAnimation(.smooth(duration: 0.25)) { todos.remove(todo) }
            }
        }
        .padding(.horizontal, 4)
        .opacity(todo.isDone ? 0.55 : 1)
        .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 14, style: .continuous))
    }
}

private struct TodoForm: View {
    @Bindable var todos: Todos
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: sized(8)) {
            HStack(spacing: 8) {
                Text(todos.isNew ? "New to-do" : "Edit to-do").font(.ui(13, .semibold))
                Spacer()
                Button("Cancel", action: todos.cancel)
                Button("Save", action: todos.save).disabled(!todos.canSave)
            }
            field("What to do", text: $todos.draft.title).focused($isFocused)
            field("Description, links, data…", text: $todos.draft.notes, lines: 3)
            HStack(spacing: 8) {
                Button("Today") { todos.draft.move(to: 0) }
                Button("Tomorrow") { todos.draft.move(to: 1) }
                Button("Custom") { todos.draft.addTime() }
                Spacer(minLength: 0)
                if let due = todos.draft.due {
                    let hasTime = todos.draft.hasTime == true
                    // Typed or with its arrows: a calendar would open in another window, outside the panel.
                    DatePicker("Date", selection: Binding { due } set: { todos.draft.due = hasTime ? $0 : Todo.day(0, after: $0) },
                               displayedComponents: hasTime ? [.date, .hourAndMinute] : .date)
                        .datePickerStyle(.stepperField).labelsHidden().fixedSize()
                        .environment(\.locale, ClockText.locale())
                    IconButton(hasTime ? "Remove the time" : "Add a time", symbol: hasTime ? "clock.fill" : "clock", size: 12, area: 22) {
                        if hasTime { (todos.draft.due, todos.draft.hasTime) = (Todo.day(0, after: due), nil) } else { todos.draft.addTime() }
                    }
                    IconButton("Remove the date", symbol: "xmark", size: 10, area: 22) { (todos.draft.due, todos.draft.hasTime) = (nil, nil) }
                } else {
                    Text("No date").font(.ui(10)).dimmed()
                }
            }
        }
        .buttonStyle(.bordered).buttonBorderShape(.capsule)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onExitCommand(perform: todos.cancel)
        .onAppear {
            todos.isFormShown = true
            isFocused = true
        }
        // The keyboard must go back when the card closes too.
        .onDisappear { todos.isFormShown = false }
    }

    private func field(_ name: String, text: Binding<String>, lines: Int = 1) -> some View {
        TextField(name, text: text, prompt: Text(name).foregroundStyle(.foreground.opacity(Style.dimmedOpacity)), axis: lines > 1 ? .vertical : .horizontal)
            .textFieldStyle(.plain)
            .font(.ui(12))
            .lineLimit(lines, reservesSpace: true)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(.foreground.opacity(0.1), in: .rect(cornerRadius: 10, style: .continuous))
            .onSubmit(todos.save)
    }
}
