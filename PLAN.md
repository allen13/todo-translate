# Ohana Note App - Development Plan

## Executive Summary

**Ohana Note** is a **multi-lingual family-focused todo sharing application** built with Swift Data, CloudKit, and Apple's FoundationModels framework. The app enables families to create, share, and collaboratively manage todos with automatic multi-language translations, ensuring every family member can read and interact with todos in their preferred language. All family members have read/write permissions, todos can be assigned to specific members, and all data syncs in real-time via CloudKit's private database sharing.

**🌍 Multi-Lingual First Design**: This app is built from the ground up for households where family members speak different languages. Every todo is automatically translated into multiple languages using on-device AI, with translations stored and synced alongside the original content.

---

## Core Requirements

1. **🌍 Multi-Language Support (TOP PRIORITY)**: Auto-generate and store translations for all todo content using FoundationModels framework
2. **Family Todo Sharing**: Create shared todo lists accessible to all family members
3. **Read/Write Permissions**: All family members can create, edit, and delete todos
4. **Task Assignment**: Todos can be assigned to specific family members
5. **Private CloudKit**: Use CloudKit private database with zone-wide sharing
6. **Swift Data**: Modern persistence framework with automatic CloudKit sync
7. **Real-Time Sync**: Changes and translations propagate immediately across all family devices

---

## Multi-Lingual Architecture (Critical Design)

### Default Translation Configuration

**Default behavior**: All todos are automatically translated to **English (EN) and Chinese (ZH)** only.

This design prioritizes:

- **Primary tester**: Mother-in-law who speaks Chinese only
- **Performance**: Generate only needed translations (faster, less storage)
- **Future flexibility**: Configurable to add more languages

### Supported Languages (Available for Configuration)

The app can support **15+ languages** via Apple's FoundationModels framework (iOS 26+):

- English (en) - **DEFAULT**
- Chinese (zh) - **DEFAULT**
- Spanish (es)
- French (fr)
- German (de)
- Italian (it)
- Portuguese (pt)
- Japanese (ja)
- Korean (ko)
- Arabic (ar)
- Hindi (hi)
- Dutch (nl)
- Turkish (tr)
- Vietnamese (vi)
- Danish (da)

**Configuration**: Users can enable additional languages in Settings. Only enabled languages will be generated and stored.

### Translation Storage Strategy

**Simplified Approach**: Store only English and Chinese inline by default, with support for additional languages via configuration.

```swift
@Model
final class TodoItem {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var isCompleted: Bool = false
    var completedDate: Date? = nil
    var dueDate: Date? = nil
    var priority: Int = 0

    // Primary language (creator's language)
    var primaryLanguage: String = "en"

    // Inline translations for common languages (fast access)
    var titleEN: String = ""
    var titleES: String = ""
    var titleZH: String = ""
    var titleJA: String = ""
    var titleKO: String = ""

    var notesEN: String = ""
    var notesES: String = ""
    var notesZH: String = ""
    var notesJA: String = ""
    var notesKO: String = ""

    // Assignment
    var assignedToUserId: String? = nil
    var assignedToName: String? = nil

    // Metadata
    var createdByUserId: String = ""
    var createdByName: String = ""
    var lastModifiedDate: Date = Date()

    // Additional translations via relationships
    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []

    // Relationships (must be optional for CloudKit)
    @Relationship(deleteRule: .cascade)
    var subtasks: [Subtask]? = []

    @Relationship(inverse: \TodoList.items)
    var parentList: TodoList? = nil

    // Smart accessors
    func title(for language: String) -> String {
        switch language {
        case "en": return titleEN
        case "es": return titleES
        case "zh": return titleZH
        case "ja": return titleJA
        case "ko": return titleKO
        default:
            return additionalTranslations?.first { $0.languageCode == language }?.title
                ?? titleEN // Fallback to English
        }
    }

    func notes(for language: String) -> String {
        switch language {
        case "en": return notesEN
        case "es": return notesES
        case "zh": return notesZH
        case "ja": return notesJA
        case "ko": return notesKO
        default:
            return additionalTranslations?.first { $0.languageCode == language }?.notes
                ?? notesEN // Fallback to English
        }
    }

    func setTitle(_ title: String, for language: String) {
        switch language {
        case "en": titleEN = title
        case "es": titleES = title
        case "zh": titleZH = title
        case "ja": titleJA = title
        case "ko": titleKO = title
        default:
            if let existing = additionalTranslations?.first(where: { $0.languageCode == language }) {
                existing.title = title
            } else {
                let translation = Translation(languageCode: language, title: title, parent: self)
                if additionalTranslations == nil {
                    additionalTranslations = []
                }
                additionalTranslations?.append(translation)
            }
        }
    }

    func setNotes(_ notes: String, for language: String) {
        switch language {
        case "en": notesEN = notes
        case "es": notesES = notes
        case "zh": notesZH = notes
        case "ja": notesJA = notes
        case "ko": notesKO = notes
        default:
            if let existing = additionalTranslations?.first(where: { $0.languageCode == language }) {
                existing.notes = notes
            } else {
                let translation = Translation(languageCode: language, notes: notes, parent: self)
                if additionalTranslations == nil {
                    additionalTranslations = []
                }
                additionalTranslations?.append(translation)
            }
        }
    }
}

@Model
final class Translation {
    var id: UUID = UUID()
    var languageCode: String = ""
    var title: String = ""
    var notes: String = ""
    var lastModified: Date = Date()
    var generatedByAI: Bool = true

    @Relationship(inverse: \TodoItem.additionalTranslations)
    var parent: TodoItem? = nil

    init(languageCode: String, title: String = "", notes: String = "", parent: TodoItem? = nil) {
        self.languageCode = languageCode
        self.title = title
        self.notes = notes
        self.parent = parent
    }
}
```

