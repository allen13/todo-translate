# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## ⚠️ CRITICAL: Git Workflow Policy

**NEVER COMMIT CODE DIRECTLY**

Claude Code must **NEVER** execute `git commit`, `git push`, or any git commands that modify repository history. All code changes must be:

1. **Generated and explained** by Claude Code
2. **Automatically validated** via `.claude/hooks/post-agent.sh` (run by Claude after task completion)
3. **Reviewed by developer**:
   - Manual code review
   - Optional: `.claude/hooks/validate.sh` (comprehensive validation)
   - Optional: `.claude/hooks/test-coverage.sh` (test enforcement)
   - Testing on physical device (iOS 26+) if applicable
4. **Manually committed** by the developer using git

**Workflow**:

```bash
# ✅ CORRECT: Claude validates automatically, developer commits

# 1. Claude Code generates changes
# (Claude creates/modifies files)

# 2. Claude Code automatically runs post-agent validation
.claude/hooks/post-agent.sh
# Shows quality results but doesn't block

# 3. Developer reviews changes
# - Read all modified files
# - Understand what changed and why
# - Review post-agent validation output

# 4. Developer optionally runs additional checks:
.claude/hooks/validate.sh       # Comprehensive validation (optional)
.claude/hooks/test-coverage.sh  # Test coverage check (optional)

# 5. Developer manually commits when satisfied:
git add .
git status  # Review what will be committed
git commit -m "Descriptive message"
git push

# ❌ WRONG: Claude never does this
git commit -m "..."  # NEVER
git push             # NEVER
```

**Rationale**:

- Developer maintains control over repository
- Ensures all changes are understood before commit
- Allows developer to verify on physical hardware
- Enables developer to test with mother-in-law (primary tester)
- Prevents automated commits of potentially incorrect code

## Project Overview

**Ohana Note** is a bilingual (English + Chinese) family todo sharing app built with SwiftUI, Swift Data, CloudKit, and Apple's FoundationModels framework (iOS 26+). The app is designed for multi-lingual households where family members speak different languages, with the primary use case being English-Chinese households.

**Primary Tester**: Mother-in-law who speaks Chinese only. All features must work seamlessly in Chinese.

## Core Architecture

### Multi-Language Translation System

**Default Behavior**: All todos are automatically translated to **English (EN) and Chinese (ZH) only** using on-device AI via FoundationModels.

**Translation Storage Pattern**:

- **Inline fields**: `titleEN`, `titleZH`, `notesEN`, `notesZH` for fast access
- **Relationship model**: `Translation` entity for additional languages (future: ES, JA, KO, etc.)
- **Fallback logic**: Requested language → English → Chinese
- **Performance target**: < 300ms for 2-language translation generation

**Key Constraint**: Only generate and store translations for languages users actually need. Additional languages can be enabled via Settings later.

### CloudKit Integration

**Sharing Model**: Zone-wide sharing with private database

- Each `TodoList` creates one custom zone
- Custom zone naming: `TodoListZone_{UUID}`
- `CKShare` records grant family members read-write access
- All participants can create, edit, delete todos

**Critical CloudKit Constraints**:

- All Swift Data properties must have default values OR be optional
- All relationships must be optional
- No unique constraints (`@Attribute(.unique)` not supported)
- Merge policy: `NSMergeByPropertyObjectTrumpMergePolicy`

### Data Models

**Core Models**:

1. `TodoItem` - Main todo with EN + ZH translations inline
2. `Translation` - Additional language translations (relationship)
3. `Subtask` - Nested tasks with EN + ZH translations
4. `TodoList` - List organization with EN + ZH names
5. `FamilyMember` - Member tracking with `preferredLanguage` field

**Example Structure**:

```swift
@Model
final class TodoItem {
    var titleEN: String = ""
    var titleZH: String = ""
    var notesEN: String = ""
    var notesZH: String = ""
    var primaryLanguage: String = "en"

    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []

    func title(for language: String) -> String {
        switch language {
        case "en": return titleEN
        case "zh": return titleZH
        default: return titleEN.isEmpty ? titleZH : titleEN
        }
    }
}
```

### FoundationModels Service

**Key Service**: `MultilingualTodoService`

- Initializes FoundationModels `Session` on app launch
- Uses `@Generable` structs for type-safe AI output
- Default generation: EN + ZH only
- Method: `createMultilingualTodo(from:inLanguage:)`
- Additional: `addTranslation(for:language:)` for user-requested languages

**AI Prompt Pattern**:

```swift
"""
Create a todo item with translations in English and Chinese (Simplified).
User's input (in \(language)): \(prompt)

Provide natural, culturally appropriate translations (not literal).
For Chinese, use Simplified Chinese characters.
"""
```

