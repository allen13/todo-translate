//
//  LanguagePreference.swift
//  ohana-note
//
//  Created by Claude Code
//

import Combine
import Foundation
import SwiftUI

/// Manages user's preferred display language
class LanguagePreference: ObservableObject {
    @Published var preferredLanguage: String {
        didSet {
            UserDefaults.standard.set(preferredLanguage, forKey: "preferredLanguage")
        }
    }

    init() {
        // Load from UserDefaults or use default language
        let savedLanguage = UserDefaults.standard.string(forKey: "preferredLanguage")
        if let savedLanguage = savedLanguage, ["en", "zh"].contains(savedLanguage) {
            self.preferredLanguage = savedLanguage
        } else {
            // Auto-detect device language on first launch
            let deviceLanguage = Locale.current.language.languageCode?.identifier ?? "en"
            self.preferredLanguage = ["en", "zh"].contains(deviceLanguage) ? deviceLanguage : "en"
        }
    }

    /// Available languages in the app
    static let supportedLanguages: [(code: String, name: String, nativeName: String)] = [
        ("en", "English", "English"),
        ("zh", "Chinese", "中文")
    ]

    /// Get display name for language code
    func displayName(for languageCode: String) -> String {
        LanguagePreference.supportedLanguages.first { $0.code == languageCode }?.nativeName ?? languageCode
    }

    /// Get flag emoji for language (optional, for UI enhancement)
    func flag(for languageCode: String) -> String {
        switch languageCode {
        case "en": return "🇺🇸"
        case "zh": return "🇨🇳"
        default: return "🌐"
        }
    }
}

/// Supported language codes
enum SupportedLanguage: String, CaseIterable, Codable {
    case english = "en"
    case chinese = "zh"

    var displayName: String {
        switch self {
        case .english: return "English"
        case .chinese: return "中文"
        }
    }

    var nativeName: String {
        displayName
    }

    var flag: String {
        switch self {
        case .english: return "🇺🇸"
        case .chinese: return "🇨🇳"
        }
    }
}
