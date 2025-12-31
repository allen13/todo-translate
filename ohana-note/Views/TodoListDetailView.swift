//
//  TodoListDetailView.swift
//  ohana-note
//
//  Created by Claude Code
//

import CloudKit
import SwiftData
import SwiftUI

struct TodoListDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var languagePreference: LanguagePreference
    @EnvironmentObject var cloudKitManager: CloudKitManager

    @Bindable var todoList: TodoList
    let onComplete: () -> Void

    @State private var showingShareSheet = false
    @State private var currentShare: CKShare?
    @State private var isLoadingShare = false
    @State private var showingDeleteConfirmation = false

    init(todoList: TodoList, onComplete: @escaping () -> Void = {}) {
        self.todoList = todoList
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
                // Name Section
                Section {
                    TextField(
                        languagePreference.preferredLanguage == "zh" ? "清单名称" : "List Name",
                        text: Binding(
                            get: { todoList.name(for: languagePreference.preferredLanguage) },
                            set: { todoList.setName($0, for: languagePreference.preferredLanguage) }
                        )
                    )
                    .font(.title3)
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "名称" : "Name")
                }

                // Translations Section
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(languagePreference.preferredLanguage == "zh" ? "英语" : "English")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(todoList.nameEN.isEmpty ? "—" : todoList.nameEN)
                        }
                        Spacer()
                    }

                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(languagePreference.preferredLanguage == "zh" ? "中文" : "Chinese")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(todoList.nameZH.isEmpty ? "—" : todoList.nameZH)
                        }
                        Spacer()
                    }
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "翻译" : "Translations")
                }

                // Color Section
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 12) {
                        ForEach(colors, id: \.self) { color in
                            Circle()
                                .fill(Color(hex: color) ?? .blue)
                                .frame(width: 44, height: 44)
                                .overlay {
                                    if todoList.colorHex == color {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(.white)
                                            .bold()
                                    }
                                }
                                .onTapGesture {
                                    todoList.colorHex = color
                                }
                        }
                    }
                    .padding(.vertical, 8)
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "颜色" : "Color")
                }

                // Sharing Section
                Section {
                    if todoList.isShared {
                        HStack {
                            Image(systemName: "person.2.fill")
                                .foregroundStyle(.blue)
                            Text(languagePreference.preferredLanguage == "zh" ? "已共享" : "Shared")
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }

                        if let shareRecordID = todoList.shareRecordID {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(languagePreference.preferredLanguage == "zh" ? "共享ID" : "Share ID")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(shareRecordID)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }

                        Button(role: .destructive) {
                            stopSharing()
                        } label: {
                            HStack {
                                Image(systemName: "xmark.circle.fill")
                                Text(languagePreference.preferredLanguage == "zh" ? "停止共享" : "Stop Sharing")
                            }
                        }
                    } else {
                        Button {
                            shareList()
                        } label: {
                            HStack {
                                if isLoadingShare {
                                    ProgressView()
                                        .controlSize(.small)
                                } else {
                                    Image(systemName: "person.2.fill")
                                }
                                Text(languagePreference.preferredLanguage == "zh" ? "共享清单" : "Share List")
                            }
                        }
                        .disabled(!cloudKitManager.isAvailable || isLoadingShare)

                        if !cloudKitManager.isAvailable {
                            Label(
                                languagePreference.preferredLanguage == "zh"
                                    ? "CloudKit 不可用"
                                    : "CloudKit Unavailable",
                                systemImage: "exclamationmark.triangle"
                            )
                            .font(.caption)
                            .foregroundStyle(.orange)
                        }
                    }
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "共享" : "Sharing")
                } footer: {
                    if todoList.isShared {
                        Text(
                            languagePreference.preferredLanguage == "zh"
                                ? "此清单正在与家庭成员共享。所有共享成员都可以添加、编辑和删除待办事项。"
                                : "This list is shared with family members. All shared members can add, edit, and delete todos."
                        )
                        .font(.caption)
                    }
                }

                // Statistics Section
                Section {
                    HStack {
                        Text(languagePreference.preferredLanguage == "zh" ? "待办事项总数" : "Total Todos")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(todoList.items?.count ?? 0)")
                    }

                    HStack {
                        Text(languagePreference.preferredLanguage == "zh" ? "已完成" : "Completed")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(todoList.items?.filter { $0.isCompleted }.count ?? 0)")
                    }

                    HStack {
                        Text(languagePreference.preferredLanguage == "zh" ? "进行中" : "Incomplete")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(todoList.items?.filter { !$0.isCompleted }.count ?? 0)")
                    }
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "统计" : "Statistics")
                }

                // Metadata Section
                Section {
                    HStack {
                        Text(languagePreference.preferredLanguage == "zh" ? "创建于" : "Created")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(todoList.createdDate.formatted(date: .abbreviated, time: .shortened))
                    }
                    .font(.caption)

                    HStack {
                        Text(languagePreference.preferredLanguage == "zh" ? "主要语言" : "Primary Language")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(todoList.primaryLanguage == "zh" ? "中文" : "English")
                    }
                    .font(.caption)

                    if todoList.isDefault {
                        HStack {
                            Text(languagePreference.preferredLanguage == "zh" ? "默认清单" : "Default List")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.blue)
                        }
                        .font(.caption)
                    }
                } header: {
                    Text(languagePreference.preferredLanguage == "zh" ? "信息" : "Information")
                }

                // Delete Section
                if !todoList.isDefault {
                    Section {
                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            HStack {
                                Image(systemName: "trash.fill")
                                Text(languagePreference.preferredLanguage == "zh" ? "删除清单" : "Delete List")
                            }
                        }
                    } footer: {
                        Text(
                            languagePreference.preferredLanguage == "zh"
                                ? "删除此清单将永久删除所有待办事项。此操作无法撤销。"
                                : "Deleting this list will permanently remove all todos. This action cannot be undone."
                        )
                        .font(.caption)
                    }
                }
            }
            .navigationTitle(languagePreference.preferredLanguage == "zh" ? "清单详情" : "List Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(languagePreference.preferredLanguage == "zh" ? "完成" : "Done") {
                        saveList()
                        onComplete()
                    }
                }
            }
            .cloudSharingSheet(
                isPresented: $showingShareSheet,
                share: currentShare
            )
            .alert(
                languagePreference.preferredLanguage == "zh" ? "删除清单" : "Delete List",
                isPresented: $showingDeleteConfirmation
            ) {
                Button(
                    languagePreference.preferredLanguage == "zh" ? "取消" : "Cancel",
                    role: .cancel
                ) {}

                Button(
                    languagePreference.preferredLanguage == "zh" ? "删除" : "Delete",
                    role: .destructive
                ) {
                    deleteList()
                }
            } message: {
                Text(
                    languagePreference.preferredLanguage == "zh"
                        ? "确定要删除「\(todoList.name(for: "zh"))」及其所有待办事项吗？此操作无法撤销。"
                        : "Are you sure you want to delete '\(todoList.name(for: "en"))' and all its todos? This action cannot be undone."
                )
            }
        }
    }

    // MARK: - Actions

    private func saveList() {
        modelContext.saveWithResult()
    }

    private func shareList() {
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

            await sharingManager.shareTodoList(todoList)

            currentShare = sharingManager.activeShare
            showingShareSheet = sharingManager.isShowingShareSheet
        }
    }

    private func stopSharing() {
        guard let shareRecordID = todoList.shareRecordID else { return }

        Task {
            let sharingManager = TodoListSharingManager(
                cloudKitManager: cloudKitManager,
                modelContext: modelContext
            )

            await sharingManager.stopSharing(todoList)
        }
    }

    private func deleteList() {
        modelContext.delete(todoList)
        modelContext.saveWithResult()
        onComplete()
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: TodoList.self, configurations: config)
    let cloudKitManager = CloudKitManager()
    let languagePreference = LanguagePreference()

    let list = TodoList(name: "Work", colorHex: "#FF9500")
    list.isShared = true
    list.shareRecordID = "share-record-123"

    container.mainContext.insert(list)

    return TodoListDetailView(todoList: list)
        .modelContainer(container)
        .environmentObject(languagePreference)
        .environmentObject(cloudKitManager)
}
