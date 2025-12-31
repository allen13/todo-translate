//
//  TodoList.swift
//  ohana-note
//
//  Created by Claude Code
//

import Foundation
import SwiftData

@Model
final class TodoList {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var colorHex: String = "#007AFF"
    var isDefault: Bool = false
    var primaryLanguage: String = "en"

    // Default inline translations (EN + ZH)
    var nameEN: String = ""
    var nameZH: String = ""

    // Sharing metadata
    var shareRecordID: String? = nil
    var zoneID: String? = nil // Custom zone ID for CloudKit sharing
    var isOwned: Bool = true
    var isShared: Bool = false

    @Relationship(deleteRule: .cascade)
    var items: [TodoItem]? = []

    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []

    init(
        name: String = "",
        colorHex: String = "#007AFF",
        isDefault: Bool = false,
        primaryLanguage: String = "en"
    ) {
        self.nameEN = name
        self.nameZH = name
        self.colorHex = colorHex
        self.isDefault = isDefault
        self.primaryLanguage = primaryLanguage
    }

    func name(for language: String) -> String {
        switch language {
        case "en": return nameEN
        case "zh": return nameZH
        default:
            if let translation = additionalTranslations?.first(where: { $0.languageCode == language }) {
                return translation.title
            }
            return nameEN.isEmpty ? nameZH : nameEN
        }
    }

    func setName(_ name: String, for language: String) {
        switch language {
        case "en": nameEN = name
        case "zh": nameZH = name
        default:
            if let existing = additionalTranslations?.first(where: { $0.languageCode == language }) {
                existing.title = name
                existing.lastModified = Date()
            } else {
                let translation = Translation(languageCode: language, title: name, todoList: self)
                if additionalTranslations == nil {
                    additionalTranslations = []
                }
                additionalTranslations?.append(translation)
            }
        }
    }
}
