//
//  TodoCreationView.swift
//  ohana-note
//
//  Created by Claude Code
//

import SwiftData
import SwiftUI

struct TodoCreationView: View {
    @StateObject private var viewModel: TodoCreationViewModel
    @EnvironmentObject var languagePreference: LanguagePreference

    let todoList: TodoList?
    let onComplete: () -> Void

    /// Creates a new TodoCreationView.
    /// - Parameters:
    ///   - todoList: Optional parent list for the created todo.
    ///   - todoService: The multilingual todo service for AI translations.
    ///   - modelContext: The SwiftData model context.
    ///   - onComplete: Callback invoked when creation succeeds or user cancels.
    init(
        todoList: TodoList?,
        todoService: MultilingualTodoService,
        modelContext: ModelContext,
        onComplete: @escaping () -> Void
    ) {
        _viewModel = StateObject(wrappedValue: TodoCreationViewModel(
            todoService: todoService,
            modelContext: modelContext
        ))
        self.todoList = todoList
        self.onComplete = onComplete
    }

    var body: some View {
        NavigationStack {
            Form {
                todoInputSection
                dueDateSection
                errorSection
                aiWarningSection
            }
            .navigationTitle(languagePreference.preferredLanguage == "zh" ? "创建待办" : "Create Todo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(languagePreference.preferredLanguage == "zh" ? "取消" : "Cancel") {
                        onComplete()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(languagePreference.preferredLanguage == "zh" ? "创建" : "Create") {
                        createTodo()
                    }
                    .disabled(!viewModel.canCreate)
                }
            }
            .overlay {
                if viewModel.isCreating {
                    creatingOverlay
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

    // MARK: - View Components

    private var todoInputSection: some View {
        Section {
            TextField(
                languagePreference.preferredLanguage == "zh" ? "添加待办事项..." : "Add todo...",
                text: $viewModel.todoText,
                axis: .vertical
            )
            .lineLimit(3...6)
        } header: {
            HStack {
                Text(languagePreference.preferredLanguage == "zh" ? "新待办事项" : "New Todo")
                Spacer()
                if !viewModel.isAIAvailable {
                    Label(
                        languagePreference.preferredLanguage == "zh" ? "无AI翻译" : "No AI",
                        systemImage: "info.circle"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var dueDateSection: some View {
        Section {
            Toggle(isOn: $viewModel.hasDueDate) {
                Label(
                    languagePreference.preferredLanguage == "zh" ? "添加截止日期" : "Add due date",
                    systemImage: "calendar"
                )
            }

            if viewModel.hasDueDate {
                DatePicker(
                    languagePreference.preferredLanguage == "zh" ? "截止日期" : "Due date",
                    selection: Binding(
                        get: { viewModel.dueDate ?? Date() },
                        set: { viewModel.dueDate = $0 }
                    ),
                    displayedComponents: [.date, .hourAndMinute]
                )
            }
        }
    }

    @ViewBuilder
    private var errorSection: some View {
        if let error = viewModel.errorMessage {
            Section {
                Text(error)
                    .foregroundStyle(.red)
                    .font(.caption)
            }
        }
    }

    @ViewBuilder
    private var aiWarningSection: some View {
        if !viewModel.isAIAvailable {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label(
                        languagePreference.preferredLanguage == "zh"
                            ? "AI翻译在模拟器上不可用"
                            : "AI translation unavailable on simulator",
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.orange)

                    Text(
                        languagePreference.preferredLanguage == "zh"
                            ? "待办事项将以您输入的语言创建。在真实设备上运行以获得自动翻译。"
                            : "Todos will be created in the language you type. Run on a real device for automatic translations."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var creatingOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .scaleEffect(1.5)

                Text(
                    languagePreference.preferredLanguage == "zh"
                        ? "正在创建..."
                        : "Creating..."
                )
                .font(.headline)
                .foregroundStyle(.primary)
            }
            .padding(32)
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .shadow(radius: 20)
        }
    }

    // MARK: - Actions

    private func createTodo() {
        Task {
            let success = await viewModel.createTodo(
                for: todoList,
                language: languagePreference.preferredLanguage
            )

            if success {
                onComplete()
            }
        }
    }
}

// MARK: - Legacy Initializer (for backward compatibility during migration)

extension TodoCreationView {
    /// Legacy initializer that uses environment objects.
    /// Prefer the new initializer with explicit dependencies.
    @available(*, deprecated, message: "Use init(todoList:todoService:modelContext:onComplete:) instead")
    init(todoList: TodoList? = nil) {
        // This initializer requires a workaround for the migration period
        // It will be called from views that haven't been updated yet
        fatalError("Legacy initializer not supported. Use the new initializer with onComplete callback.")
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: TodoItem.self, TodoList.self, configurations: config)
    let todoService = MultilingualTodoService(modelContext: container.mainContext)

    TodoCreationView(
        todoList: nil,
        todoService: todoService,
        modelContext: container.mainContext,
        onComplete: { print("Completed") }
    )
    .modelContainer(container)
    .environmentObject(LanguagePreference())
}
