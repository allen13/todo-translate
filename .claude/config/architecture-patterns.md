# Architecture Patterns Reference

This document provides detailed patterns for implementing features in Ohana Note. Following these patterns ensures UI stability and testability.

## ViewModel Pattern

### When to Create a ViewModel

Create a ViewModel when the view has ANY of these:
- Async operations (network, AI, CloudKit)
- Complex state beyond simple bindings
- Business logic that should be testable
- Multiple sheet presentations

### ViewModel Template

```swift
import SwiftUI
import SwiftData

@MainActor
final class [Name]ViewModel: ObservableObject {
    
    // MARK: - State
    
    enum State: Equatable {
        case idle
        case loading
        case success
        case error(String)
    }
    
    @Published private(set) var state: State = .idle
    
    // MARK: - User Input
    
    @Published var inputField: String = ""
    
    // MARK: - Dependencies
    
    private let todoService: MultilingualTodoService
    private let modelContext: ModelContext
    
    // MARK: - Computed Properties
    
    var canSubmit: Bool {
        !inputField.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && state != .loading
    }
    
    var isLoading: Bool {
        state == .loading
    }
    
    var errorMessage: String? {
        if case .error(let message) = state {
            return message
        }
        return nil
    }
    
    // MARK: - Init
    
    init(todoService: MultilingualTodoService, modelContext: ModelContext) {
        self.todoService = todoService
        self.modelContext = modelContext
    }
    
    // MARK: - Actions
    
    /// Performs the main action. Returns true on success.
    func submit() async -> Bool {
        guard canSubmit else { return false }
        
        state = .loading
        
        do {
            // Perform async work
            try await performWork()
            state = .success
            return true
        } catch {
            state = .error(error.localizedDescription)
            return false
        }
    }
    
    /// Resets the ViewModel to initial state.
    func reset() {
        state = .idle
        inputField = ""
    }
    
    // MARK: - Private
    
    private func performWork() async throws {
        // Implementation
    }
}
```

### ViewModel in View

```swift
struct MyView: View {
    @StateObject private var viewModel: MyViewModel
    let onComplete: () -> Void
    
    init(
        todoService: MultilingualTodoService,
        modelContext: ModelContext,
        onComplete: @escaping () -> Void
    ) {
        _viewModel = StateObject(wrappedValue: MyViewModel(
            todoService: todoService,
            modelContext: modelContext
        ))
        self.onComplete = onComplete
    }
    
    var body: some View {
        Form {
            TextField("Input", text: $viewModel.inputField)
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Submit") {
                    Task {
                        if await viewModel.submit() {
                            onComplete()
                        }
                    }
                }
                .disabled(!viewModel.canSubmit)
            }
        }
        .overlay {
            if viewModel.isLoading {
                ProgressView()
            }
        }
        .alert("Error", isPresented: .constant(viewModel.errorMessage != nil)) {
            Button("OK") { viewModel.reset() }
        } message: {
            if let error = viewModel.errorMessage {
                Text(error)
            }
        }
    }
}
```

---

## Sheet Presentation Pattern

### NavigationState Class

```swift
import SwiftUI
import CloudKit

// MARK: - Sheet Destinations

enum SheetDestination: Identifiable, Equatable {
    case createList
    case createTodo(TodoList?)
    case editTodo(TodoItem)
    case listDetail(TodoList)
    case share(CKShare?, TodoList)
    
    var id: String {
        switch self {
        case .createList:
            return "createList"
        case .createTodo(let list):
            return "createTodo-\(list?.id.uuidString ?? "default")"
        case .editTodo(let todo):
            return "editTodo-\(todo.id)"
        case .listDetail(let list):
            return "listDetail-\(list.id)"
        case .share(_, let list):
            return "share-\(list.id)"
        }
    }
    
    static func == (lhs: SheetDestination, rhs: SheetDestination) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Navigation State

@MainActor
final class NavigationState: ObservableObject {
    @Published var activeSheet: SheetDestination?
    @Published var path = NavigationPath()
    
    func present(_ sheet: SheetDestination) {
        activeSheet = sheet
    }
    
    func dismiss() {
        activeSheet = nil
    }
}
```

