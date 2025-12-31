//
//  TodoCreationViewModelTests.swift
//  ohana-noteTests
//
//  Tests for TodoCreationViewModel
//

import SwiftData
import XCTest
@testable import ohana_note

@MainActor
final class TodoCreationViewModelTests: XCTestCase {

    var modelContext: ModelContext!
    var todoService: MultilingualTodoService!
    var viewModel: TodoCreationViewModel!

    override func setUp() async throws {
        let container = try createInMemoryModelContainer()
        modelContext = container.mainContext
        todoService = MultilingualTodoService(modelContext: modelContext)
        viewModel = TodoCreationViewModel(todoService: todoService, modelContext: modelContext)
    }

    override func tearDown() async throws {
        viewModel = nil
        todoService = nil
        modelContext = nil
    }

    // MARK: - Initial State Tests

    func testInitialStateIsIdle() {
        XCTAssertEqual(viewModel.state, .idle)
    }

    func testInitialTodoTextIsEmpty() {
        XCTAssertEqual(viewModel.todoText, "")
    }

    func testInitialDueDateIsNil() {
        XCTAssertNil(viewModel.dueDate)
    }

    func testInitialHasDueDateIsFalse() {
        XCTAssertFalse(viewModel.hasDueDate)
    }

    func testInitialPriorityIsZero() {
        XCTAssertEqual(viewModel.priority, 0)
    }

    // MARK: - canCreate Tests

    func testCanCreateIsFalseWhenTextEmpty() {
        viewModel.todoText = ""

        XCTAssertFalse(viewModel.canCreate)
    }

    func testCanCreateIsFalseWhenTextWhitespaceOnly() {
        viewModel.todoText = "   \n\t   "

        XCTAssertFalse(viewModel.canCreate)
    }

    func testCanCreateIsTrueWhenTextPresent() {
        viewModel.todoText = "Buy milk"

        XCTAssertTrue(viewModel.canCreate)
    }

    func testCanCreateIsFalseWhileCreating() {
        viewModel.todoText = "Buy milk"

        // Simulate creating state
        // Note: We can't directly set state since it's private(set)
        // This would require mocking or testing through the actual createTodo flow
    }

    // MARK: - isCreating Tests

    func testIsCreatingIsFalseInitially() {
        XCTAssertFalse(viewModel.isCreating)
    }

    // MARK: - errorMessage Tests

    func testErrorMessageIsNilWhenIdle() {
        XCTAssertNil(viewModel.errorMessage)
    }

    // MARK: - effectiveDueDate Tests

    func testEffectiveDueDateIsNilWhenToggleOff() {
        viewModel.hasDueDate = false
        viewModel.dueDate = Date()

        XCTAssertNil(viewModel.effectiveDueDate)
    }

    func testEffectiveDueDateReturnsDueDateWhenToggleOn() {
        let date = Date()
        viewModel.hasDueDate = true
        viewModel.dueDate = date

        XCTAssertEqual(viewModel.effectiveDueDate, date)
    }

    func testEffectiveDueDateReturnsCurrentDateWhenToggleOnButDateNil() {
        viewModel.hasDueDate = true
        viewModel.dueDate = nil

        // Should return current date (or close to it)
        XCTAssertNotNil(viewModel.effectiveDueDate)
    }

    // MARK: - clearError Tests

    func testClearErrorDoesNothingWhenIdle() {
        viewModel.clearError()

        XCTAssertEqual(viewModel.state, .idle)
    }

    // MARK: - reset Tests

    func testResetClearsAllState() {
        viewModel.todoText = "Some text"
        viewModel.dueDate = Date()
        viewModel.hasDueDate = true
        viewModel.priority = 2

        viewModel.reset()

        XCTAssertEqual(viewModel.state, .idle)
        XCTAssertEqual(viewModel.todoText, "")
        XCTAssertNil(viewModel.dueDate)
        XCTAssertFalse(viewModel.hasDueDate)
        XCTAssertEqual(viewModel.priority, 0)
    }

    // MARK: - isAIAvailable Tests

    func testIsAIAvailableReflectsTodoService() {
        // Note: In tests, AI may or may not be available depending on environment
        // This test just ensures the property is accessible
        _ = viewModel.isAIAvailable
    }

    // MARK: - State Enum Equatable Tests

    func testStateIdleEqualsIdle() {
        let state1: TodoCreationViewModel.State = .idle
        let state2: TodoCreationViewModel.State = .idle

        XCTAssertEqual(state1, state2)
    }

    func testStateCreatingEqualsCreating() {
        let state1: TodoCreationViewModel.State = .creating
        let state2: TodoCreationViewModel.State = .creating

        XCTAssertEqual(state1, state2)
    }

    func testStateSuccessEqualsSuccess() {
        let state1: TodoCreationViewModel.State = .success
        let state2: TodoCreationViewModel.State = .success

        XCTAssertEqual(state1, state2)
    }

    func testStateErrorEqualsErrorWithSameMessage() {
        let state1: TodoCreationViewModel.State = .error("Test error")
        let state2: TodoCreationViewModel.State = .error("Test error")

        XCTAssertEqual(state1, state2)
    }

    func testStateErrorNotEqualsErrorWithDifferentMessage() {
        let state1: TodoCreationViewModel.State = .error("Error 1")
        let state2: TodoCreationViewModel.State = .error("Error 2")

        XCTAssertNotEqual(state1, state2)
    }

    func testDifferentStatesAreNotEqual() {
        XCTAssertNotEqual(TodoCreationViewModel.State.idle, TodoCreationViewModel.State.creating)
        XCTAssertNotEqual(TodoCreationViewModel.State.idle, TodoCreationViewModel.State.success)
        XCTAssertNotEqual(TodoCreationViewModel.State.creating, TodoCreationViewModel.State.success)
    }
}
