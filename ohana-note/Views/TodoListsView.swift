//
//  TodoListsView.swift
//  ohana-note
//
//  Created by Claude Code
//

import CloudKit
import SwiftData
import SwiftUI

struct TodoListsView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var languagePreference: LanguagePreference
    @EnvironmentObject var todoService: MultilingualTodoService
    @EnvironmentObject var cloudKitManager: CloudKitManager

    @Query(sort: \TodoList.createdDate, order: .forward)
    private var todoLists: [TodoList]

    // Use single NavigationState instead of multiple @State booleans
    @StateObject private var navigationState = NavigationState()

    // UI state
    @State private var expandedLists: Set<UUID> = []
    @State private var searchText = ""

    // Sharing state (kept separate as it uses .cloudSharingSheet modifier)
    @State private var currentShare: CKShare?
    @State private var showingShareSheet = false

    var body: some View {
        List {
            ForEach(todoLists) { list in
                TodoListSection(
                    list: list,
                    isExpanded: expandedLists.contains(list.id),
                    searchText: searchText,
                    onToggle: { toggleList(list) },
                    onSelectTodo: { todo in
                        navigationState.present(.editTodo(todo))
                    },
                    onSelectList: {
                        navigationState.present(.listDetail(list))
                    },
                    onAddTodo: {
                        navigationState.present(.createTodo(list))
                    },
                    onShare: {
                        shareList(list)
                    },
                    onDelete: {
                        deleteList(list)
                    }
                )
            }
            .onDelete(perform: deleteLists)
        }
        .searchable(
            text: $searchText,
            prompt: languagePreference.preferredLanguage == "zh" ? "搜索待办事项" : "Search todos"
        )
        .navigationTitle(languagePreference.preferredLanguage == "zh" ? "待办清单" : "Todo Lists")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    navigationState.present(.createList)
                } label: {
                    Label(
                        languagePreference.preferredLanguage == "zh" ? "新建清单" : "New List",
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
        }
        .sheet(item: $navigationState.activeSheet) { destination in
            sheetContent(for: destination)
        }
        .overlay {
            if navigationState.isLoadingSheet {
                ProgressView()
            }
        }
        .cloudSharingSheet(
            isPresented: $showingShareSheet,
            share: currentShare
        )
        .task {
            ensureDefaultListExists()
            expandedLists = Set(todoLists.map { $0.id })
        }
    }

    // MARK: - Sheet Content

    @ViewBuilder
    private func sheetContent(for destination: SheetDestination) -> some View {
        switch destination {
        case .createList:
            CreateTodoListView(onComplete: { navigationState.dismiss() })

        case .createTodo(let list):
            TodoCreationView(
                todoList: list,
                todoService: todoService,
                modelContext: modelContext,
                onComplete: { navigationState.dismiss() }
            )

        case .editTodo(let todo):
            TodoDetailView(
                todo: todo,
                todoService: todoService,
                modelContext: modelContext,
                onComplete: { navigationState.dismiss() }
            )

        case .listDetail(let list):
            TodoListDetailView(
                todoList: list,
                onComplete: { navigationState.dismiss() }
            )
        }
    }

    // MARK: - Actions

    private func toggleList(_ list: TodoList) {
        if expandedLists.contains(list.id) {
            expandedLists.remove(list.id)
        } else {
            expandedLists.insert(list.id)
        }
    }

    private func deleteList(_ list: TodoList) {
        // Don't allow deleting the default list if it's the only one
        if list.isDefault && todoLists.count == 1 {
            print("Cannot delete the last remaining list")
            return
        }

        modelContext.delete(list)
        modelContext.saveWithResult()
    }

    private func deleteLists(at offsets: IndexSet) {
        for index in offsets {
            let list = todoLists[index]
            deleteList(list)
        }
    }

    private func ensureDefaultListExists() {
        guard todoLists.isEmpty else { return }

        let list = TodoList(
            name: languagePreference.preferredLanguage == "zh" ? "我的待办" : "My Todos",
            isDefault: true,
            primaryLanguage: languagePreference.preferredLanguage
        )

        modelContext.insert(list)
        modelContext.saveWithResult()
    }

    private func shareList(_ list: TodoList) {
        guard cloudKitManager.isAvailable else {
            print("CloudKit not available")
            return
        }

        navigationState.isLoadingSheet = true

        Task {
            let sharingManager = TodoListSharingManager(
                cloudKitManager: cloudKitManager,
                modelContext: modelContext
            )

            await sharingManager.shareTodoList(list)

            navigationState.isLoadingSheet = false

            if let share = sharingManager.activeShare {
                currentShare = share
                showingShareSheet = true
            }
        }
    }
}

// MARK: - Todo List Section

