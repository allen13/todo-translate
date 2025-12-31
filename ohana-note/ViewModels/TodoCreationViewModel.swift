import Combine
import SwiftData
import SwiftUI

/// ViewModel for todo creation with AI translation support.
/// Manages the creation flow state and handles all async operations.
@MainActor
final class TodoCreationViewModel: ObservableObject {

    // MARK: - State

    /// Represents the current state of the todo creation process.
    enum State: Equatable {
        case idle
        case creating
        case success
        case error(String)
    }

    @Published private(set) var state: State = .idle

    // MARK: - User Input

    @Published var todoText: String = ""
    @Published var dueDate: Date?
    @Published var hasDueDate: Bool = false
    @Published var priority: Int = 0

    // MARK: - Dependencies

    private let todoService: MultilingualTodoService
    private let modelContext: ModelContext

    // MARK: - Computed Properties

    /// Whether the todo can be created.
    /// Returns false if text is empty/whitespace or if already creating.
    var canCreate: Bool {
        !todoText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && state != .creating
    }

    /// Whether the creation is in progress.
    var isCreating: Bool {
        state == .creating
    }

    /// The error message if in error state, nil otherwise.
    var errorMessage: String? {
        if case .error(let message) = state {
            return message
        }
        return nil
    }

    /// The effective due date (nil if toggle is off).
    var effectiveDueDate: Date? {
        hasDueDate ? (dueDate ?? Date()) : nil
    }

    /// Whether AI translation is available.
    var isAIAvailable: Bool {
        todoService.isAvailable
    }

    // MARK: - Init

    /// Creates a new TodoCreationViewModel.
    /// - Parameters:
    ///   - todoService: The multilingual todo service for AI translations.
    ///   - modelContext: The SwiftData model context for persistence.
    init(todoService: MultilingualTodoService, modelContext: ModelContext) {
        self.todoService = todoService
        self.modelContext = modelContext
    }

    // MARK: - Actions

    /// Creates a new todo with AI translations.
    ///
    /// - Parameters:
    ///   - list: Optional parent list for the todo.
    ///   - language: User's preferred language for input detection.
    /// - Returns: True if creation succeeded, false otherwise.
    func createTodo(for list: TodoList?, language: String) async -> Bool {
        guard canCreate else { return false }

        let trimmedText = todoText.trimmingCharacters(in: .whitespacesAndNewlines)

        print("🎯 TodoCreationViewModel: Creating todo '\(trimmedText)' for list: \(list?.name(for: "en") ?? "nil")")

        state = .creating

        do {
            try await todoService.createMultilingualTodo(
                from: trimmedText,
                inLanguage: language,
                dueDate: effectiveDueDate,
                assignedToUserId: nil,
                assignedToName: nil,
                todoList: list
            )

            print("✅ TodoCreationViewModel: Todo created successfully")
            state = .success
            return true
        } catch {
            print("❌ TodoCreationViewModel: Creation failed: \(error)")
            state = .error(error.localizedDescription)
            return false
        }
    }

    /// Clears the error state and returns to idle.
    func clearError() {
        if case .error = state {
            state = .idle
        }
    }

    /// Resets the view model to initial state for reuse.
    func reset() {
        state = .idle
        todoText = ""
        dueDate = nil
        hasDueDate = false
        priority = 0
    }
}
