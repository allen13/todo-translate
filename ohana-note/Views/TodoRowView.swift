//
//  TodoRowView.swift
//  ohana-note
//
//  Created by Claude Code
//

import SwiftUI
import SwiftData

struct TodoRowView: View {
    @Bindable var todo: TodoItem
    @EnvironmentObject var languagePreference: LanguagePreference

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                todo.isCompleted.toggle()
                if todo.isCompleted {
                    todo.completedDate = Date()
                } else {
                    todo.completedDate = nil
                }
            } label: {
                Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(todo.isCompleted ? .green : .secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(todo.title(for: languagePreference.preferredLanguage))
                    .font(.body)
                    .strikethrough(todo.isCompleted)
                    .foregroundStyle(todo.isCompleted ? .secondary : .primary)

                if !todo.notes(for: languagePreference.preferredLanguage).isEmpty {
                    Text(todo.notes(for: languagePreference.preferredLanguage))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                HStack(spacing: 12) {
                    if let dueDate = todo.dueDate {
                        Label(
                            dueDate.formatted(date: .abbreviated, time: .shortened),
                            systemImage: "calendar"
                        )
                        .font(.caption)
                        .foregroundStyle(dueDate < Date() && !todo.isCompleted ? .red : .secondary)
                    }

                    if let assignedName = todo.assignedToName {
                        Label(assignedName, systemImage: "person")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    @Previewable @State var languagePreference = LanguagePreference()

    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: TodoItem.self, configurations: config)

    let todo = TodoItem(title: "Buy groceries", notes: "Milk, eggs, bread", priority: 1)
    todo.titleZH = "购买杂货"
    todo.notesZH = "牛奶、鸡蛋、面包"
    todo.dueDate = Date().addingTimeInterval(3600)

    container.mainContext.insert(todo)

    return List {
        TodoRowView(todo: todo)
            .environmentObject(languagePreference)
    }
    .modelContainer(container)
}
