//
//  FamilyMember.swift
//  ohana-note
//
//  Created by Claude Code
//

import Foundation
import SwiftData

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

    init(
        cloudKitUserId: String = "",
        displayName: String = "",
        email: String = "",
        profileColor: String = "#FF6B6B",
        preferredLanguage: String = "en"
    ) {
        self.cloudKitUserId = cloudKitUserId
        self.displayName = displayName
        self.email = email
        self.profileColor = profileColor
        self.preferredLanguage = preferredLanguage
    }
}