### Using NavigationState in Parent View

```swift
struct TodoListsView: View {
    @StateObject private var navigationState = NavigationState()
    @EnvironmentObject var todoService: MultilingualTodoService
    @Environment(\.modelContext) private var modelContext
    
    var body: some View {
        NavigationStack(path: $navigationState.path) {
            List {
                // Content
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("New List") {
                            navigationState.present(.createList)
                        }
                        Button("New Todo") {
                            navigationState.present(.createTodo(nil))
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(item: $navigationState.activeSheet) { destination in
                sheetContent(for: destination)
            }
        }
    }
    
    @ViewBuilder
    private func sheetContent(for destination: SheetDestination) -> some View {
        switch destination {
        case .createList:
            CreateTodoListView(onComplete: { navigationState.dismiss() })
        case .createTodo(let list):
            TodoCreationView(
                todoList: list,
                todoService: todoService,
                modelContext: modelContext,
                onComplete: { navigationState.dismiss() }
            )
        case .editTodo(let todo):
            TodoDetailView(
                todo: todo,
                onComplete: { navigationState.dismiss() }
            )
        case .listDetail(let list):
            TodoListDetailView(
                todoList: list,
                onComplete: { navigationState.dismiss() }
            )
        case .share(let share, let list):
            CloudSharingView(share: share, todoList: list)
        }
    }
}
```

---

## Error Handling Pattern

### ModelContext Extension

```swift
import SwiftData

extension ModelContext {
    /// Saves the context and returns a Result indicating success or failure.
    /// Always logs errors for debugging.
    @discardableResult
    func saveWithResult() -> Result<Void, Error> {
        do {
            try save()
            return .success(())
        } catch {
            print("❌ ModelContext save failed: \(error)")
            return .failure(error)
        }
    }
    
    /// Saves the context, calling the error handler on failure.
    func save(onError: (Error) -> Void) {
        switch saveWithResult() {
        case .success:
            break
        case .failure(let error):
            onError(error)
        }
    }
}
```

### Using in ViewModel

```swift
func saveTodo() {
    todo.lastModifiedDate = Date()
    
    modelContext.save { error in
        self.state = .error("Failed to save: \(error.localizedDescription)")
    }
}
```

---

## Complete Example: Todo Creation Flow

### TodoCreationViewModel

```swift
import SwiftUI
import SwiftData

@MainActor
final class TodoCreationViewModel: ObservableObject {
    
    // MARK: - State
    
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
    
    var canCreate: Bool {
        !todoText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && state != .creating
    }
    
    var isCreating: Bool {
        state == .creating
    }
    
    var errorMessage: String? {
        if case .error(let message) = state {
            return message
        }
        return nil
    }
    
    var effectiveDueDate: Date? {
        hasDueDate ? dueDate : nil
    }
    
    // MARK: - Init
    
    init(todoService: MultilingualTodoService, modelContext: ModelContext) {
        self.todoService = todoService
        self.modelContext = modelContext
    }
    
    // MARK: - Actions
    
    /// Creates a new todo with AI translations.
    /// - Parameters:
    ///   - list: Optional parent list for the todo
    ///   - language: User's preferred language for input detection
    /// - Returns: True if creation succeeded
    func createTodo(for list: TodoList?, language: String) async -> Bool {
        guard canCreate else { return false }
        
        let trimmedText = todoText.trimmingCharacters(in: .whitespacesAndNewlines)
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
            state = .success
            return true
        } catch {
            state = .error(error.localizedDescription)
            return false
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
```

### TodoCreationView

