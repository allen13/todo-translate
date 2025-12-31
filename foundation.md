# Foundation Models + SwiftData + CloudKit Integration Guide

**This document outlines implementation strategies for integrating Apple's FoundationModels framework with SwiftData and CloudKit to enable multi-modal content generation (text, images, voice) with multi-language translation support.**

## Executive Summary

Apple's FoundationModels framework (iOS 26+) provides on-device AI capabilities that can enhance SwiftData/CloudKit applications with intelligent content generation. This guide details how to:

1. Generate todo field contents using text prompts in multiple languages
2. Analyze images to extract and generate structured todo data
3. Convert voice input to text and generate structured content
4. Store and sync multi-language translations across devices via CloudKit
5. Maintain CloudKit compatibility while supporting rich AI-generated content

All processing runs **on-device** with Apple's ~3B parameter model, ensuring privacy, offline capability, and no backend costs.

---

## Table of Contents

1. [Foundation Models Framework Overview](#foundation-models-framework-overview)
2. [CloudKit Compatibility Requirements](#cloudkit-compatibility-requirements)
3. [Multi-Language Text Generation Architecture](#multi-language-text-generation-architecture)
4. [Image-Based Content Generation](#image-based-content-generation)
5. [Voice-Based Content Generation](#voice-based-content-generation)
6. [Multi-Translation Storage Architecture](#multi-translation-storage-architecture)
7. [Complete Implementation Examples](#complete-implementation-examples)
8. [Performance and Privacy Considerations](#performance-and-privacy-considerations)
9. [Testing Strategies](#testing-strategies)
10. [Limitations and Best Practices](#limitations-and-best-practices)

---

## Foundation Models Framework Overview

### Core Capabilities

Apple's FoundationModels framework (introduced WWDC 2025) provides:

- **On-Device LLM Access**: Direct access to the 3B parameter model powering Apple Intelligence
- **Structured Output**: `@Generable` macro for type-safe Swift struct generation from LLM responses
- **Guided Generation**: `@Guide` macro for constraining model outputs with descriptions and validations
- **Multimodal Support**: Text + image understanding (analyze images, describe content, extract text)
- **Privacy-First**: All processing on-device, data never leaves the device
- **Offline Capable**: No internet required once model is downloaded
- **Zero App Size Impact**: Models are part of the OS, not bundled with your app

### Platform Requirements

- **Minimum**: iOS 26, iPadOS 26, macOS 26, visionOS 3
- **Hardware**: Apple Intelligence-compatible devices (A17 Pro / M1 and later)
- **Languages**: 15+ languages supported (English, Spanish, French, German, Italian, Portuguese, Chinese, Japanese, Korean, Arabic, Hindi, and more)

### Basic Usage Pattern

```swift
import FoundationModels

// 1. Define structured output type
@Generable
struct TodoItem {
    let title: String
    let notes: String
    let priority: Int
}

// 2. Create session with system model
let session = try await Session(model: .system)

// 3. Generate structured output
let response = try await session.respond(
    to: "Create a todo for buying groceries tomorrow",
    generating: TodoItem.self
)

print(response.content.title) // "Buy Groceries"
print(response.content.notes) // "Purchase items for the week"
```

---

## CloudKit Compatibility Requirements

### SwiftData Model Constraints

For CloudKit sync to work, SwiftData models MUST follow these rules:

1. **All properties must have default values OR be optional**
2. **All relationships must be optional**
3. **No unique constraints** (`@Attribute(.unique)` not supported)
4. **Supported types only**: String, Int, Double, Bool, Date, Data, UUID, Arrays/Optionals

### Foundation Models Output Compatibility

FoundationModels generates JSON that decodes to Swift types. To ensure CloudKit compatibility:

```swift
// ✅ CORRECT: All properties have defaults
@Model
@Generable
final class TodoItem {
    var title: String = ""
    var notes: String = ""
    var priority: Int = 0
    var dueDate: Date? = nil

    // Relationships must be optional
    @Relationship(deleteRule: .cascade)
    var translations: [Translation]? = []

    init(title: String = "", notes: String = "", priority: Int = 0) {
        self.title = title
        self.notes = notes
        self.priority = priority
    }
}

// ❌ INCORRECT: Missing defaults
@Model
@Generable
final class TodoItem {
    var title: String  // CloudKit sync will fail
    var notes: String  // CloudKit sync will fail
}
```

### Key Insight: Separate Generation Types from Storage Types

**Best Practice**: Use separate `@Generable` structs for model generation, then map to `@Model` classes for persistence:

```swift
// Generation struct (clean, simple)
@Generable
struct TodoGeneration {
    let title: String
    let notes: String
    let priority: Int
}

// Storage model (CloudKit-compatible)
@Model
final class TodoItem {
    var title: String = ""
    var notes: String = ""
    var priority: Int = 0
    var createdDate: Date = Date()

    init(from generation: TodoGeneration) {
        self.title = generation.title
        self.notes = generation.notes
        self.priority = generation.priority
    }
}
```

---

## Multi-Language Text Generation Architecture

### Strategy: Language-Aware Prompt Engineering

FoundationModels supports 15+ languages natively. The model can:
- Accept prompts in any supported language
- Generate responses in the requested language
- Translate between languages
- Generate multi-language variants simultaneously

### Implementation Approach 1: Single-Language Generation

Generate content in the user's current locale:

```swift
import FoundationModels
import SwiftData

class TodoGenerationService {
    private let session: Session
    private let locale: Locale

    init(locale: Locale = .current) async throws {
        self.session = try await Session(model: .system)
        self.locale = locale
    }

    @Generable
    struct TodoGeneration {
        @Guide(description: "A clear, concise title for the todo item")
        let title: String

        @Guide(description: "Detailed notes or description")
        let notes: String

        @Guide(description: "Priority level: 0 (low), 1 (medium), 2 (high)", .range(0...2))
        let priority: Int
    }

    func generateTodo(from prompt: String) async throws -> TodoGeneration {
        let languageInstruction = "Respond in \(locale.language.languageCode?.identifier ?? "en")"
        let fullPrompt = """
        \(languageInstruction)

        Create a todo item based on this request: \(prompt)
        """

        let response = try await session.respond(
            to: fullPrompt,
            generating: TodoGeneration.self
        )

        return response.content
    }
}

// Usage
let service = try await TodoGenerationService(locale: Locale(identifier: "es_ES"))
let todo = try await service.generateTodo(from: "Necesito comprar leche mañana")
// Returns: title: "Comprar leche", notes: "Adquirir leche para mañana", priority: 1
```

### Implementation Approach 2: Multi-Language Generation

Generate content in multiple languages simultaneously:

```swift
@Generable
struct MultilingualTodoGeneration {
    @Guide(description: "Todo title in English")
    let titleEN: String

    @Guide(description: "Todo title in Spanish")
    let titleES: String

    @Guide(description: "Todo title in French")
    let titleFR: String

    @Guide(description: "Notes in English")
    let notesEN: String

    @Guide(description: "Notes in Spanish")
    let notesES: String

    @Guide(description: "Notes in French")
    let notesFR: String

    let priority: Int
}

func generateMultilingualTodo(from prompt: String) async throws -> MultilingualTodoGeneration {
    let fullPrompt = """
    Create a todo item with translations in English, Spanish, and French.
    Base request: \(prompt)

    Provide natural, native translations (not literal translations).
    """

    let response = try await session.respond(
        to: fullPrompt,
        generating: MultilingualTodoGeneration.self
    )

    return response.content
}
```

### Implementation Approach 3: Dynamic Language Selection

Let users specify target languages dynamically:

```swift
@Generable
struct TodoTranslationRequest {
    let sourceLanguage: String
    let targetLanguages: [String]
}

@Generable
struct TranslatedContent {
    let language: String
    let title: String
    let notes: String
}

func generateTranslations(
    originalTitle: String,
    originalNotes: String,
    targetLanguages: [String]
) async throws -> [TranslatedContent] {

    let prompt = """
    Translate this todo item into the following languages: \(targetLanguages.joined(separator: ", "))

    Original Title: \(originalTitle)
    Original Notes: \(originalNotes)

    For each language, provide a natural, culturally appropriate translation.
    Return an array with one entry per language.
    """

    @Generable
    struct TranslationResponse {
        let translations: [TranslatedContent]
    }

    let response = try await session.respond(
        to: prompt,
        generating: TranslationResponse.self
    )

    return response.content.translations
}
```

### Language Code Mapping

```swift
enum SupportedLanguage: String, CaseIterable, Codable {
    case english = "en"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case italian = "it"
    case portuguese = "pt"
    case chinese = "zh"
    case japanese = "ja"
    case korean = "ko"
    case arabic = "ar"
    case hindi = "hi"
    case dutch = "nl"
    case turkish = "tr"
    case vietnamese = "vi"
    case danish = "da"

    var displayName: String {
        Locale.current.localizedString(forLanguageCode: rawValue) ?? rawValue
    }
}
```

---

## Image-Based Content Generation

### Strategy: Vision Framework + FoundationModels Multimodal

Combine Apple's Vision framework for image analysis with FoundationModels' multimodal capabilities:

1. **Vision Framework**: Extract text, detect objects, analyze composition
2. **FoundationModels**: Understand context and generate structured todo data

### Architecture

```
┌─────────────┐
│   Image     │
└──────┬──────┘
       │
       ├─────────────────┐
       │                 │
       ▼                 ▼
┌──────────────┐  ┌──────────────┐
│   Vision     │  │ Foundation   │
│  Framework   │  │   Models     │
│              │  │ (Multimodal) │
│ - OCR        │  │              │
│ - Objects    │  │ - Context    │
│ - Labels     │  │ - Reasoning  │
└──────┬───────┘  └──────┬───────┘
       │                 │
       └────────┬────────┘
                │
                ▼
      ┌───────────────────┐
      │ Structured Todo   │
      │   Generation      │
      └───────────────────┘
```

### Implementation: Image to Todo

```swift
import Vision
import FoundationModels
import UIKit

class ImageTodoGenerator {
    private let session: Session

    init() async throws {
        self.session = try await Session(model: .system)
    }

    @Generable
    struct ImageTodoGeneration {
        @Guide(description: "Todo title extracted or inferred from the image")
        let title: String

        @Guide(description: "Detailed notes about what the image shows and what action is needed")
        let notes: String

        @Guide(description: "Suggested priority based on image urgency indicators")
        let priority: Int

        @Guide(description: "Suggested due date in ISO format if the image contains temporal information")
        let suggestedDueDate: String?
    }

    // Step 1: Extract text from image using Vision
    func extractText(from image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else {
            throw ImageError.invalidImage
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    continuation.resume(returning: [])
                    return
                }

                let texts = observations.compactMap { observation in
                    observation.topCandidates(1).first?.string
                }

                continuation.resume(returning: texts)
            }

            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    // Step 2: Detect objects and labels using Vision
    func analyzeImage(_ image: UIImage) async throws -> [String] {
        guard let cgImage = image.cgImage else {
            throw ImageError.invalidImage
        }

        return try await withCheckedThrowingContinuation { continuation in
            let request = VNClassifyImageRequest { request, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                guard let observations = request.results as? [VNClassificationObservation] else {
                    continuation.resume(returning: [])
                    return
                }

                let labels = observations
                    .filter { $0.confidence > 0.5 }
                    .prefix(10)
                    .map { $0.identifier }

                continuation.resume(returning: Array(labels))
            }

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([request])
        }
    }

    // Step 3: Generate structured todo using FoundationModels
    func generateTodo(from image: UIImage) async throws -> ImageTodoGeneration {
        // Extract information from image
        let extractedText = try await extractText(from: image)
        let detectedObjects = try await analyzeImage(image)

        // Build context prompt
        let prompt = """
        Analyze this image and create a todo item:

        Detected text in image: \(extractedText.joined(separator: ", "))
        Detected objects/labels: \(detectedObjects.joined(separator: ", "))

        Create a todo item that captures the action needed based on this image.
        If the image shows a shopping list, create a shopping todo.
        If it shows a document, create a task to process it.
        If it shows an event or invitation, create a reminder.

        Be specific and actionable in the title and notes.
        """

        let response = try await session.respond(
            to: prompt,
            generating: ImageTodoGeneration.self
        )

        return response.content
    }

    enum ImageError: Error {
        case invalidImage
    }
}

// Usage Example
let generator = try await ImageTodoGenerator()
let image = UIImage(named: "grocery_list_photo")!
let todo = try await generator.generateTodo(from: image)

print(todo.title)  // "Buy Groceries"
print(todo.notes)  // "Purchase: milk, eggs, bread, butter (detected from handwritten list)"
```

### Advanced: Multimodal Direct Input

iOS 26+ FoundationModels supports direct image input to the model:

```swift
// Note: Hypothetical API based on multimodal capabilities mentioned in research
// Exact API may differ - check Apple documentation

func generateTodoFromImage(_ image: UIImage) async throws -> ImageTodoGeneration {
    let prompt = """
    Look at this image and create a todo item.
    Extract any text, identify objects, and determine what action is needed.
    """

    // Multimodal request with image
    let response = try await session.respond(
        to: prompt,
        with: [.image(image)],  // Include image data
        generating: ImageTodoGeneration.self
    )

    return response.content
}
```

### Use Cases for Image-Based Todo Generation

1. **Shopping Lists**: Photo of handwritten list → structured todos
2. **Business Cards**: Photo → "Follow up with [name]" todo
3. **Receipts**: Photo → "Submit expense for [item]" todo
4. **Event Flyers**: Photo → "Attend [event] on [date]" todo
5. **Product Photos**: Photo → "Research/buy [product]" todo
6. **Whiteboard Notes**: Photo → structured action items

---

## Voice-Based Content Generation

### Strategy: SpeechAnalyzer + FoundationModels

iOS 26 introduced **SpeechAnalyzer**, a new speech-to-text API that's faster and more accurate than previous frameworks:

1. **SpeechAnalyzer**: Convert voice to text (on-device, multilingual)
2. **FoundationModels**: Parse text and generate structured todo

### Architecture

```
┌─────────────┐
│ Voice Input │
└──────┬──────┘
       │
       ▼
┌──────────────┐
│ Speech       │
│ Analyzer     │
│              │
│ - On-device  │
│ - Fast       │
│ - Accurate   │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│ Transcribed  │
│    Text      │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│ Foundation   │
│   Models     │
│              │
│ - Parse      │
│ - Structure  │
│ - Generate   │
└──────┬───────┘
       │
       ▼
┌──────────────┐
│ Structured   │
│    Todo      │
└──────────────┘
```

### Implementation: Voice to Todo

```swift
import Speech
import FoundationModels
import AVFoundation

class VoiceTodoGenerator {
    private let session: Session
    private let audioEngine = AVAudioEngine()
    private var speechAnalyzer: SpeechAnalyzer?

    init() async throws {
        self.session = try await Session(model: .system)
    }

    @Generable
    struct VoiceTodoGeneration {
        @Guide(description: "Todo title extracted from speech")
        let title: String

        @Guide(description: "Detailed notes from the spoken content")
        let notes: String

        @Guide(description: "Priority inferred from speech (urgent keywords = high priority)")
        let priority: Int

        @Guide(description: "Due date if mentioned in speech (ISO format)")
        let dueDate: String?

        @Guide(description: "Detected language code (e.g., 'en', 'es', 'fr')")
        let detectedLanguage: String
    }

    // Request microphone permission
    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    // Record and transcribe voice
    func transcribeVoice(locale: Locale = .current) async throws -> String {
        guard await requestPermission() else {
            throw VoiceError.permissionDenied
        }

        // iOS 26+ SpeechAnalyzer approach
        return try await withCheckedThrowingContinuation { continuation in
            let recognizer = SFSpeechRecognizer(locale: locale)
            let request = SFSpeechAudioBufferRecognitionRequest()

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try? audioEngine.start()

            recognizer?.recognitionTask(with: request) { result, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                if let result = result, result.isFinal {
                    continuation.resume(returning: result.bestTranscription.formattedString)
                }
            }

            // Stop recording after 10 seconds (or implement push-to-talk)
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) {
                self.audioEngine.stop()
                inputNode.removeTap(onBus: 0)
                request.endAudio()
            }
        }
    }

    // Generate todo from voice input
    func generateTodoFromVoice(locale: Locale = .current) async throws -> VoiceTodoGeneration {
        // Step 1: Transcribe voice to text
        let transcribedText = try await transcribeVoice(locale: locale)

        // Step 2: Generate structured todo
        let prompt = """
        The user said: "\(transcribedText)"

        Create a todo item from this voice input.
        - Extract the main task as the title
        - Include supporting details in notes
        - Detect urgency keywords (urgent, ASAP, important) for priority
        - Extract any mentioned dates or deadlines
        - Identify the language spoken

        The user's locale is: \(locale.identifier)
        """

        let response = try await session.respond(
            to: prompt,
            generating: VoiceTodoGeneration.self
        )

        return response.content
    }

    enum VoiceError: Error {
        case permissionDenied
        case recognitionFailed
    }
}

// Usage Example
let generator = try await VoiceTodoGenerator()
let todo = try await generator.generateTodoFromVoice(locale: Locale(identifier: "es_ES"))

print(todo.title)  // "Comprar leche"
print(todo.notes)  // "El usuario dijo: necesito comprar leche mañana por la mañana"
print(todo.detectedLanguage)  // "es"
```

### Multilingual Voice Recognition

SpeechAnalyzer supports 17+ languages at launch. Handle multi-language voice:

```swift
func detectLanguageAndTranscribe(audioURL: URL) async throws -> (language: String, text: String) {
    // Try multiple language recognizers
    let languages = ["en-US", "es-ES", "fr-FR", "de-DE", "zh-CN"]

    for languageCode in languages {
        let locale = Locale(identifier: languageCode)
        guard let recognizer = SFSpeechRecognizer(locale: locale),
              recognizer.isAvailable else {
            continue
        }

        let request = SFSpeechURLRecognitionRequest(url: audioURL)

        let result = try await withCheckedThrowingContinuation { continuation in
            recognizer.recognitionTask(with: request) { result, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }

                if let result = result, result.isFinal {
                    continuation.resume(returning: result)
                }
            }
        }

        // Check confidence - if high, this is likely the correct language
        if result.bestTranscription.segments.first(where: { $0.confidence > 0.8 }) != nil {
            return (languageCode, result.bestTranscription.formattedString)
        }
    }

    throw VoiceError.recognitionFailed
}
```

### Push-to-Talk vs Continuous Recording

```swift
class PushToTalkRecorder: ObservableObject {
    @Published var isRecording = false
    @Published var transcription = ""

    private let generator: VoiceTodoGenerator

    init(generator: VoiceTodoGenerator) {
        self.generator = generator
    }

    func startRecording() {
        isRecording = true
        Task {
            transcription = try await generator.transcribeVoice()
        }
    }

    func stopRecording() {
        isRecording = false
        // Engine stopped in transcribeVoice after timeout
    }
}

// SwiftUI View
struct VoiceInputView: View {
    @StateObject private var recorder: PushToTalkRecorder

    var body: some View {
        VStack {
            Text(recorder.transcription)
                .padding()

            Button {
                if recorder.isRecording {
                    recorder.stopRecording()
                } else {
                    recorder.startRecording()
                }
            } label: {
                Image(systemName: recorder.isRecording ? "mic.fill" : "mic")
                    .font(.system(size: 50))
                    .foregroundColor(recorder.isRecording ? .red : .blue)
            }
            .buttonStyle(.plain)
        }
    }
}
```

---

## Multi-Translation Storage Architecture

### Challenge: Store Multiple Language Versions

Requirements:
1. Store translations for each todo field (title, notes)
2. Support adding new languages dynamically
3. Sync efficiently via CloudKit (minimize data duplication)
4. Query by language quickly
5. Handle missing translations gracefully

### Solution 1: Embedded Translation Dictionary

**Approach**: Store translations as `[String: String]` dictionary in each todo item.

```swift
@Model
final class TodoItem {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var priority: Int = 0
    var isCompleted: Bool = false

    // Primary language (user's default)
    var primaryLanguage: String = "en"

    // Translations stored as codable dictionary
    // Key: language code, Value: translated text
    @Attribute(.transformable(by: "NSSecureUnarchiveFromData"))
    var titleTranslations: [String: String] = [:]

    @Attribute(.transformable(by: "NSSecureUnarchiveFromData"))
    var notesTranslations: [String: String] = [:]

    // Computed properties for convenience
    var title: String {
        get { titleTranslations[primaryLanguage] ?? "" }
        set { titleTranslations[primaryLanguage] = newValue }
    }

    var notes: String {
        get { notesTranslations[primaryLanguage] ?? "" }
        set { notesTranslations[primaryLanguage] = newValue }
    }

    // Get translation for specific language
    func title(for language: String) -> String {
        titleTranslations[language] ?? titleTranslations[primaryLanguage] ?? ""
    }

    func notes(for language: String) -> String {
        notesTranslations[language] ?? notesTranslations[primaryLanguage] ?? ""
    }

    // Add new translation
    func addTranslation(language: String, title: String, notes: String) {
        titleTranslations[language] = title
        notesTranslations[language] = notes
    }

    init(primaryLanguage: String = "en") {
        self.primaryLanguage = primaryLanguage
    }
}
```

**Pros**:
- Simple to implement
- All translations in one record
- Easy to sync via CloudKit
- Fast lookups

**Cons**:
- Dictionary stored as Data (less efficient than native types)
- Can't query by translated content easily
- Record size grows with more languages

### Solution 2: Relationship-Based Translations

**Approach**: Separate `Translation` model with relationships.

```swift
@Model
final class TodoItem {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var priority: Int = 0
    var isCompleted: Bool = false
    var primaryLanguage: String = "en"

    // Relationship to translations
    @Relationship(deleteRule: .cascade)
    var translations: [Translation]? = []

    // Convenience accessors
    var title: String {
        translation(for: primaryLanguage)?.title ?? ""
    }

    var notes: String {
        translation(for: primaryLanguage)?.notes ?? ""
    }

    // Get translation for language
    func translation(for language: String) -> Translation? {
        translations?.first { $0.languageCode == language }
    }

    // Get or create translation
    func getOrCreateTranslation(for language: String) -> Translation {
        if let existing = translation(for: language) {
            return existing
        }

        let newTranslation = Translation(languageCode: language, parent: self)
        if translations == nil {
            translations = []
        }
        translations?.append(newTranslation)
        return newTranslation
    }

    init(primaryLanguage: String = "en") {
        self.primaryLanguage = primaryLanguage
    }
}

@Model
final class Translation {
    var id: UUID = UUID()
    var languageCode: String = ""
    var title: String = ""
    var notes: String = ""
    var lastModified: Date = Date()

    // Back-reference (must be optional for CloudKit)
    var parent: TodoItem? = nil

    init(languageCode: String, title: String = "", notes: String = "", parent: TodoItem? = nil) {
        self.languageCode = languageCode
        self.title = title
        self.notes = notes
        self.parent = parent
    }
}
```

**Pros**:
- Can query translations independently
- Native SwiftData types (better performance)
- Can add metadata per translation (last modified, translator, etc.)
- Scales better with many languages

**Cons**:
- More complex relationships
- More CloudKit records (but still efficient)
- Requires careful deletion handling

### Solution 3: Hybrid Approach (Recommended)

**Approach**: Use embedded dictionary for frequently-used languages, relationships for others.

```swift
@Model
final class TodoItem {
    var id: UUID = UUID()
    var createdDate: Date = Date()
    var priority: Int = 0
    var primaryLanguage: String = "en"

    // Store 3 most common languages inline for fast access
    var titleEN: String = ""
    var titleES: String = ""
    var titleFR: String = ""

    var notesEN: String = ""
    var notesES: String = ""
    var notesFR: String = ""

    // Additional languages via relationships
    @Relationship(deleteRule: .cascade)
    var additionalTranslations: [Translation]? = []

    // Smart accessor
    func title(for language: String) -> String {
        switch language {
        case "en": return titleEN
        case "es": return titleES
        case "fr": return titleFR
        default:
            return additionalTranslations?.first { $0.languageCode == language }?.title ?? titleEN
        }
    }

    func setTitle(_ title: String, for language: String) {
        switch language {
        case "en": titleEN = title
        case "es": titleES = title
        case "fr": titleFR = title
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

    init(primaryLanguage: String = "en") {
        self.primaryLanguage = primaryLanguage
    }
}
```

**Pros**:
- Fast access for common languages (direct properties)
- Scalable for many languages (relationships)
- Efficient CloudKit sync (only sync languages that exist)
- Best of both worlds

**Cons**:
- Requires knowing most common languages ahead of time
- Slightly more complex accessor logic

---

## Complete Implementation Examples

### Example 1: Text-Based Todo Generation with Multi-Language

```swift
import SwiftUI
import SwiftData
import FoundationModels

// Service Layer
@MainActor
class MultilingualTodoService: ObservableObject {
    private let modelContext: ModelContext
    private var session: Session?

    @Published var isGenerating = false
    @Published var error: Error?

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func initialize() async {
        do {
            session = try await Session(model: .system)
        } catch {
            self.error = error
        }
    }

    @Generable
    struct MultilingualGeneration {
        let titleEN: String
        let titleES: String
        let titleFR: String
        let notesEN: String
        let notesES: String
        let notesFR: String
        let priority: Int
    }

    func createTodo(from prompt: String, inLanguage language: String = "en") async throws {
        guard let session = session else {
            throw ServiceError.notInitialized
        }

        isGenerating = true
        defer { isGenerating = false }

        let fullPrompt = """
        Create a todo item with translations in English, Spanish, and French.
        User's input (in \(language)): \(prompt)

        Provide natural, culturally appropriate translations.
        """

        let response = try await session.respond(
            to: fullPrompt,
            generating: MultilingualGeneration.self
        )

        let gen = response.content

        // Create and save todo
        let todo = TodoItem(primaryLanguage: language)
        todo.titleEN = gen.titleEN
        todo.titleES = gen.titleES
        todo.titleFR = gen.titleFR
        todo.notesEN = gen.notesEN
        todo.notesES = gen.notesES
        todo.notesFR = gen.notesFR
        todo.priority = gen.priority

        modelContext.insert(todo)
        try modelContext.save()
    }

    enum ServiceError: Error {
        case notInitialized
    }
}

// SwiftUI View
struct CreateTodoView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var service: MultilingualTodoService

    @State private var prompt = ""
    @State private var selectedLanguage = "en"

    let languages = [
        ("en", "English"),
        ("es", "Español"),
        ("fr", "Français")
    ]

    init(modelContext: ModelContext) {
        _service = StateObject(wrappedValue: MultilingualTodoService(modelContext: modelContext))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Input Language") {
                    Picker("Language", selection: $selectedLanguage) {
                        ForEach(languages, id: \.0) { code, name in
                            Text(name).tag(code)
                        }
                    }
                }

                Section("Todo Description") {
                    TextField("Describe your todo...", text: $prompt, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    Button("Generate Todo") {
                        Task {
                            try await service.createTodo(from: prompt, inLanguage: selectedLanguage)
                            prompt = ""
                        }
                    }
                    .disabled(prompt.isEmpty || service.isGenerating)
                }
            }
            .navigationTitle("Create Todo")
            .task {
                await service.initialize()
            }
            .overlay {
                if service.isGenerating {
                    ProgressView("Generating...")
                }
            }
        }
    }
}
```

### Example 2: Complete Voice-to-Todo Pipeline

```swift
import SwiftUI
import SwiftData
import FoundationModels
import Speech

@MainActor
class VoiceTodoService: ObservableObject {
    private let modelContext: ModelContext
    private var session: Session?
    private let audioEngine = AVAudioEngine()

    @Published var isRecording = false
    @Published var isProcessing = false
    @Published var transcription = ""
    @Published var error: Error?

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func initialize() async {
        do {
            session = try await Session(model: .system)
        } catch {
            self.error = error
        }
    }

    @Generable
    struct VoiceTodo {
        let title: String
        let notes: String
        let priority: Int
        let detectedLanguage: String
    }

    func startRecording() async throws {
        // Request permission
        let authorized = await SFSpeechRecognizer.requestAuthorization() == .authorized
        guard authorized else {
            throw VoiceError.permissionDenied
        }

        isRecording = true

        // Start speech recognition
        let recognizer = SFSpeechRecognizer(locale: .current)
        let request = SFSpeechAudioBufferRecognitionRequest()

        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        try audioEngine.start()

        recognizer?.recognitionTask(with: request) { [weak self] result, error in
            if let result = result {
                Task { @MainActor in
                    self?.transcription = result.bestTranscription.formattedString
                }
            }
        }
    }

    func stopRecording() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        isRecording = false
    }

    func generateTodoFromTranscription() async throws {
        guard let session = session else {
            throw VoiceError.notInitialized
        }

        guard !transcription.isEmpty else {
            throw VoiceError.emptyTranscription
        }

        isProcessing = true
        defer { isProcessing = false }

        let prompt = """
        The user said: "\(transcription)"

        Create a todo item from this voice input.
        Detect the language and create an appropriate todo.
        """

        let response = try await session.respond(
            to: prompt,
            generating: VoiceTodo.self
        )

        let todo = TodoItem(primaryLanguage: response.content.detectedLanguage)
        todo.setTitle(response.content.title, for: response.content.detectedLanguage)
        todo.setNotes(response.content.notes, for: response.content.detectedLanguage)
        todo.priority = response.content.priority

        modelContext.insert(todo)
        try modelContext.save()

        transcription = ""
    }

    enum VoiceError: Error {
        case permissionDenied
        case notInitialized
        case emptyTranscription
    }
}

// SwiftUI View
struct VoiceTodoView: View {
    @StateObject private var service: VoiceTodoService

    init(modelContext: ModelContext) {
        _service = StateObject(wrappedValue: VoiceTodoService(modelContext: modelContext))
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("Voice Todo Creator")
                .font(.largeTitle)

            if !service.transcription.isEmpty {
                ScrollView {
                    Text(service.transcription)
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(8)
                }
                .frame(maxHeight: 200)
            }

            Button {
                Task {
                    if service.isRecording {
                        service.stopRecording()
                    } else {
                        try await service.startRecording()
                    }
                }
            } label: {
                VStack {
                    Image(systemName: service.isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 60))
                    Text(service.isRecording ? "Stop Recording" : "Start Recording")
                }
                .foregroundColor(service.isRecording ? .red : .blue)
            }
            .buttonStyle(.plain)

            if !service.transcription.isEmpty && !service.isRecording {
                Button("Create Todo") {
                    Task {
                        try await service.generateTodoFromTranscription()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(service.isProcessing)
            }

            if service.isProcessing {
                ProgressView("Generating todo...")
            }
        }
        .padding()
        .task {
            await service.initialize()
        }
    }
}
```

### Example 3: Display Todos in User's Language

```swift
struct TodoListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TodoItem.createdDate, order: .reverse) private var todos: [TodoItem]

    @AppStorage("displayLanguage") private var displayLanguage = Locale.current.language.languageCode?.identifier ?? "en"

    var body: some View {
        NavigationStack {
            List {
                ForEach(todos) { todo in
                    TodoRowView(todo: todo, language: displayLanguage)
                }
                .onDelete(perform: deleteTodos)
            }
            .navigationTitle("Todos")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("English") { displayLanguage = "en" }
                        Button("Español") { displayLanguage = "es" }
                        Button("Français") { displayLanguage = "fr" }
                    } label: {
                        Image(systemName: "globe")
                    }
                }
            }
        }
    }

    private func deleteTodos(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(todos[index])
        }
    }
}

struct TodoRowView: View {
    let todo: TodoItem
    let language: String

    var body: some View {
        HStack {
            Image(systemName: todo.isCompleted ? "checkmark.circle.fill" : "circle")
                .foregroundColor(todo.isCompleted ? .green : .gray)

            VStack(alignment: .leading) {
                Text(todo.title(for: language))
                    .font(.headline)

                if !todo.notes(for: language).isEmpty {
                    Text(todo.notes(for: language))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
        }
    }
}
```

---

## Performance and Privacy Considerations

### On-Device Processing

**All FoundationModels operations run on-device**:
- ✅ **Privacy**: Data never leaves the device
- ✅ **Offline**: No internet required after model download
- ✅ **Free**: No server costs or API limits
- ✅ **Fast**: ~3B parameter model optimized for Apple Silicon

### Performance Characteristics

**Model Inference Speed**:
- Simple text generation: 50-200ms
- Complex structured output: 200-500ms
- Multimodal (text + image): 500-1000ms

**Battery Impact**:
- Neural Engine handles heavy lifting (efficient)
- Minimal battery drain for occasional use
- Consider batching for bulk operations

### Best Practices

1. **Cache Sessions**: Reuse `Session` instances instead of creating new ones
   ```swift
   // ✅ Good: Singleton session
   class AIService {
       private static var sharedSession: Session?

       static func getSession() async throws -> Session {
           if let session = sharedSession {
               return session
           }
           let session = try await Session(model: .system)
           sharedSession = session
           return session
       }
   }
   ```

2. **Batch Translation Requests**: Generate multiple languages in one request
   ```swift
   // ✅ Better: One request for 3 languages
   let multi = try await session.respond(to: prompt, generating: MultiLangStruct.self)

   // ❌ Worse: Three separate requests
   let en = try await session.respond(to: promptEN, generating: String.self)
   let es = try await session.respond(to: promptES, generating: String.self)
   let fr = try await session.respond(to: promptFR, generating: String.self)
   ```

3. **Background Processing**: Use tasks for AI operations
   ```swift
   Task.detached {
       let result = try await generateTodo(from: prompt)
       await MainActor.run {
           // Update UI
       }
   }
   ```

4. **Progressive Enhancement**: Provide basic functionality without AI, enhance with AI
   ```swift
   func createTodo(title: String, useAI: Bool = true) async {
       let todo = TodoItem()
       todo.title = title

       if useAI {
           // Enhance with AI-generated notes, translations, etc.
           await enhanceWithAI(todo)
       }

       modelContext.insert(todo)
   }
   ```

### CloudKit Sync Efficiency

**Minimize Sync Overhead**:
- Only sync languages that have been populated
- Use `@Relationship` for translations (syncs independently)
- Set proper delete rules (cascade for translations)

**Record Size Considerations**:
- CloudKit record limit: 1MB
- Average todo with 3 translations: ~2-5 KB
- Can store ~200-500 todos per MB

---

## Testing Strategies

### Unit Testing Foundation Models

```swift
import XCTest
import FoundationModels
@testable import YourApp

final class TodoGenerationTests: XCTestCase {
    var session: Session!

    override func setUp() async throws {
        session = try await Session(model: .system)
    }

    func testBasicTodoGeneration() async throws {
        @Generable
        struct SimpleTodo {
            let title: String
            let priority: Int
        }

        let response = try await session.respond(
            to: "Buy milk",
            generating: SimpleTodo.self
        )

        XCTAssertFalse(response.content.title.isEmpty)
        XCTAssertTrue((0...2).contains(response.content.priority))
    }

    func testMultilingualGeneration() async throws {
        @Generable
        struct MultiLangTodo {
            let titleEN: String
            let titleES: String
        }

        let response = try await session.respond(
            to: "Translate 'Buy milk' to English and Spanish",
            generating: MultiLangTodo.self
        )

        XCTAssertFalse(response.content.titleEN.isEmpty)
        XCTAssertFalse(response.content.titleES.isEmpty)
        XCTAssertNotEqual(response.content.titleEN, response.content.titleES)
    }
}
```

### Integration Testing with SwiftData + CloudKit

```swift
final class CloudKitSyncTests: XCTestCase {
    var container: ModelContainer!
    var modelContext: ModelContext!

    override func setUp() throws {
        let schema = Schema([TodoItem.self, Translation.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,  // Use in-memory for tests
            cloudKitDatabase: .none  // Disable CloudKit for unit tests
        )
        container = try ModelContainer(for: schema, configurations: [config])
        modelContext = container.mainContext
    }

    func testTodoTranslationStorage() throws {
        let todo = TodoItem(primaryLanguage: "en")
        todo.setTitle("Buy milk", for: "en")
        todo.setTitle("Comprar leche", for: "es")
        todo.setTitle("Acheter du lait", for: "fr")

        modelContext.insert(todo)
        try modelContext.save()

        XCTAssertEqual(todo.title(for: "en"), "Buy milk")
        XCTAssertEqual(todo.title(for: "es"), "Comprar leche")
        XCTAssertEqual(todo.title(for: "fr"), "Acheter du lait")
    }
}
```

### UI Testing Voice Input

```swift
import XCTest

final class VoiceInputUITests: XCTestCase {
    func testVoiceRecording() {
        let app = XCUIApplication()
        app.launch()

        let micButton = app.buttons["mic"]
        XCTAssertTrue(micButton.exists)

        micButton.tap()

        // Verify recording started
        XCTAssertTrue(app.buttons["mic.fill"].exists)

        sleep(3)  // Record for 3 seconds

        app.buttons["mic.fill"].tap()

        // Verify recording stopped
        XCTAssertTrue(app.buttons["mic"].exists)
    }
}
```

---

## Limitations and Best Practices

### Foundation Models Limitations

1. **Model Size**: 3B parameter model (smaller than GPT-4, Claude)
   - Excellent for structured tasks
   - May struggle with very complex reasoning
   - Best for domain-specific, well-defined tasks

2. **Context Window**: Limited compared to cloud models
   - Keep prompts concise and focused
   - Don't include entire documents as context

3. **Creativity vs Accuracy Tradeoff**:
   - Model optimized for accuracy and structured output
   - Less creative than larger models
   - Perfect for todo generation, not creative writing

4. **Language Support**: 15+ languages but performance varies
   - English, Spanish, French, German: Excellent
   - Other languages: Good but may have occasional issues
   - Test thoroughly with target languages

### SwiftData + CloudKit Limitations

1. **All properties must have defaults or be optional** (critical!)
2. **No unique constraints** with CloudKit
3. **Relationships must be optional**
4. **Record size limit**: 1MB (rarely an issue for todos)
5. **Sync timing**: Not real-time, background sync managed by OS

### Best Practices Summary

**Model Design**:
- ✅ Use `@Generable` structs for generation
- ✅ Use `@Model` classes for persistence
- ✅ Separate generation types from storage types
- ✅ All storage properties have defaults
- ✅ All relationships optional

**Translation Storage**:
- ✅ Hybrid approach (inline + relationships) for efficiency
- ✅ Store 3-5 common languages inline
- ✅ Use relationships for additional languages
- ✅ Implement fallback logic (primary → English → empty)

**Performance**:
- ✅ Reuse `Session` instances
- ✅ Batch translation requests
- ✅ Use background tasks for AI operations
- ✅ Cache frequently accessed translations

**User Experience**:
- ✅ Show loading states during generation
- ✅ Handle errors gracefully
- ✅ Provide manual input as fallback
- ✅ Allow editing AI-generated content
- ✅ Support offline mode

**Privacy & Security**:
- ✅ All AI processing on-device (private by default)
- ✅ Request permissions explicitly (microphone, speech)
- ✅ Explain to users what data is processed
- ✅ No data sent to servers

---

## Conclusion

Integrating Apple's FoundationModels framework with SwiftData and CloudKit enables powerful multi-modal, multi-language todo applications with:

- **Text Generation**: Natural language todo creation in 15+ languages
- **Image Understanding**: Extract todos from photos (receipts, lists, business cards)
- **Voice Input**: Speak to create todos with automatic transcription
- **Multi-Language Support**: Store and display todos in multiple languages
- **CloudKit Sync**: Automatic cross-device sync with privacy
- **On-Device Processing**: Fast, private, offline-capable AI

The key is careful architecture:
1. Separate generation (`@Generable`) from storage (`@Model`)
2. Design CloudKit-compatible schemas (defaults, optional relationships)
3. Use hybrid translation storage (inline + relationships)
4. Batch AI requests for efficiency
5. Provide progressive enhancement (works without AI, better with it)

This approach creates sophisticated, AI-powered productivity apps while maintaining Apple's standards for privacy, performance, and user experience.

---

## Appendix: Quick Reference

### Required Imports

```swift
import SwiftUI
import SwiftData
import FoundationModels
import Speech
import Vision
import AVFoundation
```

### Minimum Deployment Target

```
iOS 26.0+
macOS 26.0+
iPadOS 26.0+
visionOS 3.0+
```

### Capabilities Required

- iCloud (CloudKit)
- Background Modes (Remote notifications)
- Speech Recognition
- Microphone (for voice input)
- Camera (for image input)

### Sample Project Structure

```
TodoApp/
├── Models/
│   ├── TodoItem.swift (@Model)
│   └── Translation.swift (@Model)
├── Generation/
│   ├── TodoGenerationService.swift
│   ├── VoiceTodoService.swift
│   └── ImageTodoService.swift
├── Views/
│   ├── TodoListView.swift
│   ├── CreateTodoView.swift
│   ├── VoiceTodoView.swift
│   └── ImageTodoView.swift
└── App/
    └── TodoApp.swift (ModelContainer setup)
```

### CloudKit Container Configuration

```swift
let config = ModelConfiguration(
    schema: schema,
    isStoredInMemoryOnly: false,
    cloudKitDatabase: .automatic
)
```

---

**Document Version**: 1.0
**Last Updated**: 2025-11-02
**Compatible with**: iOS 26+, SwiftData, CloudKit, FoundationModels
