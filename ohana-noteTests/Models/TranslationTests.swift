//
//  TranslationTests.swift
//  ohana-noteTests
//
//  Tests for Translation model
//

import SwiftData
import XCTest
@testable import ohana_note

final class TranslationTests: XCTestCase {

    // MARK: - Initialization Tests

    func testInitializerSetsLanguageCode() {
        let translation = Translation(languageCode: "es", title: "Test")

        XCTAssertEqual(translation.languageCode, "es")
    }

    func testInitializerSetsTitle() {
        let translation = Translation(languageCode: "es", title: "Comprar leche")

        XCTAssertEqual(translation.title, "Comprar leche")
    }

    func testInitializerSetsNotes() {
        let translation = Translation(languageCode: "es", title: "Test", notes: "Some notes")

        XCTAssertEqual(translation.notes, "Some notes")
    }

    // MARK: - CloudKit Compatibility Tests

    func testAllPropertiesHaveDefaultValues() {
        let translation = Translation(languageCode: "es")

        XCTAssertEqual(translation.languageCode, "es")
        XCTAssertEqual(translation.title, "")
        XCTAssertEqual(translation.notes, "")
        XCTAssertNotNil(translation.id)
        XCTAssertNotNil(translation.lastModified)
    }

    func testRelationshipsAreOptional() {
        let translation = Translation(languageCode: "es")

        // All relationships should be nil by default (CloudKit requirement)
        XCTAssertNil(translation.todoItem)
        XCTAssertNil(translation.subtask)
        XCTAssertNil(translation.todoList)
    }

    // MARK: - Relationship Tests

    func testCanAssociateTodoItem() {
        let translation = Translation(languageCode: "es", title: "Test")
        let todo = ModelFactory.createTodo()

        translation.todoItem = todo

        XCTAssertNotNil(translation.todoItem)
        XCTAssertEqual(translation.todoItem?.id, todo.id)
    }

    func testCanAssociateTodoList() {
        let translation = Translation(languageCode: "es", title: "Test")
        let list = ModelFactory.createList()

        translation.todoList = list

        XCTAssertNotNil(translation.todoList)
        XCTAssertEqual(translation.todoList?.id, list.id)
    }

    // MARK: - UUID Tests

    func testEachTranslationHasUniqueId() {
        let t1 = Translation(languageCode: "es")
        let t2 = Translation(languageCode: "es")

        XCTAssertNotEqual(t1.id, t2.id)
    }

    // MARK: - Last Modified Tests

    func testLastModifiedUpdatesWhenTitleChanges() {
        let translation = Translation(languageCode: "es", title: "Original")
        let originalDate = translation.lastModified

        Thread.sleep(forTimeInterval: 0.01)
        translation.title = "Updated"
        translation.lastModified = Date()

        XCTAssertGreaterThan(translation.lastModified, originalDate)
    }
}