## Architecture Patterns (MUST FOLLOW)

These patterns are **mandatory** for all new code. Following them ensures UI stability and testability.

### View-ViewModel Pattern

**RULE**: All views with async operations or complex state MUST have a ViewModel.

```swift
// ✅ CORRECT: ViewModel handles business logic
@MainActor
final class TodoCreationViewModel: ObservableObject {
    enum State: Equatable {
        case idle
        case creating
        case success
        case error(String)
    }

    @Published private(set) var state: State = .idle
    @Published var todoText: String = ""

    var canCreate: Bool {
        !todoText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        && state != .creating
    }

    func createTodo(for list: TodoList?, language: String) async -> Bool {
        guard canCreate else { return false }
        state = .creating

        do {
            try await todoService.createMultilingualTodo(...)
            state = .success
            return true
        } catch {
            state = .error(error.localizedDescription)
            return false
        }
    }
}

// ❌ WRONG: Direct service calls in view
struct TodoCreationView: View {
    @EnvironmentObject var todoService: MultilingualTodoService

    func createTodo() {
        Task {
            try await todoService.createMultilingualTodo(...) // WRONG
        }
    }
}
```

### Sheet Presentation Rules

**RULE**: NEVER use multiple `@State` booleans for sheet presentation. Use `SheetDestination` enum.

```swift
// ❌ WRONG: Multiple booleans cause race conditions
@State private var showingCreateListSheet = false
@State private var showingCreateTodoSheet = false
@State private var showingShareSheet = false
@State private var selectedTodo: TodoItem?

// ✅ CORRECT: Single enum-based state
enum SheetDestination: Identifiable, Equatable {
    case createList
    case createTodo(TodoList?)
    case todoDetail(TodoItem)
    case share(CKShare?)

    var id: String {
        switch self {
        case .createList: return "createList"
        case .createTodo(let list): return "createTodo-\(list?.id.uuidString ?? "nil")"
        case .todoDetail(let todo): return "todoDetail-\(todo.id)"
        case .share: return "share"
        }
    }
}

@State private var activeSheet: SheetDestination?

var body: some View {
    List { /* ... */ }
    .sheet(item: $activeSheet) { destination in
        switch destination {
        case .createList: CreateTodoListView()
        case .createTodo(let list): TodoCreationView(todoList: list, onComplete: { activeSheet = nil })
        case .todoDetail(let todo): TodoDetailView(todo: todo)
        case .share(let share): CloudSharingView(share: share)
        }
    }
}
```

### Async Operation Rules

**RULE**: NEVER use `Task.sleep()` to fix timing issues. Use completion callbacks.

```swift
// ❌ WRONG: Arbitrary delay to avoid presentation conflict
try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
dismiss()

// ✅ CORRECT: Parent manages sheet, child signals completion
struct TodoCreationView: View {
    var onComplete: () -> Void  // Callback instead of @Environment(\.dismiss)

    func createTodo() {
        Task {
            let success = await viewModel.createTodo(for: list, language: lang)
            if success {
                onComplete()  // Let parent handle dismissal
            }
        }
    }
}

// Parent view:
.sheet(item: $activeSheet) { destination in
    TodoCreationView(onComplete: { activeSheet = nil })
}
```

### Error Handling Rules

**RULE**: NEVER use `try?` without logging or error capture.

```swift
// ❌ WRONG: Silent failure, data may be lost
try? modelContext.save()

// ✅ CORRECT: Use extension that logs errors
extension ModelContext {
    @discardableResult
    func saveWithResult() -> Result<Void, Error> {
        do {
            try save()
            return .success(())
        } catch {
            print("ModelContext save failed: \(error)")
            return .failure(error)
        }
    }
}

// Usage:
switch modelContext.saveWithResult() {
case .success:
    break
case .failure(let error):
    self.error = error
}
```

### ViewModel State Pattern

**RULE**: All ViewModels with async operations MUST use explicit state enums.

```swift
// ✅ CORRECT: Explicit state machine
enum State: Equatable {
    case idle
    case loading
    case success(ResultType)
    case error(String)
}

@Published private(set) var state: State = .idle

// ❌ WRONG: Multiple booleans for state
@Published var isLoading = false
@Published var hasError = false
@Published var errorMessage = ""
```

### Batched AI Operations

**RULE**: When translating multiple items, batch requests to avoid concurrent AI overload.

