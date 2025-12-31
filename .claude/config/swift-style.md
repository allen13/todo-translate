# Swift Style Guide for Ohana Note

## Overview

This style guide enforces consistency across the Ohana Note codebase, with special attention to CloudKit compatibility, Swift Data patterns, and multi-language support.

## CloudKit-Specific Rules

### 1. All @Model Classes Must Be Final

```swift
// ✅ CORRECT
@Model
final class TodoItem {
    var title: String = ""
}

// ❌ INCORRECT
@Model
class TodoItem {
    var title: String = ""
}
```

**Reason**: Performance optimization and prevents inheritance issues with Swift Data.

### 2. All Properties Must Have Default Values or Be Optional

```swift
// ✅ CORRECT
@Model
final class TodoItem {
    var title: String = ""
    var dueDate: Date? = nil
    var priority: Int = 0
}

// ❌ INCORRECT
@Model
final class TodoItem {
    var title: String  // Missing default value
    var dueDate: Date  // Non-optional without default
}
```

**Reason**: CloudKit sync requirement. Non-optional properties without defaults cause sync failures.

### 3. All @Relationship Properties Must Be Optional

```swift
// ✅ CORRECT
@Relationship(deleteRule: .cascade)
var subtasks: [Subtask]? = []

// ❌ INCORRECT
@Relationship(deleteRule: .cascade)
var subtasks: [Subtask] = []
```

**Reason**: CloudKit requires optional relationships for proper sync and conflict resolution.

### 4. No Unique Constraints

```swift
// ✅ CORRECT
var email: String = ""

// ❌ INCORRECT
@Attribute(.unique)
var email: String = ""
```

**Reason**: `@Attribute(.unique)` is not supported with CloudKit sync.

## Translation Pattern Rules

### 1. Translation Storage Pattern

For default languages (EN + ZH), use inline properties:

```swift
@Model
final class TodoItem {
    // Default inline translations
    var titleEN: String = ""
    var titleZH: String = ""
    var notesEN: String = ""
    var notesZH: String = ""

    // Additional languages via relationship
    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []
}
```

### 2. Translation Accessor Pattern

All models with translations must implement:

```swift
func title(for language: String) -> String {
    switch language {
    case "en": return titleEN
    case "zh": return titleZH
    default:
        if let translation = additionalTranslations?.first(where: { $0.languageCode == language }) {
            return translation.title
        }
        return titleEN.isEmpty ? titleZH : titleEN // Fallback
    }
}

func setTitle(_ title: String, for language: String) {
    switch language {
    case "en": titleEN = title
    case "zh": titleZH = title
    default:
        // Handle additional translations via relationship
    }
}
```

**Required pattern**: `title(for:)`, `notes(for:)`, `setTitle(_:for:)`, `setNotes(_:for:)`

### 3. Fallback Logic

Always implement fallback chain: requested language → English → Chinese

```swift
// ✅ CORRECT
return titleEN.isEmpty ? titleZH : titleEN

// ❌ INCORRECT
return titleEN // Could be empty, shows blank to user
```

## Naming Conventions

### Properties

- Translation properties: `titleEN`, `titleZH`, `notesEN`, `notesZH` (language code suffix)
- CloudKit metadata: `shareRecordID`, `isOwned`, `cloudKitUserId`
- User metadata: `createdByUserId`, `createdByName`, `assignedToUserId`
- Dates: `createdDate`, `lastModifiedDate`, `completedDate`, `dueDate`

### Methods

- Translation accessors: `title(for:)`, `notes(for:)`, `name(for:)`
- Translation setters: `setTitle(_:for:)`, `setNotes(_:for:)`, `setName(_:for:)`
- Service methods: Descriptive verbs (`createMultilingualTodo`, `regenerateTranslations`)

## FoundationModels Patterns

### 1. @Generable Structs

