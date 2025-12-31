//
//  TodoItemTests.swift
//  ohana-noteTests
//
//  Tests for TodoItem model
//

import SwiftData
import XCTest
@testable import ohana_note

final class TodoItemTests: XCTestCase {

    // MARK: - Title Accessor Tests

    func testTitleForEnglishReturnsEnglishValue() {
        let todo = ModelFactory.createTodo(titleEN: "Buy milk", titleZH: "买牛奶")

        XCTAssertEqual(todo.title(for: "en"), "Buy milk")
    }

    func testTitleForChineseReturnsChineseValue() {
        let todo = ModelFactory.createTodo(titleEN: "Buy milk", titleZH: "买牛奶")

        XCTAssertEqual(todo.title(for: "zh"), "买牛奶")
    }

    func testTitleForUnknownLanguageFallsBackToEnglish() {
        let todo = ModelFactory.createTodo(titleEN: "Buy milk", titleZH: "买牛奶")

        XCTAssertEqual(todo.title(for: "es"), "Buy milk")
    }

    func testTitleFallbackToChineseWhenEnglishEmpty() {
        let todo = ModelFactory.createTodo(titleEN: "", titleZH: "买牛奶")

        XCTAssertEqual(todo.title(for: "fr"), "买牛奶")
    }

    func testTitleReturnsEmptyWhenBothEmpty() {
        let todo = ModelFactory.createTodo(titleEN: "", titleZH: "")

        XCTAssertEqual(todo.title(for: "en"), "")
        XCTAssertEqual(todo.title(for: "zh"), "")
    }

    // MARK: - Notes Accessor Tests

    func testNotesForEnglishReturnsEnglishValue() {
        let todo = ModelFactory.createTodo(notesEN: "From the store", notesZH: "从商店买")

        XCTAssertEqual(todo.notes(for: "en"), "From the store")
    }

    func testNotesForChineseReturnsChineseValue() {
        let todo = ModelFactory.createTodo(notesEN: "From the store", notesZH: "从商店买")

        XCTAssertEqual(todo.notes(for: "zh"), "从商店买")
    }

    func testNotesFallbackToEnglishForUnknownLanguage() {
        let todo = ModelFactory.createTodo(notesEN: "From the store", notesZH: "从商店买")

        XCTAssertEqual(todo.notes(for: "ja"), "From the store")
    }

    func testNotesFallbackToChineseWhenEnglishEmpty() {
        let todo = ModelFactory.createTodo(notesEN: "", notesZH: "从商店买")

        XCTAssertEqual(todo.notes(for: "de"), "从商店买")
    }

    // MARK: - Title Setter Tests

    func testSetTitleForEnglishUpdatesEnglishValue() {
        let todo = ModelFactory.createTodo()

        todo.setTitle("Updated title", for: "en")

        XCTAssertEqual(todo.titleEN, "Updated title")
    }

    func testSetTitleForChineseUpdatesChineseValue() {
        let todo = ModelFactory.createTodo()

        todo.setTitle("更新的标题", for: "zh")

        XCTAssertEqual(todo.titleZH, "更新的标题")
    }

    func testSetTitleUpdatesLastModifiedDate() {
        let todo = ModelFactory.createTodo()
        let originalDate = todo.lastModifiedDate

        // Small delay to ensure different timestamp
        Thread.sleep(forTimeInterval: 0.01)

        todo.setTitle("New title", for: "en")

        XCTAssertGreaterThan(todo.lastModifiedDate, originalDate)
    }

    // MARK: - Notes Setter Tests

    func testSetNotesForEnglishUpdatesEnglishValue() {
        let todo = ModelFactory.createTodo()

        todo.setNotes("Updated notes", for: "en")

        XCTAssertEqual(todo.notesEN, "Updated notes")
    }

    func testSetNotesForChineseUpdatesChineseValue() {
        let todo = ModelFactory.createTodo()

        todo.setNotes("更新的备注", for: "zh")

        XCTAssertEqual(todo.notesZH, "更新的备注")
    }

    // MARK: - hasTranslation Tests

    func testHasTranslationReturnsTrueWhenEnglishExists() {
        let todo = ModelFactory.createTodo(titleEN: "Test")

        XCTAssertTrue(todo.hasTranslation(for: "en"))
    }