```swift
// ❌ WRONG: Unbatched concurrent requests
for todo in todos {
    Task {
        await translateTodo(todo)  // 100 concurrent AI tasks!
    }
}

// ✅ CORRECT: Batched with controlled concurrency
func batchTranslate(todos: [TodoItem], batchSize: Int = 5) async {
    for batch in todos.chunked(into: batchSize) {
        await withTaskGroup(of: Void.self) { group in
            for todo in batch {
                group.addTask { await translateTodo(todo) }
            }
        }
        try? await Task.sleep(for: .milliseconds(100))  // Pause between batches
    }
}
```

### Architecture Checklist

Before submitting code, verify:

- [ ] Views with async operations use ViewModels
- [ ] Sheet presentation uses `SheetDestination` enum (no multiple booleans)
- [ ] No `Task.sleep()` in Views
- [ ] No `try?` without error handling
- [ ] State enums used for async operations (not multiple booleans)
- [ ] AI operations are batched when handling multiple items

## Development Commands

### Building and Running

```bash
# Open in Xcode
open ohana-note.xcodeproj

# Build from command line
xcodebuild -project ohana-note.xcodeproj -scheme ohana-note -destination 'platform=iOS Simulator,name=iPhone 15 Pro' build

# Run tests
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note -destination 'platform=iOS Simulator,name=iPhone 15 Pro'

# Run specific test
xcodebuild test -project ohana-note.xcodeproj -scheme ohana-note -destination 'platform=iOS Simulator,name=iPhone 15 Pro' -only-testing:ohana-noteTests/TestClassName/testMethodName
```

### CloudKit Setup Requirements

**Before running**:

1. Add iCloud capability in Xcode project
2. Create CloudKit container: `iCloud.com.ohana.note`
3. Enable "Remote notifications" in Background Modes
4. Set `CKSharingSupported = YES` in Info.plist
5. Set minimum deployment target to iOS 26+ (FoundationModels requirement)

**CloudKit Console**:

- Development environment: For local testing
- Production environment: Must deploy schema before TestFlight/App Store

### Testing on Physical Devices

**Critical**: CloudKit sync and FoundationModels require physical devices (simulators unreliable).

**Multi-device testing setup**:

