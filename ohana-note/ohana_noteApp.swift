//
//  ohana_noteApp.swift
//  ohana-note
//
//  Created by tallen on 11/2/25.
//

import Foundation
import SwiftData
import SwiftUI

@main
struct ohana_noteApp: App {
    @StateObject private var cloudKitManager = CloudKitManager()

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            TodoItem.self,
            Translation.self,
            Subtask.self,
            TodoList.self,
            FamilyMember.self
        ])

        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic
        )

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])

            // Note: SwiftData handles conflict resolution automatically
            // CloudKit sync conflicts are resolved by the system

            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(cloudKitManager)
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { userActivity in
                    // Handle CloudKit share acceptance
                    handleCloudKitShareAcceptance(userActivity)
                }
                .task {
                    // Check CloudKit account status on launch
                    await cloudKitManager.checkAccountStatus()

                    // Set up database subscription for sync notifications
                    if cloudKitManager.isAvailable {
                        try? await cloudKitManager.setupDatabaseSubscription()
                    }
                }
        }
        .modelContainer(sharedModelContainer)
    }

    // MARK: - Share Acceptance

    private func handleCloudKitShareAcceptance(_ userActivity: NSUserActivity) {
        // CloudKit share metadata is in the userInfo dictionary
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb else { return }

        // Note: Share acceptance is handled by the system automatically
        // We just need to refresh the UI when a share is accepted
        // The actual share metadata would be available in a proper scene delegate
        print("User activity detected: \(userActivity.activityType)")
    }
}