### Why This Approach?

1. **Default EN + ZH**: Always generate English and Chinese translations (core family need)
2. **Fast Access**: Both default languages stored as direct properties → instant access
3. **Performance**: Only generate 2 translations by default → faster creation
4. **Scalable**: Additional languages via relationships → supports all 15+ languages when needed
5. **CloudKit Efficient**: Small record size by default, grows only if configured
6. **Fallback Logic**: Always shows content (requested → English → Chinese)
7. **AI-Generated Flag**: Track which translations were AI-generated vs manually edited
8. **Configurable**: Settings to enable Spanish, Japanese, Korean, etc. later

---

## Technical Architecture

### Technology Stack

- **Framework**: SwiftUI
- **Persistence**: Swift Data
- **Cloud Sync**: CloudKit (private database with zone-wide sharing)
- **AI Translation**: FoundationModels framework (iOS 26+, on-device)
- **Minimum Version**: iOS 26+ (FoundationModels requirement)
- **Target Devices**: iPhone, iPad
- **Language**: Swift 5.9+

### FoundationModels Integration

```swift
import FoundationModels

class MultilingualTodoService: ObservableObject {
    private var session: Session?
    private let modelContext: ModelContext

    @Published var isGenerating = false

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func initialize() async {
        do {
            session = try await Session(model: .system)
        } catch {
            print("Failed to initialize FoundationModels: \(error)")
        }
    }

    @Generable
    struct MultilingualGeneration {
        let titleEN: String
        let titleES: String
        let titleZH: String
        let titleJA: String
        let titleKO: String
        let notesEN: String
        let notesES: String
        let notesZH: String
        let notesJA: String
        let notesKO: String
        let priority: Int
    }

    func createMultilingualTodo(from prompt: String, inLanguage language: String) async throws {
        guard let session = session else {
            throw ServiceError.notInitialized
        }

        isGenerating = true
        defer { isGenerating = false }

        let fullPrompt = """
        Create a todo item with translations in English, Spanish, Chinese, Japanese, and Korean.
        User's input (in \(language)): \(prompt)

        Provide natural, culturally appropriate translations (not literal word-for-word).
        Consider cultural context and idiomatic expressions.
        """

        let response = try await session.respond(
            to: fullPrompt,
            generating: MultilingualGeneration.self
        )

        let gen = response.content

        // Create todo with all translations
        let todo = TodoItem(primaryLanguage: language)
        todo.titleEN = gen.titleEN
        todo.titleES = gen.titleES
        todo.titleZH = gen.titleZH
        todo.titleJA = gen.titleJA
        todo.titleKO = gen.titleKO
        todo.notesEN = gen.notesEN
        todo.notesES = gen.notesES
        todo.notesZH = gen.notesZH
        todo.notesJA = gen.notesJA
        todo.notesKO = gen.notesKO
        todo.priority = gen.priority

        modelContext.insert(todo)
        try modelContext.save()
    }

    enum ServiceError: Error {
        case notInitialized
    }
}
```

### Data Model Design

