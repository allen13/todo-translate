# Unit Testing Guide for Ohana Note

## Overview

This guide establishes testing requirements and patterns for the Ohana Note codebase, with focus on Swift Data models, FoundationModels integration, and CloudKit compatibility.

## Testing Philosophy

### 1. Test Coverage Requirements

- **Models**: 100% coverage for all accessor methods and business logic
- **Services**: 80%+ coverage for public methods
- **ViewModels**: 80%+ coverage for business logic
- **Views**: Snapshot tests for critical UI states

### 2. What to Test

✅ **Must Test**:
- Model accessor methods (`title(for:)`, `notes(for:)`)
- Fallback logic (EN → ZH)
- Service CRUD operations
- Translation generation logic (mocked)
- CloudKit compatibility (optional relationships, default values)

❌ **Don't Test**:
- SwiftUI view rendering (use snapshot tests instead)
- Apple frameworks (Swift Data, CloudKit)
- Third-party dependencies

## Model Testing Patterns

### Testing Translation Accessors

```swift
import XCTest
@testable import ohana_note

final class TodoItemTests: XCTestCase {

    // MARK: - Translation Accessor Tests

    func testTitleForEnglish() {
        let todo = TodoItem()
        todo.titleEN = "Buy milk"
        todo.titleZH = "买牛奶"

        XCTAssertEqual(todo.title(for: "en"), "Buy milk")
    }

    func testTitleForChinese() {
        let todo = TodoItem()
        todo.titleEN = "Buy milk"
        todo.titleZH = "买牛奶"

        XCTAssertEqual(todo.title(for: "zh"), "买牛奶")
    }

    func testTitleFallbackToEnglish() {
        let todo = TodoItem()
        todo.titleEN = "Buy milk"
        todo.titleZH = ""

        // Unknown language should fall back to English
        XCTAssertEqual(todo.title(for: "es"), "Buy milk")
    }

    func testTitleFallbackToChinese() {
        let todo = TodoItem()
        todo.titleEN = ""
        todo.titleZH = "买牛奶"

        // Should fall back to Chinese when English is empty
        XCTAssertEqual(todo.title(for: "es"), "买牛奶")
    }

    func testTitleWithAdditionalTranslation() {
        let todo = TodoItem()
        todo.titleEN = "Buy milk"
        todo.titleZH = "买牛奶"

        let spanishTranslation = Translation(languageCode: "es", title: "Comprar leche", todoItem: todo)
        todo.additionalTranslations = [spanishTranslation]

        XCTAssertEqual(todo.title(for: "es"), "Comprar leche")
    }

    // MARK: - Setter Tests

    func testSetTitleForEnglish() {
        let todo = TodoItem()
        todo.setTitle("Buy eggs", for: "en")

        XCTAssertEqual(todo.titleEN, "Buy eggs")
    }

    func testSetTitleForChinese() {
        let todo = TodoItem()
        todo.setTitle("买鸡蛋", for: "zh")

        XCTAssertEqual(todo.titleZH, "买鸡蛋")
    }

    func testSetTitleForAdditionalLanguage() {
        let todo = TodoItem()
        todo.setTitle("Comprar huevos", for: "es")

        XCTAssertNotNil(todo.additionalTranslations)
        XCTAssertEqual(todo.additionalTranslations?.count, 1)
        XCTAssertEqual(todo.additionalTranslations?.first?.languageCode, "es")
        XCTAssertEqual(todo.additionalTranslations?.first?.title, "Comprar huevos")
    }

    func testSetTitleUpdatesLastModified() {
        let todo = TodoItem()
        let beforeDate = Date()

        todo.setTitle("New title", for: "en")

        XCTAssertGreaterThanOrEqual(todo.lastModifiedDate, beforeDate)
    }

    // MARK: - CloudKit Compatibility Tests

    func testAllPropertiesHaveDefaultValues() {
        let todo = TodoItem()

        // All string properties should have empty string defaults
        XCTAssertEqual(todo.titleEN, "")
        XCTAssertEqual(todo.titleZH, "")
        XCTAssertEqual(todo.notesEN, "")
        XCTAssertEqual(todo.notesZH, "")
        XCTAssertEqual(todo.createdByUserId, "")
        XCTAssertEqual(todo.createdByName, "")

        // Numeric properties should have zero defaults
        XCTAssertEqual(todo.priority, 0)

        // Boolean properties should have false defaults
        XCTAssertEqual(todo.isCompleted, false)

        // Dates should have values
        XCTAssertNotNil(todo.createdDate)
        XCTAssertNotNil(todo.lastModifiedDate)
    }

    func testRelationshipsAreOptional() {
        let todo = TodoItem()

        // All relationships can be nil
        todo.subtasks = nil
        todo.additionalTranslations = nil
        todo.parentList = nil

        // Should not crash
        XCTAssertNil(todo.subtasks)
        XCTAssertNil(todo.additionalTranslations)
        XCTAssertNil(todo.parentList)
    }

    // MARK: - Initialization Tests

    func testInitWithTitle() {
        let todo = TodoItem(title: "Test", notes: "Notes", priority: 2)

        XCTAssertEqual(todo.titleEN, "Test")
        XCTAssertEqual(todo.titleZH, "Test") // Should copy to both languages
        XCTAssertEqual(todo.notesEN, "Notes")
        XCTAssertEqual(todo.notesZH, "Notes")
        XCTAssertEqual(todo.priority, 2)
    }
}
```