    func testHasTranslationReturnsFalseWhenEnglishEmpty() {
        let todo = ModelFactory.createTodo(titleEN: "")

        XCTAssertFalse(todo.hasTranslation(for: "en"))
    }

    func testHasTranslationReturnsTrueWhenChineseExists() {
        let todo = ModelFactory.createTodo(titleZH: "测试")

        XCTAssertTrue(todo.hasTranslation(for: "zh"))
    }

    func testHasTranslationReturnsFalseWhenChineseEmpty() {
        let todo = ModelFactory.createTodo(titleEN: "Test", titleZH: "")

        XCTAssertFalse(todo.hasTranslation(for: "zh"))
    }

    func testHasTranslationReturnsFalseForUnknownLanguage() {
        let todo = ModelFactory.createTodo()

        XCTAssertFalse(todo.hasTranslation(for: "es"))
    }

    // MARK: - CloudKit Compatibility Tests

    func testAllPropertiesHaveDefaultValues() {
        let todo = TodoItem()

        XCTAssertEqual(todo.titleEN, "")
        XCTAssertEqual(todo.titleZH, "")
        XCTAssertEqual(todo.notesEN, "")
        XCTAssertEqual(todo.notesZH, "")
        XCTAssertEqual(todo.priority, 0)
        XCTAssertEqual(todo.isCompleted, false)
        XCTAssertEqual(todo.primaryLanguage, "en")
        XCTAssertNil(todo.dueDate)
        XCTAssertNil(todo.completedDate)
        XCTAssertNil(todo.assignedToUserId)
        XCTAssertNil(todo.assignedToName)
        XCTAssertNotNil(todo.id)
        XCTAssertNotNil(todo.createdDate)
        XCTAssertNotNil(todo.lastModifiedDate)
    }

    func testRelationshipsAreOptional() {
        let todo = TodoItem()

        // These should not crash - relationships must be optional for CloudKit
        todo.subtasks = nil
        todo.additionalTranslations = nil
        todo.parentList = nil

        XCTAssertNil(todo.subtasks)
        XCTAssertNil(todo.additionalTranslations)
        XCTAssertNil(todo.parentList)
    }

    func testRelationshipsCanBeEmptyArrays() {
        let todo = TodoItem()

        todo.subtasks = []
        todo.additionalTranslations = []

        XCTAssertEqual(todo.subtasks?.count, 0)
        XCTAssertEqual(todo.additionalTranslations?.count, 0)
    }

    // MARK: - Completion Tests

    func testIsCompletedDefaultsFalse() {
        let todo = TodoItem()

        XCTAssertFalse(todo.isCompleted)
    }

    func testCompletedDateDefaultsNil() {
        let todo = TodoItem()

        XCTAssertNil(todo.completedDate)
    }

    // MARK: - Priority Tests

    func testPriorityDefaultsToZero() {
        let todo = TodoItem()

        XCTAssertEqual(todo.priority, 0)
    }

    func testPriorityCanBeSet() {
        let todo = ModelFactory.createTodo(priority: 2)

        XCTAssertEqual(todo.priority, 2)
    }

    // MARK: - Initialization Tests

    func testInitializerSetsTitle() {
        let todo = TodoItem(title: "Test title", primaryLanguage: "en")

        XCTAssertEqual(todo.titleEN, "Test title")
        XCTAssertEqual(todo.titleZH, "Test title") // Initially both are set
    }

    func testInitializerSetsPrimaryLanguage() {
        let todo = TodoItem(title: "Test", primaryLanguage: "zh")

        XCTAssertEqual(todo.primaryLanguage, "zh")
    }

    func testInitializerSetsNotes() {
        let todo = TodoItem(title: "Test", notes: "Some notes")

        XCTAssertEqual(todo.notesEN, "Some notes")
        XCTAssertEqual(todo.notesZH, "Some notes")
    }

    func testInitializerSetsDueDate() {
        let date = Date()
        let todo = TodoItem(title: "Test", dueDate: date)

        XCTAssertEqual(todo.dueDate, date)
    }

    // MARK: - UUID Tests

    func testEachTodoHasUniqueId() {
        let todo1 = TodoItem()
        let todo2 = TodoItem()

        XCTAssertNotEqual(todo1.id, todo2.id)
    }
}