```swift
@Model
final class Subtask {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var isCompleted: Bool = false
    var primaryLanguage: String = "en"

    // Inline translations
    var titleEN: String = ""
    var titleES: String = ""
    var titleZH: String = ""
    var titleJA: String = ""
    var titleKO: String = ""

    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []

    @Relationship(inverse: \TodoItem.subtasks)
    var parent: TodoItem? = nil

    func title(for language: String) -> String {
        switch language {
        case "en": return titleEN
        case "es": return titleES
        case "zh": return titleZH
        case "ja": return titleJA
        case "ko": return titleKO
        default:
            return additionalTranslations?.first { $0.languageCode == language }?.title ?? titleEN
        }
    }
}

@Model
final class TodoList {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var colorHex: String = "#007AFF"
    var isDefault: Bool = false
    var primaryLanguage: String = "en"

    // Inline translations for list name
    var nameEN: String = ""
    var nameES: String = ""
    var nameZH: String = ""
    var nameJA: String = ""
    var nameKO: String = ""

    // Sharing metadata
    var shareRecordID: String? = nil
    var isOwned: Bool = true

    @Relationship(deleteRule: .cascade)
    var items: [TodoItem]? = []

    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []

    func name(for language: String) -> String {
        switch language {
        case "en": return nameEN
        case "es": return nameES
        case "zh": return nameZH
        case "ja": return nameJA
        case "ko": return nameKO
        default:
            return additionalTranslations?.first { $0.languageCode == language }?.title ?? nameEN
        }
    }
}

@Model
final class FamilyMember {
    var id: UUID = UUID()
    var cloudKitUserId: String = ""
    var displayName: String = ""
    var email: String = ""
    var profileColor: String = "#FF6B6B"
    var addedDate: Date = Date()

    // Preferred language for this member
    var preferredLanguage: String = "en"
}
```

### CloudKit Container Configuration

- **Container ID**: `iCloud.com.ohana.note`
- **Database**: Private database with custom zones
- **Sharing Model**: Zone-wide sharing (iOS 15+)
- **Permissions**: Read-write for all participants
- **Public Access**: None (only invited family members)
- **Record Types**: TodoItem, Subtask, TodoList, Translation, FamilyMember

---

## Implementation Phases

### Phase 1: Foundation Setup + Multi-Language Models (Week 1)

**Goal**: Set up project structure, multi-lingual data models, and FoundationModels integration

#### Tasks

1. **Project Setup**
   - Create new Xcode project with SwiftUI + Swift Data template
   - Configure bundle identifier and team
   - Add iCloud capability with CloudKit container
   - Add Background Modes capability (Remote notifications)
   - Set `CKSharingSupported = YES` in Info.plist
   - **Verify iOS 26+ minimum deployment target** (FoundationModels requirement)

2. **Swift Data Models with Multi-Language Support**
   - Implement `TodoItem` model with inline translations (EN, ES, ZH, JA, KO)
   - Implement `Translation` model for additional languages
   - Implement `Subtask` model with translations
   - Implement `TodoList` model with translated names
   - Implement `FamilyMember` model with `preferredLanguage`
   - Ensure all properties have default values or are optional
   - Ensure all relationships are optional

3. **FoundationModels Integration**
   - Create `MultilingualTodoService` class
   - Initialize FoundationModels `Session` on app launch
   - Define `@Generable` structs for multi-language generation
   - Implement translation generation methods
   - Test on-device AI generation

4. **Model Container Configuration**
   - Set up `ModelContainer` with CloudKit configuration
   - Configure merge policy: `NSMergeByPropertyObjectTrumpMergePolicy`
   - Set up schema with all models (including Translation)
   - Configure CloudKit container identifier

5. **Basic App Structure**
   - Create app entry point with ModelContainer
   - Initialize FoundationModels session
   - Set up navigation structure with language selector
   - Create placeholder views for main screens
   - Add language preference picker in settings

**Deliverables**:

- ✅ Xcode project configured with iCloud capabilities (iOS 26+)
- ✅ Swift Data models with multi-language translation support
- ✅ FoundationModels integration working
- ✅ AI can generate multi-language content on-device
- ✅ ModelContainer configured with proper merge policy
- ✅ Basic app navigation with language switching

---

### Phase 2: Multi-Language Todo Creation (Week 2)

**Goal**: Implement todo creation with automatic AI translation generation

#### Tasks

1. **Language Preference Management**
   - User settings for preferred language
   - Family member language preferences
   - Persist language choice in `UserDefaults` and `FamilyMember`
   - Language picker UI component

2. **AI-Powered Todo Creation**
   - Create Todo view with language input selector
   - User inputs todo in their preferred language
   - AI generates translations in **default languages (EN + ZH)**
   - Loading indicator during AI generation (< 1 second for 2 languages)
   - Save both translations to TodoItem
   - Error handling for AI generation failures
   - Fallback: Save user input only if AI fails