1. Minimum 2 physical devices with different Apple IDs
2. Device A: English language preference
3. Device B: Chinese language preference (mother-in-law's device)
4. Test bidirectional sync of todos with translations

## Key Implementation Guidelines

### Translation Generation

**When to generate translations**:

- Todo creation: Always generate EN + ZH
- Todo edit: Offer to regenerate translations
- New language enabled: Batch generate for existing todos

**Error handling**:

- If AI generation fails, save user input in primary language only
- Show clear error message in user's preferred language
- Provide manual translation option

### Family Member Language Preferences

Each `FamilyMember` has `preferredLanguage` field:

- Used to determine default view language
- Syncs via CloudKit
- New members prompted to set on first launch
- Auto-detect from device locale as default

### UI Language Display

**Language switching**:

- Globe icon in navigation toolbar
- Switch between EN and ZH instantly (< 50ms)
- Persist preference in UserDefaults
- Show original language indicator on todos

**Fallback strategy**:

1. Show content in user's preferred language
2. If missing, fall back to English
3. If English missing, fall back to Chinese
4. Always show _something_ (never blank)

## File Structure

```
ohana-note/
├── ohana-note/
│   ├── ohana_noteApp.swift          # App entry point, ModelContainer setup
│   ├── Models/                       # Swift Data models (to be created)
│   │   ├── TodoItem.swift
│   │   ├── Translation.swift
│   │   ├── Subtask.swift
│   │   ├── TodoList.swift
│   │   └── FamilyMember.swift
│   ├── Services/                     # Business logic layer (to be created)
│   │   ├── MultilingualTodoService.swift
│   │   ├── CloudKitSharingManager.swift
│   │   └── TodoService.swift
│   ├── Views/                        # SwiftUI views (to be created)
│   │   ├── TodoListView.swift
│   │   ├── TodoDetailView.swift
│   │   ├── CreateTodoView.swift
│   │   └── SettingsView.swift
│   └── Info.plist                    # Must set CKSharingSupported = YES
├── PLAN.md                           # Complete implementation plan
├── cloudkit.md                       # CloudKit + Swift Data integration guide
└── foundation.md                     # FoundationModels integration guide
```

## Critical Constraints

### CloudKit Record Size

- Target: ~1-2 KB per TodoItem (with EN + ZH)
- Limit: 1 MB per record (CloudKit hard limit)
- 100 todos with EN + ZH translations: ~100-200 KB total

### Performance Targets

- App launch: < 1.5s
- Todo creation with AI: < 1s
- Language switch: < 50ms
- CloudKit sync: < 5s for small changes
- Must feel instant for mother-in-law

### Language Support

**Default (MVP)**: English, Chinese (Simplified)
**Future**: Spanish, Japanese, Korean, German, French, Portuguese, Italian, Arabic, Hindi, Dutch, Turkish, Vietnamese, Danish

**To add new language**:

1. Add to `additionalTranslations` relationship
2. Update Settings UI to enable language
3. Batch generate for existing todos
4. Test with native speaker

## Code Quality and Testing Requirements

### Quality Assurance Tools

**SwiftLint** (`.swiftlint.yml`):

- Custom rules for CloudKit compatibility
- Translation pattern enforcement
- Force unwrap detection
- Model structure validation

**Pre-commit Hook** (`.claude/hooks/pre-commit.sh`):

- Runs SwiftLint automatically
- Checks CloudKit compatibility
- Validates translation patterns
- Prevents commits with critical issues

**Test Coverage Hook** (`.claude/hooks/test-coverage.sh`):

- Ensures all models have tests
- Verifies service test coverage
- Checks for FoundationModels mocking
- Minimum 70% overall coverage required

### Running Quality Checks

```bash
# Run SwiftLint
swiftlint lint --config .swiftlint.yml

# Run pre-commit checks manually
.claude/hooks/pre-commit.sh

# Run tests with coverage
.claude/hooks/test-coverage.sh

# Auto-fix SwiftLint issues
swiftlint --fix --config .swiftlint.yml
```

### Testing Requirements

**Every Model Must Have Tests** (100% coverage):

- All accessor methods (`title(for:)`, `notes(for:)`)
- All setter methods (`setTitle(_:for:)`)
- Fallback logic (EN → ZH)
- CloudKit compatibility (optional relationships, defaults)
- Relationship cascades

**Every Service Must Have Tests** (80%+ coverage):

- Initialization and error states
- CRUD operations
- FoundationModels integration (mocked)
- Edge cases and error handling

**Test File Structure**:

```
ohana-noteTests/
  - TodoItemTests.swift
  - TranslationTests.swift
  - SubtaskTests.swift
  - TodoListTests.swift
  - FamilyMemberTests.swift
  - MultilingualTodoServiceTests.swift
  - TestHelpers/
    - ModelFactory.swift
    - XCTestCase+Extensions.swift
```

**See `.claude/config/testing-guide.md` for comprehensive testing patterns and examples.**

### Style Guide

**See `.claude/config/swift-style.md` for complete style guide.**

**Key Rules**:

- All `@Model` classes must be `final`
- All properties must have default values or be optional
- All `@Relationship` properties must be optional
- Translation methods: `title(for:)`, `setTitle(_:for:)`
- Fallback chain: requested → EN → ZH
- No force unwraps in production code
- Document complex methods with doc comments

### Code Review Checklist

**⚠️ REMINDER: Developer validates and commits (Claude NEVER commits directly)**

Before developer commits:

- [ ] **Code reviewed** - Developer understands all changes
- [ ] **SwiftLint passes** - Run `.claude/hooks/pre-commit.sh`
- [ ] **Tests pass** - Run `.claude/hooks/test-coverage.sh`
- [ ] **New models have tests** - 100% coverage required
- [ ] **New services have tests** - 80%+ coverage required
- [ ] **CloudKit constraints verified** - Optional relationships, defaults
- [ ] **Translation patterns followed** - `title(for:)`, fallback logic
- [ ] **No force unwraps** - No `!`, `try!`, or `as!`
- [ ] **Documentation added** - For complex methods
- [ ] **Physical device testing** - If changing CloudKit/FoundationModels
- [ ] **Mother-in-law testing** - For UI/translation changes

## Reference Documentation

- **PLAN.md**: 6-week implementation plan with detailed phases
- **cloudkit.md**: Swift Data + CloudKit integration patterns
- **foundation.md**: FoundationModels multi-language guide
- **.claude/config/swift-style.md**: Complete Swift style guide
- **.claude/config/testing-guide.md**: Comprehensive testing patterns

## Testing Strategy

**Primary test case**: Mother-in-law (Chinese-only speaker)

- Must be able to use app entirely in Chinese
- Create todos in Chinese → English translation appears
- View English todos → Chinese translation appears
- All UI elements in Chinese
- Natural, culturally appropriate Chinese phrasing

**Translation quality testing**:

- Common phrases: "买牛奶" ↔ "Buy milk"
- Time references: "明天" ↔ "tomorrow"
- Shopping items: "鸡蛋" ↔ "eggs"
- Verify with mother-in-law for naturalness

**Automated testing**:

- Unit tests for all models (100% coverage)
- Service tests with mocked FoundationModels
- Swift Data integration tests
- CloudKit compatibility tests
