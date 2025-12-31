//
//  Translation.swift
//  ohana-note
//
//  Created by Claude Code
//

import Foundation
import SwiftData

@Model
final class Translation {
    var id: UUID = UUID()
    var languageCode: String = ""
    var title: String = ""
    var notes: String = ""
    var lastModified: Date = Date()
    var generatedByAI: Bool = true

    // Back-reference to parent (must be optional for CloudKit)
    @Relationship(inverse: \TodoItem.additionalTranslations)
    var todoItem: TodoItem? = nil

    @Relationship(inverse: \Subtask.additionalTranslations)
    var subtask: Subtask? = nil

    @Relationship(inverse: \TodoList.additionalTranslations)
    var todoList: TodoList? = nil

    init(
        languageCode: String,
        title: String = "",
        notes: String = "",
        todoItem: TodoItem? = nil,
        subtask: Subtask? = nil,
        todoList: TodoList? = nil
    ) {
        self.languageCode = languageCode
        self.title = title
        self.notes = notes
        self.todoItem = todoItem
        self.subtask = subtask
        self.todoList = todoList
    }
}
