//
//  NotesView.swift
//  ohana-note
//
//  Created by Claude Code
//

import SwiftUI

struct NotesView: View {
    @EnvironmentObject var languagePreference: LanguagePreference

    var body: some View {
        ContentUnavailableView {
            Label(
                languagePreference.preferredLanguage == "zh" ? "笔记" : "Notes",
                systemImage: "note.text"
            )
        } description: {
            Text(
                languagePreference.preferredLanguage == "zh"
                    ? "即将推出"
                    : "Coming soon"
            )
        }
        .navigationTitle(languagePreference.preferredLanguage == "zh" ? "笔记" : "Notes")
    }
}

#Preview {
    NavigationStack {
        NotesView()
    }
    .environmentObject(LanguagePreference())
}
