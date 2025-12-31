# Ohana Note

**A multilingual family todo sharing app for iOS 26+**

<div align="center">
  <em>"Ohana means family. Family means nobody gets left behind — or forgotten."</em>
</div>

---

## About Ohana Note

Ohana Note is a bilingual todo sharing application built for multi-lingual families who refuse to let language barriers divide them. In a world where families span continents, cultures, and languages, staying connected shouldn't require everyone to speak the same language.

Whether you're coordinating with your Chinese-speaking mother-in-law, your English-speaking children, or extended family across the globe, Ohana Note ensures that every family member can participate fully — in their own language.

## Our Mission: 'Ohana — No One Gets Left Behind

The Hawaiian concept of 'ohana goes beyond the simple definition of "family." It represents an extended family bound together by loyalty, mutual respect, and shared responsibility. In 'ohana, everyone belongs, everyone contributes, and **no one gets left behind**.

### Why This Matters

Language barriers within families create invisible walls:

- **Grandparents** miss out on daily family coordination because apps are only in English
- **Parents** become bottlenecks, translating every grocery list and reminder
- **Children** grow distant from relatives who speak different languages
- **Mixed-language households** fragment into separate communication silos

Ohana Note tears down these walls. We believe that:

1. **Every voice deserves to be heard** — regardless of the language it speaks
2. **Technology should unite families** — not divide them by language proficiency
3. **Cultural respect flows through language** — natural, culturally-appropriate translations honor each person's heritage
4. **Shared responsibilities strengthen bonds** — when everyone can participate equally, families grow closer
5. **Families don't need another subscription** — you already pay for iCloud, that's all you need

### Our Promise

With Ohana Note, we promise that:

- Your Chinese-speaking grandmother can create and manage todos entirely in Chinese
- Your English-speaking children will see those same todos automatically in English
- Both will experience natural, culturally-appropriate language — not awkward machine translations
- Everyone participates as equals in family coordination
- **No subscriptions, ever** — just use your existing iCloud storage

Because in 'ohana, no one gets left behind. Not because of age. Not because of technology. Not because of language. And certainly not because they can't afford another monthly subscription.

## Key Features

### 🌏 True Multilingual Support

- **Automatic translation** of todos into English and Chinese (Simplified)
- **On-device AI** using Apple's FoundationModels framework (iOS 26+)
- **Culturally-appropriate** translations, not literal word-for-word
- **Expandable** to additional languages: Spanish, Japanese, Korean, and more

### ☁️ Family Sharing via CloudKit

- **Zone-based sharing** for seamless multi-device sync
- **Real-time updates** across all family members' devices
- **Private by default** with explicit sharing controls
- **Works across Apple IDs** — each family member uses their own device

### 📱 Built for Real Families

- **Multiple todo lists** organized by category (Personal, Shopping, Family Events)
- **Subtasks** for complex projects
- **Due dates** and completion tracking
- **Color-coded lists** for quick visual organization
- **Offline-first** design that syncs when connected

### 🔒 Privacy-First Design

- **On-device AI** — translations happen locally, never sent to servers
- **Your data stays yours** — stored in your private CloudKit database
- **Shared by invitation** — you control exactly who sees each list
- **No tracking, no ads, no subscriptions** — just a tool for your family

### 💰 Free Forever

- **No subscriptions** — ever. Period.
- **No premium tiers** — all features available to everyone
- **No in-app purchases** — complete functionality out of the box
- **Uses your iCloud storage** — you already pay for it, why pay again?
- **Open development** — built in public, accountable to families, not investors

## Technical Highlights

- **SwiftUI** for modern, native iOS experience
- **Swift Data** with CloudKit integration for seamless sync
- **FoundationModels** for on-device AI translation
- **Minimum iOS 26+** (leveraging latest Apple frameworks)
- **100% Swift** codebase with comprehensive testing

## Use Cases

### The Multi-Generational Household

_"My mother-in-law lives with us and only speaks Chinese. Now she can add to the shopping list in Chinese, and I see it in English. No more playing translator!"_

### The Bilingual Family

_"Our kids are growing up bilingual. They can practice both languages by seeing todos in English and Chinese side-by-side."_

### The Extended 'Ohana

_"We coordinate care for my aging parents across three siblings. Everyone can see and update the care tasks in their preferred language."_

### The International Family

_"My spouse's family in Taiwan can collaborate with us on wedding planning. They work in Chinese, we work in English, everyone stays on the same page."_

## Getting Started

### Requirements

- iOS 26.0 or later
- iCloud account
- Physical iOS device (on-device AI requires real hardware)

### Installation

1. Clone the repository
2. Open `ohana-note.xcodeproj` in Xcode
3. Configure your development team and bundle identifier
4. Ensure iCloud capability is enabled with CloudKit container
5. Build and run on a physical device

### First Launch

1. Grant iCloud permissions when prompted
2. Select your preferred language (English or Chinese)
3. Create your first todo list
4. Add family members by sharing lists via CloudKit

## Development

See [CLAUDE.md](CLAUDE.md) for comprehensive development guidelines, architecture documentation, and coding standards.

### Key Documentation

- **PLAN.md** — 6-week implementation roadmap
- **cloudkit.md** — CloudKit + Swift Data integration patterns
- **foundation.md** — FoundationModels multi-language guide
- **.claude/config/** — Testing and style guides

### Running Tests

```bash
xcodebuild test -project ohana-note.xcodeproj \
  -scheme ohana-note \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
```

### Code Quality

```bash
# Lint check
swiftlint lint --config .swiftlint.yml

# Auto-fix issues
swiftlint --fix --config .swiftlint.yml

# Pre-commit validation
.claude/hooks/pre-commit.sh

# Test coverage check
.claude/hooks/test-coverage.sh
```

## Roadmap

### Current (MVP)

- ✅ English and Chinese (Simplified) support
- ✅ CloudKit zone-based sharing
- ✅ Multiple todo lists with colors
- ✅ Subtasks and due dates
- ✅ On-device AI translation

### Planned

- 🔄 Additional languages (Spanish, Japanese, Korean, German, French)
- 🔄 Voice input for hands-free todo creation
- 🔄 Rich media attachments (photos, voice notes)
- 🔄 Recurring todos
- 🔄 Family calendar integration
- 🔄 Offline conflict resolution improvements

## Contributing

We welcome contributions that help more families stay connected! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

**Special focus areas:**

- Additional language support (native speakers needed for quality translations)
- Accessibility improvements
- CloudKit sync reliability
- Test coverage expansion

## License

[License TBD]

## Acknowledgments

Built with love for families who speak different languages but share one heart.

Special thanks to:

- The multi-lingual families who inspired this project
- Apple's FoundationModels team for making on-device AI accessible
- The Swift and SwiftUI communities
- Every grandmother, grandfather, parent, and child who refuses to let language divide their 'ohana

---

<div align="center">
  <strong>'Ohana means family. Family means nobody gets left behind.</strong>
  <br>
  <em>Not by distance. Not by technology. Not by language.</em>
</div>