3. **Multi-Language Todo List View**
   - Display todos using `@Query`
   - Show todos in user's preferred language
   - Language selector in toolbar (switch view language)
   - Visual indicator showing original language
   - Fallback to English if translation missing
   - Implement sorting (by date, priority, status)
   - Show completion status with checkmark
   - Display assigned member indicator
   - Show due date if set
   - Implement swipe-to-delete

4. **Multi-Language Todo Detail View**
   - Display todo in current view language
   - "View in other languages" section
   - Language tabs to see all translations
   - Show which language was original
   - Edit button in toolbar
   - Show created by and assigned to members
   - Display creation and modification dates
   - Show subtasks in current language
   - Mark as complete/incomplete

5. **Translation Re-Generation**
   - "Re-translate" button for edited todos
   - Detect when user edits in one language
   - Offer to regenerate other translations
   - Keep manual edits separate from AI translations
   - Track `generatedByAI` flag per translation

6. **Service Layer**
   - `MultilingualTodoService` class
   - `createMultilingualTodo(from:inLanguage:)` method
   - `regenerateTranslations(for:)` method
   - `addTranslation(for:language:)` for additional languages
   - Error handling and retry logic

**Deliverables**:

- ✅ Full multi-language todo creation with AI
- ✅ Todos display in user's preferred language
- ✅ All 5 core language translations generated automatically
- ✅ Translation viewing and management UI
- ✅ Service layer for multi-language operations
- ✅ Todos persist with all translations

---

### Phase 3: CloudKit Integration & Multi-Language Sync (Week 3)

**Goal**: Enable CloudKit sync with multi-language translations and family sharing

#### Tasks

1. **CloudKit Account Status**
   - Check iCloud account status on app launch
   - Handle states: `.available`, `.noAccount`, `.restricted`
   - Show appropriate error messages/prompts
   - Fetch current user identity

2. **Custom Zone Creation**
   - Create custom zone for each todo list
   - Zone naming: `TodoListZone_{UUID}`
   - Store zone ID in `TodoList.shareRecordID`

3. **Multi-Language CloudKit Schema**
   - Verify all translation fields sync correctly
   - Test inline fields (titleEN, titleES, etc.)
   - Test Translation relationship records
   - Ensure additionalTranslations sync properly

4. **Zone-Wide Sharing Implementation**
   - Create `CKShare` for custom zone
   - Set `publicPermission = .none` (private only)
   - Set participant permission to `.readWrite`
   - Implement `UICloudSharingController` wrapper for SwiftUI

5. **Share Management**
   - Present sharing UI from todo list view
   - Handle share creation success/failure
   - Store share record ID in TodoList
   - Display "shared" indicator on shared lists

6. **Share Acceptance**
   - Implement share acceptance in `SceneDelegate`
   - Handle `userDidAcceptCloudKitShareWith` metadata
   - Refresh UI to show newly shared list with translations
   - Send notification for UI update

7. **Database Queries**
   - Query both private and shared databases
   - Fetch owned lists from private database
   - Fetch shared lists from shared database
   - Ensure all translations sync across devices
   - Verify Translation relationships sync

8. **Sync Notifications**
   - Set up database subscriptions
   - Listen for `NSPersistentCloudKitContainer.eventChangedNotification`
   - Trigger UI refresh on CloudKit import completion
   - Refresh translations when synced

9. **Multi-Device Translation Testing**
   - Create todo with translations on Device A
   - Verify all translations appear on Device B
   - Test each language displays correctly
   - Test fallback logic when translation missing

**Deliverables**:

- ✅ CloudKit sync working for multi-language data
- ✅ All translations sync across devices
- ✅ Family sharing via UICloudSharingController
- ✅ Share acceptance flow implemented
- ✅ Shared todos with translations visible to all participants
- ✅ Real-time sync of todos and translations

---

### Phase 4: Family Member Language Preferences (Week 4)

**Goal**: Track family members, their language preferences, and enable task assignment

#### Tasks

1. **Family Members View**
   - List all family members
   - Show member name, profile color, and preferred language
   - Language flag/icon for each member
   - Display member count
   - Add/remove members (owner only)
   - Edit member details

2. **Member Discovery**
   - Detect participants from `CKShare.participants`
   - Extract user identities
   - Store in `FamilyMember` model
   - Prompt new members to set preferred language
   - Update when participants change

3. **Member Language Preferences**
   - Each member sets their preferred language
   - Persist in `FamilyMember.preferredLanguage`
   - Sync via CloudKit
   - Use to determine which language to show by default

4. **Member Assignment UI**
   - Assignment picker in Create/Edit Todo views
   - Show member name, color, and language preference
   - Support "Unassigned" option
   - Filter todos by assigned member
   - Show assigned todos in member's preferred language

