//
//  XCTestCase+SwiftData.swift
//  ohana-noteTests
//
//  SwiftData test utilities
//

import SwiftData
import XCTest
@testable import ohana_note

extension XCTestCase {

    /// Creates an in-memory ModelContext for testing.
    /// - Returns: A ModelContext configured for in-memory storage.
    /// - Throws: If the ModelContainer cannot be created.
    func createInMemoryModelContext() throws -> ModelContext {
        let schema = Schema([
            TodoItem.self,
            Translation.self,
            Subtask.self,
            TodoList.self,
            FamilyMember.self
        ])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [config])
        return container.mainContext
    }

    /// Creates an in-memory ModelContainer for testing.
    /// - Returns: A ModelContainer configured for in-memory storage.
    /// - Throws: If the ModelContainer cannot be created.
    func createInMemoryModelContainer() throws -> ModelContainer {
        let schema = Schema([
            TodoItem.self,
            Translation.self,
            Subtask.self,
            TodoList.self,
            FamilyMember.self
        ])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
}

// MARK: - Async Test Helpers

extension XCTestCase {

    /// Runs an async test with a timeout.
    /// - Parameters:
    ///   - timeout: The timeout in seconds (default: 10).
    ///   - operation: The async operation to run.
    func runAsyncTest(
        timeout: TimeInterval = 10,
        _ operation: @escaping () async throws -> Void
    ) {
        let expectation = expectation(description: "Async operation")

        Task {
            do {
                try await operation()
                expectation.fulfill()
            } catch {
                XCTFail("Async operation failed: \(error)")
                expectation.fulfill()
            }
        }

        wait(for: [expectation], timeout: timeout)
    }
}
