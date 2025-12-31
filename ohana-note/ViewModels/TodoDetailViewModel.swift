import Combine
import SwiftData
import SwiftUI

/// ViewModel for editing todo details with translation regeneration support.
@MainActor
final class TodoDetailViewModel: ObservableObject {

    // MARK: - State

    enum State: Equatable {
        case idle
        case regenerating
        case saving
        case success
        case error(String)
    }

    @Published private(set) var state: State = .idle

    // MARK: - Dependencies

    private let todoService: MultilingualTodoService
    private let modelContext: ModelContext
    let todo: TodoItem

    // MARK: - Computed Properties

    var isRegenerating: Bool {
        state == .regenerating
    }

    var isSaving: Bool {
        state == .saving
    }

    var errorMessage: String? {
        if case .error(let message) = state {
            return message
        }
        return nil
    }

    // MARK: - Init

    init(todo: TodoItem, todoService: MultilingualTodoService, modelContext: ModelContext) {
        self.todo = todo
        self.todoService = todoService
        self.modelContext = modelContext
    }

    // MARK: - Title and Notes Accessors

    func title(for language: String) -> String {
        todo.title(for: language)
    }

    func notes(for language: String) -> String {
        todo.notes(for: language)
    }

    func setTitle(_ title: String, for language: String) {
        todo.setTitle(title, for: language)
    }

    func setNotes(_ notes: String, for language: String) {
        todo.setNotes(notes, for: language)
    }

    // MARK: - Due Date

    var hasDueDate: Bool {
        get { todo.dueDate != nil }
        set {
            if newValue {
                todo.dueDate = todo.dueDate ?? Date()
            } else {
                todo.dueDate = nil
            }
        }
    }

    var dueDate: Date {
        get { todo.dueDate ?? Date() }
        set { todo.dueDate = newValue }
    }

    // MARK: - Completion

    var isCompleted: Bool {
        get { todo.isCompleted }
        set {
            todo.isCompleted = newValue
            if newValue {
                todo.completedDate = Date()
            } else {
                todo.completedDate = nil
            }
        }
    }

    var completedDate: Date? {
        todo.completedDate
    }

    // MARK: - Translations Display

    var titleEN: String { todo.titleEN }
    var titleZH: String { todo.titleZH }
    var primaryLanguage: String { todo.primaryLanguage }
    var createdDate: Date { todo.createdDate }

    // MARK: - Actions

    /// Saves the todo changes.
    func save() {
        state = .saving
        todo.lastModifiedDate = Date()

        switch modelContext.saveWithResult() {
        case .success:
            state = .success
        case .failure(let error):
            state = .error("Failed to save: \(error.localizedDescription)")
        }
    }

    /// Regenerates translations from the specified source language.
    func regenerateTranslations(sourceLanguage: String) async {
        state = .regenerating

        do {
            try await todoService.regenerateTranslations(for: todo, sourceLanguage: sourceLanguage)
            state = .idle
        } catch {
            state = .error("Failed to regenerate translations: \(error.localizedDescription)")
        }
    }

    /// Clears error state.
    func clearError() {
        if case .error = state {
            state = .idle
        }
    }
}
