//
//  ModelFactory.swift
//  ohana-noteTests
//
//  Test utilities for creating model instances
//

import Foundation
@testable import ohana_note

/// Factory for creating test model instances with sensible defaults.
enum ModelFactory {

    // MARK: - TodoItem

    static func createTodo(
        titleEN: String = "Test Todo",
        titleZH: String = "测试待办",
        notesEN: String = "",
        notesZH: String = "",
        priority: Int = 0,
        isCompleted: Bool = false,
        dueDate: Date? = nil,
        primaryLanguage: String = "en"
    ) -> TodoItem {
        let todo = TodoItem(primaryLanguage: primaryLanguage)
        todo.titleEN = titleEN
        todo.titleZH = titleZH
        todo.notesEN = notesEN
        todo.notesZH = notesZH
        todo.priority = priority
        todo.isCompleted = isCompleted
        todo.dueDate = dueDate
        return todo
    }

    // MARK: - TodoList

    static func createList(
        nameEN: String = "Test List",
        nameZH: String = "测试列表",
        colorHex: String = "#007AFF",
        isDefault: Bool = false,
        primaryLanguage: String = "en"
    ) -> TodoList {
        let list = TodoList(
            name: nameEN,
            colorHex: colorHex,
            isDefault: isDefault,
            primaryLanguage: primaryLanguage
        )
        list.nameZH = nameZH
        return list
    }

    /// Creates a list with the specified number of todos.
    static func createListWithTodos(
        nameEN: String = "Test List",
        todoCount: Int
    ) -> TodoList {
        let list = createList(nameEN: nameEN)
        var todos: [TodoItem] = []

        for i in 0..<todoCount {
            let todo = createTodo(
                titleEN: "Todo \(i + 1)",
                titleZH: "待办 \(i + 1)"
            )
            todo.parentList = list
            todos.append(todo)
        }

        list.items = todos
        return list
    }

    // MARK: - Translation

    static func createTranslation(
        languageCode: String = "es",
        title: String = "Test Translation",
        notes: String = ""
    ) -> Translation {
        return Translation(
            languageCode: languageCode,
            title: title,
            notes: notes
        )
    }

    // MARK: - Subtask

    static func createSubtask(
        titleEN: String = "Test Subtask",
        titleZH: String = "测试子任务",
        isCompleted: Bool = false
    ) -> Subtask {
        let subtask = Subtask(title: titleEN)
        subtask.titleZH = titleZH
        subtask.isCompleted = isCompleted
        return subtask
    }

    // MARK: - FamilyMember

    static func createFamilyMember(
        name: String = "Test User",
        preferredLanguage: String = "en",
        appleUserRecordID: String = "test-user-123"
    ) -> FamilyMember {
        return FamilyMember(
            name: name,
            preferredLanguage: preferredLanguage,
            appleUserRecordID: appleUserRecordID
        )
    }
}