```swift
@Generable
struct DefaultTranslationGeneration {
    @Guide(description: "Todo title in English")
    let titleEN: String

    @Guide(description: "Todo title in Chinese (Simplified)")
    let titleZH: String

    @Guide(description: "Priority level: 0 (low), 1 (medium), 2 (high)", .range(0...2))
    let priority: Int
}
```

**Rules**:
- Always use `@Guide` with clear descriptions
- Use constraints (`.range()`) when applicable
- Specify "Chinese (Simplified)" explicitly
- Use `let` for all properties (immutable)

### 2. Prompt Engineering

```swift
let prompt = """
Create a todo item with translations in English and Chinese (Simplified).
User's input (in \(language)): \(prompt)

Provide natural, culturally appropriate translations (not literal word-for-word).
Consider cultural context and idiomatic expressions.
For Chinese, use Simplified Chinese characters (简体中文).
"""
```

**Rules**:
- Always specify "Simplified Chinese" (not just "Chinese")
- Request "natural, culturally appropriate" translations
- Specify "not literal word-for-word"
- Include cultural context guidance

### 3. Service Error Handling

```swift
@Published var isGenerating = false
@Published var error: Error?

func createTodo() async throws {
    guard let session = session else {
        throw ServiceError.notInitialized
    }

    isGenerating = true
    defer { isGenerating = false }

    // AI generation here
}
```

**Rules**:
- Always set `isGenerating` flag
- Use `defer` to ensure cleanup
- Check for session initialization
- Publish errors for UI observation

## Code Organization

### File Structure

```
Models/
  - TodoItem.swift
  - Translation.swift
  - Subtask.swift
  - TodoList.swift
  - FamilyMember.swift

Services/
  - MultilingualTodoService.swift
  - LanguagePreference.swift

Views/
  - TodoListView.swift
  - TodoDetailView.swift
  - CreateTodoView.swift
```

### Import Order

```swift
// 1. Foundation frameworks
import Foundation
import SwiftUI

// 2. Apple frameworks
import SwiftData
import CloudKit
import FoundationModels

// 3. Third-party (if any)
// import ThirdParty

// 4. Internal (if needed)
// import OhanaShared
```

## SwiftUI Best Practices

### Environment and State

```swift
struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var languagePreference = LanguagePreference()
    @Query(sort: \TodoItem.createdDate, order: .reverse) private var todos: [TodoItem]
}
```

**Rules**:
- Use `@Environment(\.modelContext)` for Swift Data
- Use `@StateObject` for observable services
- Use `@Query` for Swift Data fetching
- Use `@ObservedObject` for passed-in observables

### Localization Pattern

```swift
private var title: String {
    languagePreference.preferredLanguage == "zh" ? "待办事项" : "Todos"
}

Button(languagePreference.preferredLanguage == "zh" ? "完成" : "Done") {
    dismiss()
}
```

**Rules**:
- Always provide EN and ZH versions
- Use computed properties for repeated strings
- Inline for one-off UI strings

## Testing Requirements

### 1. Every Model Must Have Tests

```swift
// TodoItemTests.swift
final class TodoItemTests: XCTestCase {
    func testTranslationAccessors() {
        let todo = TodoItem()
        todo.titleEN = "Buy milk"
        todo.titleZH = "买牛奶"

        XCTAssertEqual(todo.title(for: "en"), "Buy milk")
        XCTAssertEqual(todo.title(for: "zh"), "买牛奶")
    }

    func testFallbackLogic() {
        let todo = TodoItem()
        todo.titleEN = ""
        todo.titleZH = "买牛奶"

        // Should fall back to Chinese when English is empty
        XCTAssertEqual(todo.title(for: "es"), "买牛奶")
    }
}
```

### 2. Every Service Must Have Tests

```swift
// MultilingualTodoServiceTests.swift
final class MultilingualTodoServiceTests: XCTestCase {
    var modelContext: ModelContext!
    var service: MultilingualTodoService!

    override func setUp() async throws {
        // Use in-memory container for testing
        let schema = Schema([TodoItem.self, Translation.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])

        modelContext = container.mainContext
        service = MultilingualTodoService(modelContext: modelContext)

        // Mock FoundationModels session
        // await service.initialize()
    }
}
```

