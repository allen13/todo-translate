//
//  CreateTodoListView.swift
//  ohana-note
//
//  Created by Claude Code
//

import SwiftData
import SwiftUI

struct CreateTodoListView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var languagePreference: LanguagePreference
    @EnvironmentObject var todoService: MultilingualTodoService

    let onComplete: () -> Void

    @State private var listName = ""
    @State private var selectedColor = "#007AFF"
    @State private var isGeneratingTranslations = false

    init(onComplete: @escaping () -> Void = {}) {
        self.onComplete = onComplete
    }

    private let colors = [
        "#007AFF", // Blue
        "#34C759", // Green
        "#FF9500", // Orange
        "#FF3B30", // Red
        "#AF52DE", // Purple
        "#5856D6", // Indigo
        "#FF2D55", // Pink
        "#5AC8FA", // Light Blue
        "#FFCC00", // Yellow
        "#8E8E93"  // Gray
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(
                        languagePreference.preferredLanguage == "zh" ? "清单名称" : "List Name",
                        text: $listName
                    )
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "名称" : "Name")
                }

                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 12) {
                        ForEach(colors, id: \.self) { color in
                            Circle()
                                .fill(Color(hex: color) ?? .blue)
                                .frame(width: 44, height: 44)
                                .overlay {
                                    if selectedColor == color {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.white)
                                            .bold()
                                    }
                                }
                                .onTapGesture {
                                    selectedColor = color
                                }
                        }
                    }
                    .padding(.vertical, 8)
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "颜色" : "Color")
                }
            }
            .navigationTitle(languagePreference.preferredLanguage == "zh" ? "新建清单" : "New List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        createList()
                    } label: {
                        if isGeneratingTranslations {
                            ProgressView()
                        } else {
                            Text(languagePreference.preferredLanguage == "zh" ? "创建" : "Create")
                        }
                    }
                    .disabled(listName.isEmpty || isGeneratingTranslations)
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button(languagePreference.preferredLanguage == "zh" ? "取消" : "Cancel") {
                        onComplete()
                    }
                }
            }
        }
    }

    private func createList() {
        isGeneratingTranslations = true

        Task {
            defer {
                isGeneratingTranslations = false
                onComplete()
            }

            // Create the list
            let list = TodoList(
                name: listName,
                colorHex: selectedColor,
                primaryLanguage: languagePreference.preferredLanguage
            )

            // Set the name in the current language
            list.setName(listName, for: languagePreference.preferredLanguage)

            modelContext.insert(list)
            modelContext.saveWithResult()

            // Generate translation for the other language
            // Note: For simplicity, we're just using the same name for now
            // In a full implementation, you'd use FoundationModels to translate the list name
            let otherLanguage = languagePreference.preferredLanguage == "zh" ? "en" : "zh"
            list.setName(listName, for: otherLanguage)

            modelContext.saveWithResult()
        }
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: TodoList.self, configurations: config)
    let todoService = MultilingualTodoService(modelContext: container.mainContext)
    let languagePreference = LanguagePreference()

    return CreateTodoListView()
        .modelContainer(container)
        .environmentObject(languagePreference)
        .environmentObject(todoService)
}