struct TodoListSection: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var languagePreference: LanguagePreference

    let list: TodoList
    let isExpanded: Bool
    let searchText: String
    let onToggle: () -> Void
    let onSelectTodo: (TodoItem) -> Void
    let onSelectList: () -> Void
    let onAddTodo: () -> Void
    let onShare: () -> Void
    let onDelete: () -> Void

    @State private var showingDeleteAlert = false

    private var todos: [TodoItem] {
        list.items ?? []
    }

    private var filteredTodos: [TodoItem] {
        if searchText.isEmpty {
            return todos
        }

        return todos.filter { todo in
            todo.title(for: languagePreference.preferredLanguage).localizedCaseInsensitiveContains(searchText) ||
            todo.notes(for: languagePreference.preferredLanguage).localizedCaseInsensitiveContains(searchText)
        }
    }

    private var incompleteTodos: [TodoItem] {
        filteredTodos.filter { !$0.isCompleted }.sorted { $0.createdDate > $1.createdDate }
    }

    private var completedTodos: [TodoItem] {
        filteredTodos.filter { $0.isCompleted }.sorted { ($0.completedDate ?? $0.createdDate) > ($1.completedDate ?? $1.createdDate) }
    }

    var body: some View {
        Section {
            if isExpanded {
                // Incomplete todos
                ForEach(incompleteTodos) { todo in
                    TodoRowView(todo: todo)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onSelectTodo(todo)
                        }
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

                // Completed todos
                if !completedTodos.isEmpty {
                    DisclosureGroup {
                        ForEach(completedTodos) { todo in
                            TodoRowView(todo: todo)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    onSelectTodo(todo)
                                }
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
                    } label: {
                        HStack {
                            Text(languagePreference.preferredLanguage == "zh" ? "已完成" : "Completed")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(completedTodos.count)")
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                    }
                }

                if filteredTodos.isEmpty {
                    ContentUnavailableView {
                        Label(
                            languagePreference.preferredLanguage == "zh" ? "没有待办事项" : "No Todos",
                            systemImage: "checkmark.circle"
                        )
                    } description: {
                        Text(
                            languagePreference.preferredLanguage == "zh"
                                ? "点击 + 创建待办事项"
                                : "Tap + to create a todo"
                        )
                    }
                    .listRowInsets(EdgeInsets())
                }
            }
        } header: {
            HStack(spacing: 8) {
                Button {
                    onToggle()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Circle()
                            .fill(Color(hex: list.colorHex) ?? .blue)
                            .frame(width: 12, height: 12)

                        Button {
                            onSelectList()
                        } label: {
                            Text(list.name(for: languagePreference.preferredLanguage))
                                .font(.headline)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        if list.isShared {
                            Image(systemName: "person.2.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Text("\(incompleteTodos.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.2))
                            .clipShape(Capsule())
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button {
                    showingDeleteAlert = true
                } label: {
                    Image(systemName: "trash.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)

                Button {
                    onAddTodo()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(Color(hex: list.colorHex) ?? .blue)
                }
                .buttonStyle(.plain)
            }
        }
        .alert(
            languagePreference.preferredLanguage == "zh" ? "删除清单" : "Delete List",
            isPresented: $showingDeleteAlert
        ) {
            Button(
                languagePreference.preferredLanguage == "zh" ? "取消" : "Cancel",
                role: .cancel
            ) {}

            Button(
                languagePreference.preferredLanguage == "zh" ? "删除" : "Delete",
                role: .destructive
            ) {
                onDelete()
            }
        } message: {
            Text(
                languagePreference.preferredLanguage == "zh"
                    ? "确定要删除「\(list.name(for: "zh"))」及其所有待办事项吗？此操作无法撤销。"
                    : "Are you sure you want to delete '\(list.name(for: "en"))' and all its todos? This action cannot be undone."
            )
        }
    }

    private func deleteTodo(_ todo: TodoItem) {
        modelContext.delete(todo)
        modelContext.saveWithResult()
    }
}

// MARK: - Color Extension

extension Color {
    init?(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0

        guard Scanner(string: hex).scanHexInt64(&int) else { return nil }

        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            return nil
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(
        for: TodoItem.self, TodoList.self,
        configurations: config
    )
    let todoService = MultilingualTodoService(modelContext: container.mainContext)
    let cloudKitManager = CloudKitManager()
    let languagePreference = LanguagePreference()

    // Create sample lists
    let list1 = TodoList(name: "Personal", colorHex: "#007AFF")
    let list2 = TodoList(name: "Work", colorHex: "#FF9500")

    // Create sample todos
    let todo1 = TodoItem(title: "Buy groceries", priority: 1)
    todo1.titleZH = "购买杂货"
    todo1.parentList = list1

    let todo2 = TodoItem(title: "Call mom", priority: 2)
    todo2.titleZH = "给妈妈打电话"
    todo2.parentList = list1

    let todo3 = TodoItem(title: "Finish report", priority: 2)
    todo3.titleZH = "完成报告"
    todo3.parentList = list2

    container.mainContext.insert(list1)
    container.mainContext.insert(list2)
    container.mainContext.insert(todo1)
    container.mainContext.insert(todo2)
    container.mainContext.insert(todo3)

    return NavigationStack {
        TodoListsView()
    }
    .modelContainer(container)
    .environmentObject(languagePreference)
    .environmentObject(todoService)
    .environmentObject(cloudKitManager)
}
