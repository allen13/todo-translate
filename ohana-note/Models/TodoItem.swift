//
//  TodoItem.swift
//  ohana-note
//
//  Created by Claude Code
//

import Foundation
import SwiftData

@Model
final class TodoItem {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var isCompleted: Bool = false
    var completedDate: Date? = nil
    var dueDate: Date? = nil
    var priority: Int = 0 // 0: low, 1: medium, 2: high

    // Primary language (creator's language)
    var primaryLanguage: String = "en"

    // Default inline translations (EN + ZH always generated)
    var titleEN: String = ""
    var titleZH: String = ""
    var notesEN: String = ""
    var notesZH: String = ""

    // Assignment
    var assignedToUserId: String? = nil
    var assignedToName: String? = nil

    // Metadata
    var createdByUserId: String = ""
    var createdByName: String = ""
    var lastModifiedDate: Date = Date()

    // Additional translations (for user-configured languages)
    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []

    // Relationships (must be optional for CloudKit)
    @Relationship(deleteRule: .cascade, inverse: \Subtask.parent)
    var subtasks: [Subtask]? = []

    @Relationship(inverse: \TodoList.items)
    var parentList: TodoList?

    init(
        title: String = "",
        notes: String = "",
        priority: Int = 0,
        dueDate: Date? = nil,
        primaryLanguage: String = "en"
    ) {
        self.titleEN = title
        self.titleZH = title
        self.notesEN = notes
        self.notesZH = notes
        self.priority = priority
        self.dueDate = dueDate
        self.primaryLanguage = primaryLanguage
    }

    // Smart accessors with fallback logic: requested language → English → Chinese
    func title(for language: String) -> String {
        switch language {
        case "en": return titleEN
        case "zh": return titleZH
        default:
            if let translation = additionalTranslations?.first(where: { $0.languageCode == language }) {
                return translation.title
            }
            // Fallback: English first, then Chinese
            return titleEN.isEmpty ? titleZH : titleEN
        }
    }

    func notes(for language: String) -> String {
        switch language {
        case "en": return notesEN
        case "zh": return notesZH
        default:
            if let translation = additionalTranslations?.first(where: { $0.languageCode == language }) {
                return translation.notes
            }
            // Fallback: English first, then Chinese
            return notesEN.isEmpty ? notesZH : notesEN
        }
    }

    func setTitle(_ title: String, for language: String) {
        switch language {
        case "en": titleEN = title
        case "zh": titleZH = title
        default:
            if let existing = additionalTranslations?.first(where: { $0.languageCode == language }) {
                existing.title = title
                existing.lastModified = Date()
            } else {
                let translation = Translation(languageCode: language, title: title, todoItem: self)
                if additionalTranslations == nil {
                    additionalTranslations = []
                }
                additionalTranslations?.append(translation)
            }
        }
        lastModifiedDate = Date()
    }

    func setNotes(_ notes: String, for language: String) {
        switch language {
        case "en": notesEN = notes
        case "zh": notesZH = notes
        default:
            if let existing = additionalTranslations?.first(where: { $0.languageCode == language }) {
                existing.notes = notes
                existing.lastModified = Date()
            } else {
                let translation = Translation(languageCode: language, notes: notes, todoItem: self)
                if additionalTranslations == nil {
                    additionalTranslations = []
                }
                additionalTranslations?.append(translation)
            }
        }
        lastModifiedDate = Date()
    }

    /// Check if translation exists for a given language
    func hasTranslation(for language: String) -> Bool {
        switch language {
        case "en": return !titleEN.isEmpty
        case "zh": return !titleZH.isEmpty
        default:
            return additionalTranslations?.contains(where: { $0.languageCode == language }) ?? false
        }
    }
}