### 3. Test CloudKit Compatibility

```swift
func testCloudKitCompatibility() {
    let todo = TodoItem()

    // All relationships must be optional
    XCTAssertNotNil(todo.subtasks) // Can be nil
    XCTAssertNotNil(todo.additionalTranslations) // Can be nil

    // All properties have default values
    XCTAssertEqual(todo.titleEN, "")
    XCTAssertEqual(todo.priority, 0)
}
```

## Performance Guidelines

### 1. Minimize CloudKit Record Size

```swift
// ✅ GOOD: Only EN + ZH inline (1-2 KB)
var titleEN: String = ""
var titleZH: String = ""

// ❌ BAD: Too many inline fields (5+ KB)
var titleEN, titleES, titleFR, titleDE, titleIT: String = ""
```

### 2. Efficient Query Usage

```swift
// ✅ GOOD: Sorted query
@Query(sort: \TodoItem.createdDate, order: .reverse)
private var todos: [TodoItem]

// ✅ GOOD: Filtered query
@Query(filter: #Predicate<TodoItem> { !$0.isCompleted })
private var activeTodos: [TodoItem]
```

### 3. Batch Operations

```swift
// ✅ GOOD: Batch save
for todo in todos {
    todo.isCompleted = true
}
try modelContext.save() // Single save

// ❌ BAD: Multiple saves
for todo in todos {
    todo.isCompleted = true
    try modelContext.save() // Save in loop
}
```

## Documentation Requirements

### 1. Complex Methods

```swift
/// Generates translations for a todo item in English and Chinese.
///
/// - Parameters:
///   - prompt: User's input text in any language
///   - language: The language code of the input ("en", "zh", etc.)
///   - dueDate: Optional due date for the todo
/// - Throws: `ServiceError.notInitialized` if FoundationModels session is not ready
/// - Note: Translations are generated on-device using FoundationModels
func createMultilingualTodo(
    from prompt: String,
    inLanguage language: String,
    dueDate: Date? = nil
) async throws {
```

### 2. CloudKit-Specific Comments

```swift
// CloudKit requires all relationships to be optional
@Relationship(deleteRule: .cascade)
var subtasks: [Subtask]? = []

// Merge policy: in-memory changes win on conflicts
container.mainContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
```

## Anti-Patterns to Avoid

### ❌ Force Unwrapping

```swift
// ❌ WRONG
let title = todo.title(for: language)!

// ✅ CORRECT
let title = todo.title(for: language)
```

### ❌ Implicitly Unwrapped Optionals

```swift
// ❌ WRONG
var session: Session!

// ✅ CORRECT
var session: Session?
```

### ❌ Non-Optional CloudKit Relationships

```swift
// ❌ WRONG
@Relationship var subtasks: [Subtask] = []

// ✅ CORRECT
@Relationship var subtasks: [Subtask]? = []
```

### ❌ Missing Translation Fallbacks

```swift
// ❌ WRONG
func title(for language: String) -> String {
    return titleEN // Could be empty
}

// ✅ CORRECT
func title(for language: String) -> String {
    return titleEN.isEmpty ? titleZH : titleEN
}
```

## Review Checklist

Before committing code, verify:

- [ ] All `@Model` classes are `final`
- [ ] All properties have default values or are optional
- [ ] All `@Relationship` properties are optional
- [ ] No `@Attribute(.unique)` used
- [ ] Translation accessors follow pattern: `title(for:)`, `setTitle(_:for:)`
- [ ] Fallback logic implemented (EN → ZH)
- [ ] No force unwraps (`!`) in production code
- [ ] Tests written for new models/services
- [ ] SwiftLint passes
- [ ] CloudKit compatibility verified