5. **Member Profile**
   - Display name
   - Email (if available from CloudKit)
   - Profile color picker
   - **Preferred language selector**
   - Todo count (assigned, completed)
   - Leave family button (for participants)

6. **User Identity Management**
   - Fetch current user's CloudKit record ID
   - Store current user's name and language in `UserDefaults`
   - Use for `createdByUserId` and `assignedToUserId`
   - Auto-detect device language on first launch

7. **Smart Language Display**
   - Show todos in viewer's preferred language by default
   - Show original language indicator
   - Quick toggle to see creator's language version

**Deliverables**:

- ✅ Family members tracked with language preferences
- ✅ Task assignment functionality
- ✅ Filter todos by assigned member
- ✅ Todos display in assigned member's preferred language
- ✅ Member profiles with language customization

---

### Phase 5: Advanced Multi-Language Features (Week 5)

**Goal**: Polish multi-language UX and add power user features

#### Tasks

1. **Multi-Language Subtasks**
   - Add subtask with translations
   - Display subtasks in current view language
   - Toggle subtask completion
   - Delete subtasks
   - Show completion progress in all languages

2. **Multiple Lists with Translated Names**
   - Create multiple todo lists
   - Generate list name translations
   - Default list for quick adds
   - List selector showing names in user's language
   - Move todos between lists
   - Delete lists (with confirmation)

3. **Advanced Filtering & Sorting**
   - Filter by: All, Active, Completed, Assigned to Me
   - Sort by: Date, Priority, Title (in current language), Due Date
   - Search by title/notes **in all languages**
   - Persist filter/sort preferences
   - Show match language when searching

4. **Translation Quality Indicators**
   - Show which translations are AI-generated
   - Show which translations were manually edited
   - "Verify translation" feature
   - Report translation issues
   - Request human translation

5. **Offline Translation Generation**
   - Queue translation requests when offline
   - Generate translations when network restored
   - Show "Generating translations..." indicator
   - Handle partial translation scenarios

6. **Language Statistics**
   - Show translation coverage (which languages exist)
   - Show most-used languages in family
   - Suggest enabling common languages
   - Track translation generation success rate

7. **Batch Translation Operations**
   - "Translate all to [language]" for existing todos
   - Add new language to all todos
   - Regenerate all translations
   - Progress indicator for batch operations

8. **Due Date Notifications (Multi-Language)**
   - Request notification permissions
   - Schedule notifications in user's preferred language
   - Notification badge on app icon
   - Deep link to todo from notification

**Deliverables**:

- ✅ Subtasks with full translation support
- ✅ Multiple lists with translated names
- ✅ Advanced search across all languages
- ✅ Translation quality and management tools
- ✅ Batch translation operations
- ✅ Multi-language notifications

---

### Phase 6: Testing & Optimization (Week 6)

**Goal**: Comprehensive multi-language and multi-device testing

#### Tasks

1. **Multi-Language Testing**
   - Test all 5 core languages (EN, ES, ZH, JA, KO)
   - Test additional language support (via relationships)
   - Test language fallback logic
   - Test mixed-language families
   - Verify translation quality for common phrases
   - Test right-to-left languages (Arabic)
   - Test character encoding (Chinese, Japanese, Korean)

2. **Multi-Device Multi-Language Testing**
   - Device A (English user) creates todo
   - Device B (Spanish user) sees Spanish translation
   - Device C (Japanese user) sees Japanese translation
   - Verify all translations sync correctly
   - Test bidirectional sync of edits
   - Test translation regeneration sync

3. **CloudKit Translation Sync Testing**
   - Deploy schema to Production environment
   - Test Translation record sync
   - Monitor telemetry for errors
   - Verify record size (translations add data)
   - Test with 100+ todos with full translations

4. **Edge Case Testing**
   - No iCloud account signed in
   - Network offline (translation queuing)
   - FoundationModels unavailable
   - Translation generation fails
   - Very long text translations
   - Special characters and emojis
   - iCloud storage quota exceeded

5. **Performance Optimization**
   - Profile translation generation time
   - Optimize `@Query` with language filtering
   - Cache FoundationModels session
   - Batch translation requests
   - Minimize CloudKit record size for translations
   - Test memory usage with large translation datasets

6. **AI Translation Quality Testing**
   - Test common todo phrases in all languages
   - Verify cultural appropriateness
   - Test idiomatic expressions
   - Verify shopping list items translate correctly
   - Test date/time references across languages