### Testing Relationships

```swift
final class TodoListTests: XCTestCase {
    var modelContext: ModelContext!

    override func setUp() async throws {
        let schema = Schema([TodoItem.self, TodoList.self, Translation.self, Subtask.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])

        modelContext = container.mainContext
    }

    override func tearDown() {
        modelContext = nil
    }

    func testAddItemToList() {
        let list = TodoList(name: "Shopping")
        let todo = TodoItem(title: "Buy milk")

        if list.items == nil {
            list.items = []
        }
        list.items?.append(todo)
        todo.parentList = list

        XCTAssertEqual(list.items?.count, 1)
        XCTAssertEqual(todo.parentList?.id, list.id)
    }

    func testCascadeDelete() throws {
        let list = TodoList(name: "Shopping")
        let todo = TodoItem(title: "Buy milk")

        list.items = [todo]
        todo.parentList = list

        modelContext.insert(list)
        modelContext.insert(todo)
        try modelContext.save()

        // Delete list should cascade to todos
        modelContext.delete(list)

        // Todo should be deleted too (cascade)
        let descriptor = FetchDescriptor<TodoItem>()
        let todos = try modelContext.fetch(descriptor)

        XCTAssertEqual(todos.count, 0)
    }
}
```

## Service Testing Patterns

### Testing MultilingualTodoService

Since FoundationModels requires iOS 26+ and on-device models, we need to mock the AI session:

```swift
import XCTest
@testable import ohana_note

// Mock protocol for testing
protocol SessionProtocol {
    func respond<T: Generable>(to prompt: String, generating type: T.Type) async throws -> Response<T>
}

// Mock session for testing
class MockSession: SessionProtocol {
    var mockResponse: Any?

    func respond<T: Generable>(to prompt: String, generating type: T.Type) async throws -> Response<T> {
        guard let response = mockResponse as? T else {
            throw MockError.noMockConfigured
        }
        return Response(content: response)
    }

    enum MockError: Error {
        case noMockConfigured
    }
}

final class MultilingualTodoServiceTests: XCTestCase {
    var modelContext: ModelContext!
    var service: MultilingualTodoService!

    override func setUp() async throws {
        let schema = Schema([TodoItem.self, Translation.self, Subtask.self, TodoList.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])

        modelContext = container.mainContext
        service = MultilingualTodoService(modelContext: modelContext)
    }

    func testServiceInitialization() {
        XCTAssertNotNil(service)
        XCTAssertFalse(service.isGenerating)
        XCTAssertNil(service.error)
    }

    // Note: Actual AI testing requires device with iOS 26+
    // These tests verify the service structure and error handling

    func testErrorWhenSessionNotInitialized() async {
        do {
            try await service.createMultilingualTodo(from: "Test", inLanguage: "en")
            XCTFail("Should throw notInitialized error")
        } catch {
            XCTAssertTrue(error is MultilingualTodoService.ServiceError)
        }
    }
}
```

### Testing with Swift Data

```swift
final class TodoServiceTests: XCTestCase {
    var modelContext: ModelContext!

    override func setUp() async throws {
        let schema = Schema([TodoItem.self, Translation.self, Subtask.self, TodoList.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])

        modelContext = container.mainContext
    }

    func testCreateTodo() throws {
        let todo = TodoItem(title: "Test todo", priority: 1)

        modelContext.insert(todo)
        try modelContext.save()

        let descriptor = FetchDescriptor<TodoItem>()
        let todos = try modelContext.fetch(descriptor)

        XCTAssertEqual(todos.count, 1)
        XCTAssertEqual(todos.first?.titleEN, "Test todo")
    }

    func testUpdateTodo() throws {
        let todo = TodoItem(title: "Original")

        modelContext.insert(todo)
        try modelContext.save()

        todo.titleEN = "Updated"
        try modelContext.save()

        let descriptor = FetchDescriptor<TodoItem>()
        let todos = try modelContext.fetch(descriptor)

        XCTAssertEqual(todos.first?.titleEN, "Updated")
    }

    func testDeleteTodo() throws {
        let todo = TodoItem(title: "To delete")

        modelContext.insert(todo)
        try modelContext.save()

        modelContext.delete(todo)
        try modelContext.save()

        let descriptor = FetchDescriptor<TodoItem>()
        let todos = try modelContext.fetch(descriptor)

        XCTAssertEqual(todos.count, 0)
    }

    func testQueryWithPredicate() throws {
        let todo1 = TodoItem(title: "Active", priority: 1)
        let todo2 = TodoItem(title: "Completed", priority: 2)
        todo2.isCompleted = true

        modelContext.insert(todo1)
        modelContext.insert(todo2)
        try modelContext.save()

        let descriptor = FetchDescriptor<TodoItem>(
            predicate: #Predicate { !$0.isCompleted }
        )
        let activeTodos = try modelContext.fetch(descriptor)

        XCTAssertEqual(activeTodos.count, 1)
        XCTAssertEqual(activeTodos.first?.titleEN, "Active")
    }
}
```

