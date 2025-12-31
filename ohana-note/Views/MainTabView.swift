//
//  MainTabView.swift
//  ohana-note
//
//  Created by Claude Code
//

import SwiftUI

struct MainTabView: View {
    @EnvironmentObject var languagePreference: LanguagePreference

    var body: some View {
        TabView {
            Tab(
                languagePreference.preferredLanguage == "zh" ? "待办" : "Todos",
                systemImage: "checklist"
            ) {
                NavigationStack {
                    TodoListsView()
                }
            }

            Tab(
                languagePreference.preferredLanguage == "zh" ? "笔记" : "Notes",
                systemImage: "note.text"
            ) {
                NavigationStack {
                    NotesView()
                }
            }
        }
    }
}

#Preview {
    MainTabView()
        .environmentObject(LanguagePreference())
}
