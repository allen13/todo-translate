//
//  CloudKitManager.swift
//  ohana-note
//
//  Created by Claude Code
//

import CloudKit
import Combine
import Foundation
import SwiftData

@MainActor
class CloudKitManager: ObservableObject {
    private let container: CKContainer
    private let privateDB: CKDatabase
    private let sharedDB: CKDatabase

    @Published var accountStatus: CKAccountStatus = .couldNotDetermine
    @Published var isAvailable: Bool = false
    @Published var currentUserRecordID: CKRecord.ID?
    @Published var error: Error?

    init(containerIdentifier: String = "iCloud.polarisai.ohana-note") {
        self.container = CKContainer(identifier: containerIdentifier)
        self.privateDB = container.privateCloudDatabase
        self.sharedDB = container.sharedCloudDatabase
    }

    // MARK: - Account Status

    func checkAccountStatus() async {
        do {
            let status = try await container.accountStatus()
            accountStatus = status
            isAvailable = (status == .available)

            if status == .available {
                await fetchUserRecordID()
            }
        } catch {
            self.error = error
            print("Failed to check CloudKit account status: \(error)")
        }
    }

    func fetchUserRecordID() async {
        do {
            let recordID = try await container.userRecordID()
            currentUserRecordID = recordID
            print("CloudKit user record ID: \(recordID.recordName)")
        } catch {
            self.error = error
            print("Failed to fetch user record ID: \(error)")
        }
    }

    // MARK: - Custom Zone Management

    /// Create a custom zone for a todo list
    func createCustomZone(for todoListID: UUID) async throws -> CKRecordZone {
        let zoneName = "TodoListZone_\(todoListID.uuidString)"
        let zoneID = CKRecordZone.ID(zoneName: zoneName, ownerName: CKCurrentUserDefaultName)
        let zone = CKRecordZone(zoneID: zoneID)

        let result = try await privateDB.modifyRecordZones(saving: [zone], deleting: [])
        guard let savedZone = result.saveResults.first?.value else {
            throw CloudKitError.zoneCreationFailed
        }

        switch savedZone {
        case .success(let zone):
            print("Created custom zone: \(zone.zoneID.zoneName)")
            return zone
        case .failure(let error):
            throw error
        }
    }

    /// Fetch existing zone for a todo list
    func fetchZone(zoneName: String) async throws -> CKRecordZone? {
        let zoneID = CKRecordZone.ID(zoneName: zoneName, ownerName: CKCurrentUserDefaultName)

        do {
            let result = try await privateDB.recordZone(for: zoneID)
            return result
        } catch let error as CKError where error.code == .zoneNotFound {
            return nil
        } catch {
            throw error
        }
    }

    // MARK: - Zone-Wide Sharing

    /// Create a CKShare for a custom zone (zone-wide sharing)
    func createZoneShare(
        for zoneID: CKRecordZone.ID,
        title: String
    ) async throws -> CKShare {
        let share = CKShare(recordZoneID: zoneID)
        share[CKShare.SystemFieldKey.title] = title as CKRecordValue
        share.publicPermission = .none // Only invited users

        let savedRecord = try await privateDB.save(share)

        // The saved record should be a CKShare
        guard let savedShare = savedRecord as? CKShare else {
            throw CloudKitError.shareCreationFailed
        }

        print("Created zone share: \(savedShare.recordID)")

        return savedShare
    }

    /// Stop sharing a zone
    func stopSharing(shareRecordID: String) async throws {
        let recordID = CKRecord.ID(recordName: shareRecordID)
        _ = try await privateDB.deleteRecord(withID: recordID)
        print("Stopped sharing: \(shareRecordID)")
    }

    /// Accept a share from another user
    func acceptShare(metadata: CKShare.Metadata) async throws {
        let share = try await container.accept(metadata)
        print("Accepted share: \(share.recordID)")
    }

    // MARK: - Participant Management

    /// Fetch participants for a share
    func fetchParticipants(for share: CKShare) -> [CKShare.Participant] {
        return share.participants
    }

    /// Remove a participant from a share
    func removeParticipant(
        _ participant: CKShare.Participant,
        from share: CKShare
    ) async throws {
        share.removeParticipant(participant)
        let updatedShare = try await privateDB.save(share)
        print("Removed participant from share: \(updatedShare.recordID)")
    }

    // MARK: - Database Queries

    /// Query both private and shared databases for todo lists
    func queryAllTodoLists() async throws -> ([CKRecord], [CKRecord]) {
        let predicate = NSPredicate(value: true) // Fetch all
        let query = CKQuery(recordType: "CD_TodoList", predicate: predicate)

        async let privateRecords = try privateDB.records(matching: query)
        async let sharedRecords = try sharedDB.records(matching: query)

        let (privateResult, sharedResult) = try await (privateRecords, sharedRecords)

        let ownedLists = privateResult.matchResults.compactMap { try? $0.1.get() }
        let sharedLists = sharedResult.matchResults.compactMap { try? $0.1.get() }

        return (ownedLists, sharedLists)
    }

    // MARK: - Sync Notifications

    /// Set up database subscription for real-time sync notifications
    func setupDatabaseSubscription() async throws {
        let subscription = CKDatabaseSubscription(subscriptionID: "ohana-note-changes")

        let notificationInfo = CKSubscription.NotificationInfo()
        notificationInfo.shouldSendContentAvailable = true

        subscription.notificationInfo = notificationInfo

        do {
            _ = try await privateDB.save(subscription)
            print("Database subscription created")
        } catch let error as CKError where error.code == .serverRejectedRequest {
            // Subscription already exists
            print("Database subscription already exists")
        } catch {
            throw error
        }
    }

    // MARK: - Errors

    enum CloudKitError: LocalizedError {
        case zoneCreationFailed
        case shareCreationFailed
        case accountUnavailable

        var errorDescription: String? {
            switch self {
            case .zoneCreationFailed:
                return "Failed to create custom zone"
            case .shareCreationFailed:
                return "Failed to create share"
            case .accountUnavailable:
                return "iCloud account is not available"
            }
        }
    }
}
