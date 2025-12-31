//
//  TodoListSharingManager.swift
//  ohana-note
//
//  Created by Claude Code
//

import CloudKit
import Combine
import Foundation
import SwiftData

@MainActor
class TodoListSharingManager: ObservableObject {
    private let cloudKitManager: CloudKitManager
    private let modelContext: ModelContext

    @Published var activeShare: CKShare?
    @Published var isShowingShareSheet = false
    @Published var error: Error?

    init(cloudKitManager: CloudKitManager, modelContext: ModelContext) {
        self.cloudKitManager = cloudKitManager
        self.modelContext = modelContext
    }

    // MARK: - Share Creation

    /// Create and share a todo list
    func shareTodoList(_ todoList: TodoList) async {
        do {
            // Step 1: Create custom zone if not exists
            let zoneID: CKRecordZone.ID
            if let existingZoneID = todoList.zoneID {
                // Zone already exists
                let zoneName = existingZoneID
                if let zone = try await cloudKitManager.fetchZone(zoneName: zoneName) {
                    zoneID = zone.zoneID
                } else {
                    zoneID = try await createZone(for: todoList)
                }
            } else {
                // Create new zone
                zoneID = try await createZone(for: todoList)
            }

            // Step 2: Create share for the zone
            let listName = todoList.name(for: "en")
            let share = try await cloudKitManager.createZoneShare(
                for: zoneID,
                title: "📝 \(listName)"
            )

            // Step 3: Update todo list with share info
            todoList.shareRecordID = share.recordID.recordName
            todoList.isShared = true

            try modelContext.save()

            // Step 4: Present sharing UI
            activeShare = share
            isShowingShareSheet = true

        } catch {
            self.error = error
            print("Failed to share todo list: \(error)")
        }
    }

    /// Create custom zone for todo list
    private func createZone(for todoList: TodoList) async throws -> CKRecordZone.ID {
        let zone = try await cloudKitManager.createCustomZone(for: todoList.id)

        // Store zone ID in todo list
        todoList.zoneID = zone.zoneID.zoneName

        try modelContext.save()

        return zone.zoneID
    }

    // MARK: - Share Management

    /// Stop sharing a todo list
    func stopSharing(_ todoList: TodoList) async {
        guard let shareRecordID = todoList.shareRecordID else { return }

        do {
            try await cloudKitManager.stopSharing(shareRecordID: shareRecordID)

            todoList.shareRecordID = nil
            todoList.isShared = false

            try modelContext.save()

        } catch {
            self.error = error
            print("Failed to stop sharing: \(error)")
        }
    }

    /// Manage existing share (show participants, modify permissions, etc.)
    func manageShare(for todoList: TodoList) async {
        guard let shareRecordID = todoList.shareRecordID else {
            // No share exists, create one
            await shareTodoList(todoList)
            return
        }

        // TODO: Fetch existing share and present UI
        // This requires fetching the CKShare record from CloudKit
        print("Managing existing share: \(shareRecordID)")
    }

    // MARK: - Accept Share

    /// Accept a share invitation
    func acceptShare(metadata: CKShare.Metadata) async {
        do {
            try await cloudKitManager.acceptShare(metadata: metadata)

            // Notify app to refresh
            NotificationCenter.default.post(
                name: .shareAccepted,
                object: metadata
            )

        } catch {
            self.error = error
            print("Failed to accept share: \(error)")
        }
    }
}

// MARK: - Notifications

extension Notification.Name {
    static let shareAccepted = Notification.Name("shareAccepted")
}