```swift
import SwiftUI

struct TodoCreationView: View {
    @StateObject private var viewModel: TodoCreationViewModel
    @EnvironmentObject var languagePreference: LanguagePreference
    
    let todoList: TodoList?
    let onComplete: () -> Void
    
    init(
        todoList: TodoList?,
        todoService: MultilingualTodoService,
        modelContext: ModelContext,
        onComplete: @escaping () -> Void
    ) {
        _viewModel = StateObject(wrappedValue: TodoCreationViewModel(
            todoService: todoService,
            modelContext: modelContext
        ))
        self.todoList = todoList
        self.onComplete = onComplete
    }
    
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(
                        languagePreference.preferredLanguage == "zh" ? "输入待办事项..." : "Enter todo...",
                        text: $viewModel.todoText,
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                }
                
                Section {
                    Toggle(isOn: $viewModel.hasDueDate) {
                        Label(
                            languagePreference.preferredLanguage == "zh" ? "截止日期" : "Due Date",
                            systemImage: "calendar"
                        )
                    }
                    
                    if viewModel.hasDueDate {
                        DatePicker(
                            "",
                            selection: Binding(
                                get: { viewModel.dueDate ?? Date() },
                                set: { viewModel.dueDate = $0 }
                            ),
                            displayedComponents: [.date, .hourAndMinute]
                        )
                    }
                }
            }
            .navigationTitle(languagePreference.preferredLanguage == "zh" ? "新建待办" : "New Todo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(languagePreference.preferredLanguage == "zh" ? "取消" : "Cancel") {
                        onComplete()
                    }
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button(languagePreference.preferredLanguage == "zh" ? "创建" : "Create") {
                        Task {
                            if await viewModel.createTodo(
                                for: todoList,
                                language: languagePreference.preferredLanguage
                            ) {
                                onComplete()
                            }
                        }
                    }
                    .disabled(!viewModel.canCreate)
                }
            }
            .overlay {
                if viewModel.isCreating {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    ProgressView()
                        .scaleEffect(1.5)
                        .tint(.white)
                }
            }
            .alert(
                languagePreference.preferredLanguage == "zh" ? "错误" : "Error",
                isPresented: .constant(viewModel.errorMessage != nil)
            ) {
                Button("OK") {
                    viewModel.state = .idle
                }
            } message: {
                if let error = viewModel.errorMessage {
                    Text(error)
                }
            }
        }
    }
}
```

---

## Anti-Patterns to Avoid

### 1. Multiple Sheet State Booleans

```swift
// ❌ NEVER DO THIS
@State private var showSheet1 = false
@State private var showSheet2 = false
@State private var showSheet3 = false

.sheet(isPresented: $showSheet1) { ... }
.sheet(isPresented: $showSheet2) { ... }
.sheet(isPresented: $showSheet3) { ... }
```

### 2. Task.sleep() for Timing

```swift
// ❌ NEVER DO THIS
Task {
    try await someAsyncWork()
    try? await Task.sleep(nanoseconds: 100_000_000)
    dismiss()
}
```

### 3. Silent Error Swallowing

```swift
// ❌ NEVER DO THIS
try? modelContext.save()  // Error lost forever

// ❌ ALSO BAD
do {
    try modelContext.save()
} catch {
    // Empty catch - error ignored
}
```

### 4. Direct Service Calls in Views

```swift
// ❌ NEVER DO THIS
struct MyView: View {
    @EnvironmentObject var service: SomeService
    
    var body: some View {
        Button("Do Thing") {
            Task {
                try await service.doThing()  // Hard to test, no state management
            }
        }
    }
}
```

### 5. Boolean State for Loading/Error

```swift
// ❌ NEVER DO THIS
@Published var isLoading = false
@Published var hasError = false
@Published var errorMessage = ""

// Can get into invalid states like isLoading=true AND hasError=true
```

---

## Checklist for New Features

Before implementing a new feature, verify you have:

- [ ] Created a ViewModel with explicit State enum
- [ ] Used `@Published private(set)` for state
- [ ] Added `onComplete` callback to child views
- [ ] Used SheetDestination for any sheet presentations
- [ ] Implemented proper error handling with saveWithResult()
- [ ] Added tests for the ViewModel
- [ ] No Task.sleep() calls in Views
- [ ] No try? without error logging
