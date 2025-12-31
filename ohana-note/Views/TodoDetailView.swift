//
//  TodoDetailView.swift
//  ohana-note
//
//  Created by Claude Code
//

import SwiftData
import SwiftUI

struct TodoDetailView: View {
    @StateObject private var viewModel: TodoDetailViewModel
    @EnvironmentObject var languagePreference: LanguagePreference

    let onComplete: () -> Void

    init(
        todo: TodoItem,
        todoService: MultilingualTodoService,
        modelContext: ModelContext,
        onComplete: @escaping () -> Void = {}
    ) {
        _viewModel = StateObject(wrappedValue: TodoDetailViewModel(
            todo: todo,
            todoService: todoService,
            modelContext: modelContext
        ))
        self.onComplete = onComplete
    }

    var body: some View {
        NavigationStack {
            Form {
                titleSection
                notesSection
                dueDateSection
                completionSection
                translationsSection
                metadataSection
            }
            .navigationTitle(languagePreference.preferredLanguage == "zh" ? "待办详情" : "Todo Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(languagePreference.preferredLanguage == "zh" ? "完成" : "Done") {
                        viewModel.save()
                        onComplete()
                    }
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button(languagePreference.preferredLanguage == "zh" ? "取消" : "Cancel") {
                        onComplete()
                    }
                }
            }
            .alert(
                languagePreference.preferredLanguage == "zh" ? "错误" : "Error",
                isPresented: .constant(viewModel.errorMessage != nil)
            ) {
                Button("OK") {
                    viewModel.clearError()
                }
            } message: {
                if let error = viewModel.errorMessage {
                    Text(error)
                }
            }
        }
    }

    // MARK: - Sections

    private var titleSection: some View {
        Section {
            TextField(
                languagePreference.preferredLanguage == "zh" ? "标题" : "Title",
                text: Binding(
                    get: { viewModel.title(for: languagePreference.preferredLanguage) },
                    set: { viewModel.setTitle($0, for: languagePreference.preferredLanguage) }
                )
            )
            .font(.title3)
        } header: {
            Text(languagePreference.preferredLanguage == "zh" ? "标题" : "Title")
        }
    }

    private var notesSection: some View {
        Section {
            TextEditor(
                text: Binding(
                    get: { viewModel.notes(for: languagePreference.preferredLanguage) },
                    set: { viewModel.setNotes($0, for: languagePreference.preferredLanguage) }
                )
            )
            .frame(minHeight: 100)
        } header: {
            Text(languagePreference.preferredLanguage == "zh" ? "备注" : "Notes")
        }
    }

    private var dueDateSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { viewModel.hasDueDate },
                set: { viewModel.hasDueDate = $0 }
            )) {
                Text(languagePreference.preferredLanguage == "zh" ? "设置截止日期" : "Set Due Date")
            }

            if viewModel.hasDueDate {
                DatePicker(
                    languagePreference.preferredLanguage == "zh" ? "截止日期" : "Due Date",
                    selection: Binding(
                        get: { viewModel.dueDate },
                        set: { viewModel.dueDate = $0 }
                    ),
                    displayedComponents: [.date, .hourAndMinute]
                )
            }
        }
    }

    private var completionSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { viewModel.isCompleted },
                set: { viewModel.isCompleted = $0 }
            )) {
                Text(languagePreference.preferredLanguage == "zh" ? "已完成" : "Completed")
            }

            if let completedDate = viewModel.completedDate {
                HStack {
                    Text(languagePreference.preferredLanguage == "zh" ? "完成于" : "Completed on")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(completedDate.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
            }
        }
    }

    private var translationsSection: some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(languagePreference.preferredLanguage == "zh" ? "英语" : "English")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(viewModel.titleEN.isEmpty ? "—" : viewModel.titleEN)
                }
                Spacer()
            }

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(languagePreference.preferredLanguage == "zh" ? "中文" : "Chinese")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(viewModel.titleZH.isEmpty ? "—" : viewModel.titleZH)
                }
                Spacer()
            }

            Button {
                Task {
                    await viewModel.regenerateTranslations(
                        sourceLanguage: languagePreference.preferredLanguage
                    )
                }
            } label: {
                HStack {
                    if viewModel.isRegenerating {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Text(languagePreference.preferredLanguage == "zh" ? "重新生成翻译" : "Regenerate Translations")
                }
            }
            .disabled(viewModel.isRegenerating)
        } header: {
            Text(languagePreference.preferredLanguage == "zh" ? "翻译" : "Translations")
        }
    }

    private var metadataSection: some View {
        Section {
            HStack {
                Text(languagePreference.preferredLanguage == "zh" ? "创建于" : "Created")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(viewModel.createdDate.formatted(date: .abbreviated, time: .shortened))
            }
            .font(.caption)

            HStack {
                Text(languagePreference.preferredLanguage == "zh" ? "主要语言" : "Primary Language")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(viewModel.primaryLanguage == "zh" ? "中文" : "English")
            }
            .font(.caption)
        } header: {
            Text(languagePreference.preferredLanguage == "zh" ? "信息" : "Information")
        }
    }
}

// MARK: - Legacy Support

extension TodoDetailView {
    /// Legacy initializer for backward compatibility during migration.
    init(todo: TodoItem, onComplete: @escaping () -> Void = {}) {
        // This will fail - views using this initializer need to be updated
        fatalError("Use init(todo:todoService:modelContext:onComplete:) instead")
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: TodoItem.self, TodoList.self, configurations: config)
    let todoService = MultilingualTodoService(modelContext: container.mainContext)
    let languagePreference = LanguagePreference()

    let todo = TodoItem(title: "Buy groceries", notes: "Milk, eggs, bread", priority: 1)
    todo.titleZH = "购买杂货"
    todo.notesZH = "牛奶、鸡蛋、面包"
    todo.dueDate = Date()

    container.mainContext.insert(todo)

    return TodoDetailView(
        todo: todo,
        todoService: todoService,
        modelContext: container.mainContext,
        onComplete: {}
    )
    .modelContainer(container)
    .environmentObject(languagePreference)
}
