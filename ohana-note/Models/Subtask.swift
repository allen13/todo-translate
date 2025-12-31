//
//  Subtask.swift
//  ohana-note
//
//  Created by Claude Code
//

import Foundation
import SwiftData

@Model
final class Subtask {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var isCompleted: Bool = false
    var primaryLanguage: String = "en"

    // Default inline translations (EN + ZH)
    var titleEN: String = ""
    var titleZH: String = ""

    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []

    var parent: TodoItem?

    init(title: String = "", primaryLanguage: String = "en", parent: TodoItem? = nil) {
        self.titleEN = title
        self.titleZH = title
        self.primaryLanguage = primaryLanguage
        self.parent = parent
    }

    func title(for language: String) -> String {
        switch language {
        case "en": return titleEN
        case "zh": return titleZH
        default:
            if let translation = additionalTranslations?.first(where: { $0.languageCode == language }) {
                return translation.title
            }
            return titleEN.isEmpty ? titleZH : titleEN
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
                let translation = Translation(languageCode: language, title: title, subtask: self)
                if additionalTranslations == nil {
                    additionalTranslations = []
                }
                additionalTranslations?.append(translation)
            }
        }
    }
}
