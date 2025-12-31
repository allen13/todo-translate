//
//  TodoListView.swift
//  ohana-note
//
//  Created by Claude Code
//

import CloudKit
import SwiftData
import SwiftUI

struct TodoListView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var languagePreference: LanguagePreference
    @EnvironmentObject var todoService: MultilingualTodoService
    @EnvironmentObject var cloudKitManager: CloudKitManager

    @Query(sort: \TodoItem.createdDate, order: .reverse)
    private var todos: [TodoItem]

    @Query(filter: #Predicate<TodoList> { $0.isDefault == true })
    private var defaultLists: [TodoList]

    @State private var showingCreateSheet = false
    @State private var searchText = ""
    @State private var showingShareSheet = false
    @State private var currentShare: CKShare?
    @State private var isLoadingShare = false

    private var defaultList: TodoList? {
        defaultLists.first
    }

    var filteredTodos: [TodoItem] {
        if searchText.isEmpty {
            return todos
        }

        return todos.filter { todo in
            todo.title(for: languagePreference.preferredLanguage).localizedCaseInsensitiveContains(searchText) ||
            todo.notes(for: languagePreference.preferredLanguage).localizedCaseInsensitiveContains(searchText)
        }
    }

    var incompleteTodos: [TodoItem] {
        filteredTodos.filter { !$0.isCompleted }
    }

    var completedTodos: [TodoItem] {
        filteredTodos.filter { $0.isCompleted }
    }

    var body: some View {
        List {
            if !incompleteTodos.isEmpty {
                Section {
                    ForEach(incompleteTodos) { todo in
                        TodoRowView(todo: todo)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    deleteTodo(todo)
                                } label: {
                                    Label(
                                        languagePreference.preferredLanguage == "zh" ? "删除" : "Delete",
                                        systemImage: "trash"
                                    )
                                }
                            }
                    }
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "待办" : "To Do")
                }
            }

            if !completedTodos.isEmpty {
                Section {
                    ForEach(completedTodos) { todo in
                        TodoRowView(todo: todo)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    deleteTodo(todo)
                                } label: {
                                    Label(
                                        languagePreference.preferredLanguage == "zh" ? "删除" : "Delete",
                                        systemImage: "trash"
                                    )
                                }
                            }
                    }
                } header: {
                    HStack {
                        Text(languagePreference.preferredLanguage == "zh" ? "已完成" : "Completed")
                        Spacer()
                        if !completedTodos.isEmpty {
                            Button(languagePreference.preferredLanguage == "zh" ? "全部清除" : "Clear All") {
                                clearCompletedTodos()
                            }
                            .font(.caption)
                            .textCase(.none)
                        }
                    }
                }
            }

            if filteredTodos.isEmpty {
                ContentUnavailableView {
                    Label(
                        languagePreference.preferredLanguage == "zh" ? "没有待办事项" : "No Todos",
                        systemImage: "checklist"
                    )
                } description: {
                    Text(
                        languagePreference.preferredLanguage == "zh"
                            ? "点击 + 创建您的第一个待办事项"
                            : "Tap + to create your first todo"
                    )
                }
            }
        }
        .searchable(
            text: $searchText,
            prompt: languagePreference.preferredLanguage == "zh" ? "搜索待办事项" : "Search todos"
        )
        .navigationTitle(languagePreference.preferredLanguage == "zh" ? "我的待办" : "My Todos")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingCreateSheet = true
                } label: {
                    Label(
                        languagePreference.preferredLanguage == "zh" ? "添加" : "Add",
                        systemImage: "plus"
                    )
                }
            }

            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Picker(
                        languagePreference.preferredLanguage == "zh" ? "语言" : "Language",
                        selection: $languagePreference.preferredLanguage
                    ) {
                        Text("English").tag("en")
                        Text("中文").tag("zh")
                    }
                } label: {
                    Label(
                        languagePreference.preferredLanguage == "zh" ? "语言" : "Language",
                        systemImage: "globe"
                    )
                }
            }

            // Share button
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    handleShareAction()
                } label: {
                    if isLoadingShare {
                        ProgressView()
                    } else {
                        Label(
                            languagePreference.preferredLanguage == "zh" ? "分享" : "Share",
                            systemImage: defaultList?.isShared == true ? "person.2.fill" : "person.2"
                        )
                    }
                }
                .disabled(!cloudKitManager.isAvailable || isLoadingShare)
            }
        }
        .sheet(isPresented: $showingCreateSheet) {
            TodoCreationView()
        }
        .cloudSharingSheet(
            isPresented: $showingShareSheet,
            share: currentShare
        )
        .onChange(of: languagePreference.preferredLanguage) { oldValue, newValue in
            // Auto-generate missing translations when switching languages
            Task {
                await todoService.ensureTranslationsExist(for: todos, language: newValue)
            }
        }
        .task {
            // Create default list if it doesn't exist
            ensureDefaultListExists()
        }
    }

    // MARK: - Actions

    private func deleteTodo(_ todo: TodoItem) {
        modelContext.delete(todo)
        modelContext.saveWithResult()
    }

    private func clearCompletedTodos() {
        for todo in completedTodos {
            modelContext.delete(todo)
        }
        modelContext.saveWithResult()
    }

    private func ensureDefaultListExists() {
        guard defaultList == nil else { return }

        // Create default list
        let list = TodoList(
            name: languagePreference.preferredLanguage == "zh" ? "我的待办" : "My Todos",
            isDefault: true,
            primaryLanguage: languagePreference.preferredLanguage
        )

        modelContext.insert(list)
        modelContext.saveWithResult()
    }

    private func handleShareAction() {
        guard let list = defaultList else {
            print("No default list to share")
            return
        }

        guard cloudKitManager.isAvailable else {
            print("CloudKit not available")
            return
        }

        isLoadingShare = true

        Task {
            defer { isLoadingShare = false }

            let sharingManager = TodoListSharingManager(
                cloudKitManager: cloudKitManager,
                modelContext: modelContext
            )

            await sharingManager.shareTodoList(list)

            // Get the share from the manager
            currentShare = sharingManager.activeShare
            showingShareSheet = sharingManager.isShowingShareSheet
        }
    }
}

#Preview {
    @Previewable @State var languagePreference = LanguagePreference()

    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: TodoItem.self, configurations: config)
    let todoService = MultilingualTodoService(modelContext: container.mainContext)
    let cloudKitManager = CloudKitManager()

    // Add sample data
    let todo1 = TodoItem(title: "Buy groceries", notes: "Milk, eggs, bread", priority: 1)
    todo1.titleZH = "购买杂货"
    todo1.notesZH = "牛奶、鸡蛋、面包"

    let todo2 = TodoItem(title: "Call mom", priority: 2)
    todo2.titleZH = "给妈妈打电话"
    todo2.dueDate = Date()

    let todo3 = TodoItem(title: "Exercise", priority: 0)
    todo3.titleZH = "锻炼"
    todo3.isCompleted = true

    container.mainContext.insert(todo1)
    container.mainContext.insert(todo2)
    container.mainContext.insert(todo3)

    return NavigationStack {
        TodoListView()
    }
    .modelContainer(container)
    .environmentObject(languagePreference)
    .environmentObject(todoService)
    .environmentObject(cloudKitManager)
}
