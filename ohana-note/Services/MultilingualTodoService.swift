//
//  MultilingualTodoService.swift
//  ohana-note
//
//  Created by Claude Code
//

import Combine
import Foundation
import FoundationModels
import SwiftData

@MainActor
class MultilingualTodoService: ObservableObject {
    private let modelContext: ModelContext
    var session: LanguageModelSession?

    @Published var isGenerating = false
    @Published var error: Error?
    @Published var isAvailable = true

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func initialize() async {
        if #available(iOS 26.0, *) {
            await initializeSession()
        }
    }

    // MARK: - FoundationModels AI Methods

    @available(iOS 26.0, *)
    private func initializeSession() async {
        session = LanguageModelSession()
        isAvailable = true
        print("FoundationModels initialized successfully")
    }

    @available(iOS 26.0, *)
    private func createMultilingualTodoWithAI(
        prompt: String,
        language: String,
        dueDate: Date?,
        assignedToUserId: String?,
        assignedToName: String?,
        todoList: TodoList? = nil
    ) async throws {
        guard let session = session else {
            throw ServiceError.notInitialized
        }

        isGenerating = true
        defer { isGenerating = false }

        let fullPrompt = """
        Create a todo item from this user input (in \(language)): \(prompt)

        TITLE: Provide DIRECT, LITERAL translation of the user's input.
        - Do NOT expand "apple" into "Purchase some apples"
        - Keep it short and exact
        - Examples:
          * Input: "apple" → EN: "apple", ZH: "苹果"
          * Input: "买牛奶" → EN: "buy milk", ZH: "买牛奶"

        NOTES: Generate a SHORT helpful description (1-2 sentences max).
        - Add context or suggestions
        - Keep it concise and practical
        - Examples:
          * For "apple": "Pick up fresh apples from the store"
          * For "买牛奶": "记得买新鲜牛奶" / "Remember to buy fresh milk"

        For Chinese, use Simplified Chinese characters (简体中文).
        """

        let response = try await session.respond(
            to: fullPrompt,
            generating: DefaultTranslationGeneration.self
        )

        let gen = response.content

        // Create todo with default translations (EN + ZH)
        let todo = TodoItem(primaryLanguage: language)
        todo.titleEN = gen.titleEN
        todo.titleZH = gen.titleZH
        todo.notesEN = gen.notesEN
        todo.notesZH = gen.notesZH
        todo.priority = gen.priority
        todo.dueDate = dueDate
        todo.assignedToUserId = assignedToUserId
        todo.assignedToName = assignedToName

        // Set the parent list relationship
        todo.parentList = todoList

        // Debug logging
        print("🔍 Creating todo: '\(todo.titleEN)' for list: '\(todoList?.name(for: "en") ?? "nil")'")
        print("🔍 List ID: \(todoList?.id.uuidString ?? "nil")")

        modelContext.insert(todo)
        try modelContext.save()

        print("✅ Todo saved successfully. ParentList: \(todo.parentList?.id.uuidString ?? "nil")")
    }

    @available(iOS 26.0, *)
    private func addTranslationWithAI(for todo: TodoItem, language: String) async throws {
        guard let session = session else {
            throw ServiceError.notInitialized
        }

        isGenerating = true
        defer { isGenerating = false }

        let prompt = """
        Translate this todo item to \(language):

        English Title: \(todo.titleEN)
        English Notes: \(todo.notesEN)
        Chinese Title: \(todo.titleZH)
        Chinese Notes: \(todo.notesZH)

        IMPORTANT: Provide DIRECT, LITERAL translation only. Do NOT add extra words or context.
        - Keep the exact same meaning and length as the original
        - Just translate word-for-word
        """

        let response = try await session.respond(
            to: prompt,
            generating: SingleLanguageTranslation.self
        )

        todo.setTitle(response.content.title, for: language)
        todo.setNotes(response.content.notes, for: language)

        try modelContext.save()
    }

    @available(iOS 26.0, *)
    private func regenerateTranslationsWithAI(for todo: TodoItem, sourceLanguage: String) async throws {
        guard let session = session else {
            throw ServiceError.notInitialized
        }

        isGenerating = true
        defer { isGenerating = false }

        let sourceTitle = todo.title(for: sourceLanguage)
        let sourceNotes = todo.notes(for: sourceLanguage)

        let prompt = """
        Translate this todo item from \(sourceLanguage) to both English and Chinese (Simplified):

        Title: \(sourceTitle)
        Notes: \(sourceNotes)

        IMPORTANT: Provide DIRECT, LITERAL translations only. Do NOT add extra words or context.
        - Keep the exact same meaning and length as the original
        - Do NOT expand or interpret the original text
        - Just translate word-for-word

        For Chinese, use Simplified Chinese characters.
        """

        let response = try await session.respond(
            to: prompt,
            generating: DefaultTranslationGeneration.self
        )

        let gen = response.content

        // Update translations (preserve source language)
        if sourceLanguage != "en" {
            todo.titleEN = gen.titleEN
            todo.notesEN = gen.notesEN
        }
        if sourceLanguage != "zh" {
            todo.titleZH = gen.titleZH
            todo.notesZH = gen.notesZH
        }

        try modelContext.save()
    }

    // MARK: - Generation Structures

    @available(iOS 26.0, *)
    @Generable
    struct DefaultTranslationGeneration {
        @Guide(description: "Direct literal translation of user input as title in English - keep it short and exact")
        let titleEN: String

        @Guide(description: "Direct literal translation of user input as title in Chinese Simplified - keep it short and exact")
        let titleZH: String

        @Guide(description: "Short helpful description (1-2 sentences) with context in English")
        let notesEN: String

        @Guide(description: "Short helpful description (1-2 sentences) with context in Chinese Simplified")
        let notesZH: String

        @Guide(description: "Priority level: 0 (low), 1 (medium), 2 (high)", .range(0...2))
        let priority: Int
    }

    @available(iOS 26.0, *)
    @Generable
    struct SingleLanguageTranslation {
        @Guide(description: "Direct literal translation of title - same length and meaning as original, no expansion")
        let title: String

        @Guide(description: "Direct literal translation of notes - same length and meaning as original, no expansion")
        let notes: String
    }

    // MARK: - Todo Creation

    func createMultilingualTodo(
        from prompt: String,
        inLanguage language: String,
        dueDate: Date? = nil,
        assignedToUserId: String? = nil,
        assignedToName: String? = nil,
        todoList: TodoList? = nil
    ) async throws {
        if #available(iOS 26.0, *) {
            try await createMultilingualTodoWithAI(
                prompt: prompt,
                language: language,
                dueDate: dueDate,
                assignedToUserId: assignedToUserId,
                assignedToName: assignedToName,
                todoList: todoList
            )
        } else {
            throw ServiceError.notInitialized
        }
    }

    // MARK: - Additional Translation

    /// Generate additional translation for a specific language (if user enables it)
    func addTranslation(for todo: TodoItem, language: String) async throws {
        guard session != nil else {
            throw ServiceError.notInitialized
        }

        if #available(iOS 26.0, *) {
            try await addTranslationWithAI(for: todo, language: language)
        } else {
            throw ServiceError.notInitialized
        }
    }

    // MARK: - Regenerate Translations

    /// Regenerate translations for a todo (useful when user edits in one language)
    func regenerateTranslations(for todo: TodoItem, sourceLanguage: String) async throws {
        guard session != nil else {
            throw ServiceError.notInitialized
        }

        if #available(iOS 26.0, *) {
            try await regenerateTranslationsWithAI(for: todo, sourceLanguage: sourceLanguage)
        } else {
            throw ServiceError.notInitialized
        }
    }

    // MARK: - Batch Operations

    /// Add a new language to all todos in a list (batch operation)
    func addLanguageToList(_ list: TodoList, language: String) async throws {
        guard let items = list.items else { return }

        for todo in items {
            try await addTranslation(for: todo, language: language)
        }
    }

    /// Ensure all todos have translations for the specified language.
    /// Uses batched processing to avoid concurrent AI overload.
    /// - Parameters:
    ///   - todos: The todos to check and translate.
    ///   - language: The target language.
    ///   - batchSize: Number of concurrent translations per batch (default: 5).
    func ensureTranslationsExist(
        for todos: [TodoItem],
        language: String,
        batchSize: Int = 5
    ) async {
        guard session != nil else { return }

        // Filter to only todos needing translation
        let todosNeedingTranslation = todos.filter { todo in
            guard !todo.hasTranslation(for: language) else { return false }

            // Determine source language
            let sourceLanguage: String
            if language == "en" {
                sourceLanguage = "zh"
            } else if language == "zh" {
                sourceLanguage = "en"
            } else {
                sourceLanguage = "en"
            }

            return todo.hasTranslation(for: sourceLanguage)
        }

        guard !todosNeedingTranslation.isEmpty else { return }

        print("📝 Batch translating \(todosNeedingTranslation.count) todos to \(language)")

        // Process in batches
        for batch in todosNeedingTranslation.chunked(into: batchSize) {
            await withTaskGroup(of: Void.self) { group in
                for todo in batch {
                    group.addTask {
                        await self.translateTodoSafely(todo, to: language)
                    }
                }
            }

            // Small pause between batches to avoid overwhelming the AI
            if batch.count == batchSize {
                try? await Task.sleep(for: .milliseconds(100))
            }
        }

        print("✅ Batch translation complete")
    }

    /// Safely translates a single todo, catching any errors.
    private func translateTodoSafely(_ todo: TodoItem, to language: String) async {
        // Determine source language
        let sourceLanguage: String
        if language == "en" {
            sourceLanguage = "zh"
        } else if language == "zh" {
            sourceLanguage = "en"
        } else {
            sourceLanguage = "en"
        }

        do {
            if #available(iOS 26.0, *) {
                try await regenerateTranslationsWithAI(for: todo, sourceLanguage: sourceLanguage)
            }
        } catch {
            print("Failed to generate translation for todo \(todo.id): \(error)")
        }
    }

    // MARK: - Errors

    enum ServiceError: LocalizedError {
        case notInitialized
        case generationFailed

        var errorDescription: String? {
            switch self {
            case .notInitialized:
                return "AI translation service not initialized"
            case .generationFailed:
                return "Failed to generate translations"
            }
        }
    }
}