## Testing Utilities

### Model Factory

Create test helpers for consistent model creation:

```swift
// TestHelpers/ModelFactory.swift
enum ModelFactory {
    static func createTodo(
        titleEN: String = "Test Todo",
        titleZH: String = "测试待办",
        priority: Int = 0,
        isCompleted: Bool = false
    ) -> TodoItem {
        let todo = TodoItem()
        todo.titleEN = titleEN
        todo.titleZH = titleZH
        todo.priority = priority
        todo.isCompleted = isCompleted
        return todo
    }

    static func createList(
        nameEN: String = "Test List",
        nameZH: String = "测试列表",
        withItems count: Int = 0
    ) -> TodoList {
        let list = TodoList()
        list.nameEN = nameEN
        list.nameZH = nameZH

        if count > 0 {
            list.items = (0..<count).map { i in
                createTodo(titleEN: "Todo \(i)", titleZH: "待办\(i)")
            }
        }

        return list
    }
}

// Usage in tests
func testListWithItems() {
    let list = ModelFactory.createList(withItems: 5)
    XCTAssertEqual(list.items?.count, 5)
}
```

### Test Extensions

```swift
// TestHelpers/XCTestCase+ModelContext.swift
extension XCTestCase {
    func createInMemoryModelContext() throws -> ModelContext {
        let schema = Schema([
            TodoItem.self,
            Translation.self,
            Subtask.self,
            TodoList.self,
            FamilyMember.self
        ])

        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])

        return container.mainContext
    }
}

// Usage
func testSomething() throws {
    let context = try createInMemoryModelContext()
    // Use context
}
```

## Testing Checklist

Before marking a feature complete:

### Model Tests
- [ ] All accessor methods tested (`title(for:)`, `notes(for:)`)
- [ ] All setter methods tested
- [ ] Fallback logic tested (EN → ZH)
- [ ] Additional translation support tested
- [ ] CloudKit compatibility verified (optional relationships, defaults)
- [ ] Initialization tested
- [ ] Relationship cascade tested

### Service Tests
- [ ] Initialization tested
- [ ] Error handling tested
- [ ] CRUD operations tested
- [ ] Edge cases tested (nil values, empty strings)
- [ ] State management tested (isGenerating, error)

### Integration Tests
- [ ] Swift Data persistence tested
- [ ] Query predicates tested
- [ ] Sorting tested
- [ ] Delete cascades tested

## Test Naming Conventions

```swift
// Format: test<MethodName><Scenario><ExpectedResult>

func testTitleForEnglishReturnsEnglishValue() { }
func testTitleForUnknownLanguageFallsBackToEnglish() { }
func testSetTitleForSpanishCreatesAdditionalTranslation() { }
func testDeleteListCascadesToItems() { }
```

## Running Tests

```bash
# Run all tests
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note -destination 'platform=iOS Simulator,name=iPhone 15 Pro'

# Run specific test class
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note -destination 'platform=iOS Simulator,name=iPhone 15 Pro' -only-testing:ohana-noteTests/TodoItemTests

# Run specific test method
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note -destination 'platform=iOS Simulator,name=iPhone 15 Pro' -only-testing:ohana-noteTests/TodoItemTests/testTitleForEnglish

# Run with coverage
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note -destination 'platform=iOS Simulator,name=iPhone 15 Pro' -enableCodeCoverage YES
```

## Coverage Goals

- **Models**: 100% (critical for data integrity)
- **Services**: 80%+ (business logic)
- **ViewModels**: 80%+ (presentation logic)
- **Overall**: 70%+ minimum

## CI/CD Integration

Tests should run on:
- Every commit (via pre-commit hook)
- Pull requests (CI pipeline)
- Before deployment (release gate)

See `.claude/hooks/test-coverage.sh` for automated coverage checking.
