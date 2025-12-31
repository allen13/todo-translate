# Unit Testing Guide for Ohana Note

## Testing Philosophy

### Coverage Requirements

- **Models**: 100% coverage for all accessor methods and business logic
- **Services**: 80%+ coverage for public methods
- **ViewModels**: 80%+ coverage for business logic
- **Overall**: 70%+ minimum

### What to Test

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

    // MARK: - CloudKit Compatibility Tests

    func testAllPropertiesHaveDefaultValues() {
        let todo = TodoItem()
        XCTAssertEqual(todo.titleEN, "")
        XCTAssertEqual(todo.titleZH, "")
        XCTAssertEqual(todo.isCompleted, false)
        XCTAssertNotNil(todo.createdDate)
    }

    func testRelationshipsAreOptional() {
        let todo = TodoItem()
        todo.subtasks = nil
        todo.additionalTranslations = nil
        todo.parentList = nil
        XCTAssertNil(todo.subtasks)
    }
}
```

### Testing with Swift Data (In-Memory)

```swift
final class TodoListTests: XCTestCase {
    var modelContext: ModelContext!

    override func setUp() async throws {
        let schema = Schema([TodoItem.self, TodoList.self, Translation.self, Subtask.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        modelContext = container.mainContext
    }

    func testCascadeDelete() throws {
        let list = TodoList(name: "Shopping")
        let todo = TodoItem(title: "Buy milk")
        list.items = [todo]
        todo.parentList = list

        modelContext.insert(list)
        try modelContext.save()

        modelContext.delete(list)

        let descriptor = FetchDescriptor<TodoItem>()
        let todos = try modelContext.fetch(descriptor)
        XCTAssertEqual(todos.count, 0) // Cascade deleted
    }
}
```

## Service Testing (Mocked FoundationModels)

```swift
// Mock protocol for testing
protocol SessionProtocol {
    func respond<T: Generable>(to prompt: String, generating type: T.Type) async throws -> Response<T>
}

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
    func testErrorWhenSessionNotInitialized() async {
        let service = MultilingualTodoService(modelContext: modelContext)
        do {
            try await service.createMultilingualTodo(from: "Test", inLanguage: "en")
            XCTFail("Should throw notInitialized error")
        } catch {
            XCTAssertTrue(error is MultilingualTodoService.ServiceError)
        }
    }
}
```

## Test Utilities

### Model Factory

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
```

### XCTestCase Extension

```swift
// TestHelpers/XCTestCase+ModelContext.swift
extension XCTestCase {
    func createInMemoryModelContext() throws -> ModelContext {
        let schema = Schema([
            TodoItem.self, Translation.self, Subtask.self,
            TodoList.self, FamilyMember.self
        ])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        return container.mainContext
    }
}
```

## Test Naming Convention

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
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro'

# Run specific test class
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
  -only-testing:ohana-noteTests/TodoItemTests

# Run with coverage
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note \
  -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
  -enableCodeCoverage YES
```

## Testing Checklist

### Model Tests
- [ ] All accessor methods tested (`title(for:)`, `notes(for:)`)
- [ ] All setter methods tested
- [ ] Fallback logic tested (EN → ZH)
- [ ] CloudKit compatibility verified (optional relationships, defaults)
- [ ] Relationship cascade tested

### Service Tests
- [ ] Initialization tested
- [ ] Error handling tested
- [ ] CRUD operations tested
- [ ] State management tested (isGenerating, error)
