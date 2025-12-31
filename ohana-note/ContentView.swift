//
//  ContentView.swift
//  ohana-note
//
//  Created by tallen on 11/2/25.
//

import Foundation
import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @StateObject private var languagePreference = LanguagePreference()
    @State private var todoService: MultilingualTodoService?

    var body: some View {
        Group {
            if let service = todoService {
                MainTabView()
                    .environmentObject(languagePreference)
                    .environmentObject(service)
            } else {
                ProgressView()
            }
        }
        .task {
            // Initialize service with modelContext
            let service = MultilingualTodoService(modelContext: modelContext)
            await service.initialize()
            todoService = service
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [TodoItem.self, Translation.self, Subtask.self, TodoList.self, FamilyMember.self], inMemory: true)
}