7. **Unit Tests**
   - Test translation accessor methods
   - Test language fallback logic
   - Test AI generation service
   - Mock FoundationModels for testing
   - Test Translation model relationships

**Deliverables**:

- ✅ Tested in all 5 core languages
- ✅ Multi-device, multi-language sync verified
- ✅ All edge cases handled
- ✅ Translation performance optimized
- ✅ AI translation quality validated
- ✅ Comprehensive test coverage

---

## User Interface Design

### Multi-Language UI Components

1. **Language Selector**
   - Globe icon in toolbar
   - Dropdown with all available languages
   - Current language highlighted
   - Language flags/icons for visual recognition

2. **Translation Status Indicators**
   - "Original" badge for source language
   - "AI" badge for generated translations
   - "Edited" badge for manual changes
   - Missing translation indicator

3. **Multi-Language Todo Card**
   ```
   ┌─────────────────────────────────────┐
   │ ☐ Buy Groceries              [EN]  │
   │   Comprar comestibles              │
   │   👤 Assigned to: Maria (ES)       │
   │   📅 Due: Tomorrow                 │
   └─────────────────────────────────────┘
   ```

### Main Screens

1. **Todo List Screen** (Primary)
   - Language selector in navigation bar
   - Current language display (flag/code)
   - List selector dropdown (names in user's language)
   - Filter/sort toolbar
   - Todo items with:
     - Checkbox for completion
     - Title in user's preferred language
     - Subtitle showing second language (configurable)
     - Original language indicator
     - Assigned member with their language preference
     - Due date badge
     - Priority color indicator
   - Floating action button to add todo

2. **Todo Detail Screen**
   - Todo content in current view language
   - Language tabs at top (EN | ES | ZH | JA | KO)
   - "View all translations" section
   - Original language highlighted
   - Edit button in toolbar
   - "Re-translate" button
   - Metadata section (created by, dates)
   - Subtasks in current language
   - Delete button

3. **Create/Edit Todo Screen**
   - Language input selector ("I'm writing in...")
   - Title and notes fields
   - "Generate translations" toggle (default: on)
   - Loading indicator during AI generation
   - Preview of generated translations
   - Priority, due date, assignment pickers
   - Save/Cancel buttons

4. **Family Members Screen**
   - List of all members with:
     - Name
     - Profile color
     - Preferred language (flag icon)
     - Todo counts
   - Add member button (owner only)
   - Member profile on tap

5. **Settings Screen**
   - **My Preferred Language** (top priority: EN or ZH)
   - iCloud status indicator
   - Auto-translate settings (always on for EN + ZH)
   - **Additional Languages** (future: enable ES, JA, KO, etc.)
   - Default list selector
   - Notification preferences (with language)
   - Translation quality feedback
   - Primary tester: Mother-in-law (Chinese only)
   - App version and credits

### Design System

- **Colors**: System colors with accent customization
- **Typography**: SF Pro (supports all languages)
- **Icons**: SF Symbols + Language flags
- **Components**: Native SwiftUI components
- **Dark Mode**: Full support
- **RTL Support**: Arabic language layout
- **Accessibility**: VoiceOver in all languages

---

## CloudKit Schema (Multi-Language)

### Record Types

#### TodoItem (in Custom Zone)

- `id`: String (UUID)
- `primaryLanguage`: String
- `titleEN`: String
- `titleES`: String
- `titleZH`: String
- `titleJA`: String
- `titleKO`: String
- `notesEN`: String
- `notesES`: String
- `notesZH`: String
- `notesJA`: String
- `notesKO`: String
- `isCompleted`: Int64 (0/1)
- `createdDate`: Date/Time
- `completedDate`: Date/Time (optional)
- `dueDate`: Date/Time (optional)
- `priority`: Int64
- `assignedToUserId`: String (optional)
- `assignedToName`: String (optional)
- `createdByUserId`: String
- `createdByName`: String
- `lastModifiedDate`: Date/Time
- `parentList`: Reference to TodoList

#### Translation (in Custom Zone)

- `id`: String (UUID)
- `languageCode`: String
- `title`: String
- `notes`: String
- `lastModified`: Date/Time
- `generatedByAI`: Int64 (0/1)
- `parent`: Reference to TodoItem (or Subtask or TodoList)

#### Subtask (in Custom Zone)

- `id`: String (UUID)
- `primaryLanguage`: String
- `titleEN`: String
- `titleES`: String
- `titleZH`: String
- `titleJA`: String
- `titleKO`: String
- `isCompleted`: Int64
- `createdDate`: Date/Time
- `parent`: Reference to TodoItem

#### TodoList (in Custom Zone)

- `id`: String (UUID)
- `primaryLanguage`: String
- `nameEN`: String
- `nameES`: String
- `nameZH`: String
- `nameJA`: String
- `nameKO`: String
- `colorHex`: String
- `createdDate`: Date/Time
- `isDefault`: Int64 (0/1)
- `shareRecordID`: String (optional)
- `isOwned`: Int64 (0/1)

#### FamilyMember (in Custom Zone)

- `id`: String (UUID)
- `cloudKitUserId`: String
- `displayName`: String
- `email`: String
- `profileColor`: String
- `preferredLanguage`: String
- `addedDate`: Date/Time

### Estimated Record Sizes

- TodoItem with 2 default translations (EN + ZH): ~1-2 KB
- Translation record (additional language): ~1 KB each
- Family with 100 todos (EN + ZH only): ~100-200 KB
- Well within CloudKit 1MB record limit
- Much smaller than 5-language approach → faster sync

---

## Multi-Language Testing Strategy

### Language Coverage Testing

1. **Default Languages (Priority 1 - MVP)**
   - English (EN)
   - Chinese Simplified (ZH) - **Primary tester: Mother-in-law**

2. **Extended Languages (Priority 2 - Future)**
   - Spanish (ES)
   - Japanese (JA)
   - Korean (KO)
   - German (DE)
   - French (FR)
   - Portuguese (PT)
   - Italian (IT)
   - Arabic (AR) - RTL layout

3. **Test Scenarios (EN + ZH Focus)**
   - Create todo in English → Verify Chinese translation
   - Create todo in Chinese → Verify English translation
   - Test special characters (Chinese characters: 中文测试)
   - Test long text (100+ characters in both languages)
   - Test short text (1-2 characters)
   - Test mixed language input
   - Test emojis and special symbols
   - **Test with mother-in-law (Chinese-only speaker)**

### Multi-Language Family Testing

**Scenario 1: English-Spanish Household**

- Device A: User prefers English
- Device B: User prefers Spanish
- Create todo in English → Verify Spanish translation appears
- Create todo in Spanish → Verify English translation appears
- Both users see content in their language

**Scenario 2: Multi-Lingual Household (3+ Languages)**

- Device A: English user
- Device B: Spanish user
- Device C: Japanese user
- Verify all users see todos in their language
- Test assignment notifications in correct language
- Test due date formatting per locale

**Scenario 3: Translation Quality**

- Common phrases: "Buy milk", "Doctor appointment", "Pick up kids"
- Verify cultural appropriateness
- Verify idioms translate correctly
- Test shopping list items (food names)
- Test time references ("tomorrow", "next week")

---

## Performance Targets (Multi-Language)

- **App Launch**: < 1.5 seconds to first screen (FoundationModels session init)
- **Todo Creation (with AI)**: < 1 second for 2 language translations (EN + ZH)
- **CloudKit Sync**: < 5 seconds for todos with default translations
- **Initial Sync**: < 30 seconds for 100 todos with EN + ZH translations
- **Language Switch**: < 50ms to refresh UI (only 2 languages to check)
- **UI Responsiveness**: 60 FPS scrolling
- **Memory Usage**: < 60 MB typical, < 120 MB peak (FoundationModels + smaller dataset)
- **Translation Generation**: < 300ms per todo (2 languages vs 5)
- **Mother-in-law Test**: App must feel instant and responsive

---

## Privacy & Security (Multi-Language)

### On-Device AI Processing

- **All translation happens on-device** via FoundationModels
- **Zero data sent to servers** for translation
- **Works offline** after initial model download
- **No API costs** for translation
- **Private by design** - family todos never leave devices except via CloudKit

### Data Protection

- All data encrypted in transit (CloudKit HTTPS)
- Data at rest encrypted in user's iCloud account
- End-to-end encryption for private database
- Translations stored same as original content (encrypted)

---

## Future Enhancements (Post-V1)

### Advanced AI Features (iOS 26+)

- **Voice input** for todo creation (SpeechAnalyzer) in any language
- **Image-based todo creation** (scan receipts, shopping lists) with multi-language OCR
- **Smart suggestions** based on family patterns
- **Context-aware translations** (learn family vocabulary)
- **Translation memory** (reuse translations for common phrases)

### Collaboration Features

- **Comments** on todos (with translations)
- **@mentions** with notification in preferred language
- **Activity feed** showing who did what (in viewer's language)
- **Voice notes** with transcription and translation

### Advanced Translation Features

- **Dialect support** (ES-MX vs ES-ES, ZH-CN vs ZH-TW)
- **Formality levels** (formal vs casual translations)
- **Regional vocabulary** (UK vs US English)
- **Translation voting** (family votes on best translation)
- **Manual translation override** (keep AI but allow edits)

---

## Success Metrics

### Technical Metrics

- **Translation Generation Success Rate**: > 98%
- **Translation Sync Success Rate**: > 99%
- **Crash-Free Sessions**: > 99.5%
- **Average Translation Time**: < 500ms per todo
- **Multi-Language Sync Success**: > 99%

### User Engagement Metrics

- **Multi-Language Households**: % of families using 2+ languages
- **Translation Usage**: % of todos viewed in non-primary language
- **Language Distribution**: Which languages most popular
- **AI Translation Acceptance**: % of translations kept vs edited

---

## Development Timeline Summary

| Phase     | Duration    | Focus                                                             |
| --------- | ----------- | ----------------------------------------------------------------- |
| Phase 1   | Week 1      | Foundation + Multi-language models + FoundationModels integration |
| Phase 2   | Week 2      | AI-powered multi-language todo creation                           |
| Phase 3   | Week 3      | CloudKit integration with translation sync                        |
| Phase 4   | Week 4      | Family member language preferences                                |
| Phase 5   | Week 5      | Advanced multi-language features                                  |
| Phase 6   | Week 6      | Multi-language testing & optimization                             |
| **Total** | **6 weeks** | **Multi-lingual MVP to production**                               |

---

## Conclusion

**Ohana Note** is designed from the ground up as a **bilingual family todo app (English + Chinese)**, leveraging Apple's FoundationModels framework to automatically generate high-quality translations. This ensures that every family member—whether they speak English, Chinese, or both—can create, read, and collaborate on todos in their preferred language.

**Primary Use Case**: English-speaking family members and Chinese-speaking family members (like mother-in-law) can seamlessly share todos, with each person viewing content in their preferred language.

### Key Differentiators

1. **🌍 Bilingual First (EN + ZH)**: Every todo automatically translated to English and Chinese
2. **🤖 On-Device AI**: Private, fast, offline-capable translation via FoundationModels
3. **👨‍👩‍👧‍👦 Family-Focused**: Perfect for English-Chinese households
4. **☁️ CloudKit Sync**: Both translations sync seamlessly across devices
5. **💪 Offline Support**: Create and translate todos without internet
6. **🔒 Privacy-Preserving**: All translation happens on-device, no external APIs
7. **🔧 Configurable**: Can enable additional languages (ES, JA, KO, etc.) later
8. **👵 Tested with Chinese-only speaker**: Mother-in-law as primary tester

### Technical Highlights

- **Optimized storage**: EN + ZH inline for instant access
- **CloudKit-compatible**: All models follow Swift Data + CloudKit constraints
- **Smart fallback logic**: Always shows content (preferred → English → Chinese)
- **Translation quality tracking**: AI-generated vs manually edited
- **Culturally appropriate**: Natural Chinese translations, not literal word-for-word
- **Fast generation**: Only 2 translations = faster todo creation (< 1 second)
- **Small record size**: ~1-2KB per todo vs 3-5KB with 5 languages
- **Extensible**: Architecture supports adding more languages via settings

**Next Steps**: Begin Phase 1 with Xcode project setup, multi-lingual Swift Data models, and FoundationModels integration.

---

## Risk Mitigation (Multi-Language Specific)

### Technical Risks

| Risk                                 | Impact | Probability | Mitigation                                              |
| ------------------------------------ | ------ | ----------- | ------------------------------------------------------- |
| FoundationModels API changes         | High   | Low         | Monitor WWDC updates, abstract AI layer                 |
| Translation quality issues           | High   | Medium      | User feedback, manual override capability               |
| iOS 26+ requirement limits users     | Medium | High        | Clear minimum version in App Store, worth the trade-off |
| Large record sizes with translations | Medium | Low         | Hybrid storage, only generate needed languages          |
| Translation sync failures            | High   | Low         | Retry logic, queue generation, fallback to English      |

### User Experience Risks

| Risk                                         | Impact | Probability | Mitigation                                        |
| -------------------------------------------- | ------ | ----------- | ------------------------------------------------- |
| AI translations culturally inappropriate     | High   | Low         | Quality testing, manual override, feedback system |
| Confusion about which language is "original" | Medium | Medium      | Clear UI indicators, original badge               |
| Overwhelming with too many languages         | Low    | Medium      | Default to 5 core, allow customization            |
| Family members prefer different dialects     | Medium | Medium      | Support common dialects in Phase 2+               |

---

**This plan prioritizes multi-lingual functionality as the core feature, ensuring Ohana Note serves multi-language households better than any competing todo app.**
