//
//  TodoListTests.swift
//  ohana-noteTests
//
//  Tests for TodoList model
//

import SwiftData
import XCTest
@testable import ohana_note

final class TodoListTests: XCTestCase {

    // MARK: - Name Accessor Tests

    func testNameForEnglishReturnsEnglishValue() {
        let list = ModelFactory.createList(nameEN: "Shopping", nameZH: "购物")

        XCTAssertEqual(list.name(for: "en"), "Shopping")
    }

    func testNameForChineseReturnsChineseValue() {
        let list = ModelFactory.createList(nameEN: "Shopping", nameZH: "购物")

        XCTAssertEqual(list.name(for: "zh"), "购物")
    }

    func testNameFallbackToEnglishForUnknownLanguage() {
        let list = ModelFactory.createList(nameEN: "Shopping", nameZH: "购物")

        XCTAssertEqual(list.name(for: "es"), "Shopping")
    }

    func testNameFallbackToChineseWhenEnglishEmpty() {
        let list = TodoList()
        list.nameEN = ""
        list.nameZH = "购物"

        XCTAssertEqual(list.name(for: "fr"), "购物")
    }

    // MARK: - Name Setter Tests

    func testSetNameForEnglishUpdatesEnglishValue() {
        let list = ModelFactory.createList()

        list.setName("Updated", for: "en")

        XCTAssertEqual(list.nameEN, "Updated")
    }

    func testSetNameForChineseUpdatesChineseValue() {
        let list = ModelFactory.createList()

        list.setName("更新", for: "zh")

        XCTAssertEqual(list.nameZH, "更新")
    }

    // MARK: - CloudKit Compatibility Tests

    func testAllPropertiesHaveDefaultValues() {
        let list = TodoList()

        XCTAssertEqual(list.nameEN, "")
        XCTAssertEqual(list.nameZH, "")
        XCTAssertEqual(list.colorHex, "#007AFF")
        XCTAssertEqual(list.isDefault, false)
        XCTAssertEqual(list.primaryLanguage, "en")
        XCTAssertEqual(list.isOwned, true)
        XCTAssertEqual(list.isShared, false)
        XCTAssertNil(list.shareRecordID)
        XCTAssertNil(list.zoneID)
        XCTAssertNotNil(list.id)
        XCTAssertNotNil(list.createdDate)
    }

    func testRelationshipsAreOptional() {
        let list = TodoList()

        list.items = nil
        list.additionalTranslations = nil

        XCTAssertNil(list.items)
        XCTAssertNil(list.additionalTranslations)
    }

    func testRelationshipsCanBeEmptyArrays() {
        let list = TodoList()

        list.items = []
        list.additionalTranslations = []

        XCTAssertEqual(list.items?.count, 0)
        XCTAssertEqual(list.additionalTranslations?.count, 0)
    }

    // MARK: - Initialization Tests

    func testInitializerSetsName() {
        let list = TodoList(name: "Test List")

        XCTAssertEqual(list.nameEN, "Test List")
        XCTAssertEqual(list.nameZH, "Test List")
    }

    func testInitializerSetsColorHex() {
        let list = TodoList(name: "Test", colorHex: "#FF0000")

        XCTAssertEqual(list.colorHex, "#FF0000")
    }

    func testInitializerSetsIsDefault() {
        let list = TodoList(name: "Test", isDefault: true)

        XCTAssertTrue(list.isDefault)
    }

    func testInitializerSetsPrimaryLanguage() {
        let list = TodoList(name: "Test", primaryLanguage: "zh")

        XCTAssertEqual(list.primaryLanguage, "zh")
    }

    // MARK: - Sharing Tests

    func testIsSharedDefaultsFalse() {
        let list = TodoList()

        XCTAssertFalse(list.isShared)
    }

    func testIsOwnedDefaultsTrue() {
        let list = TodoList()

        XCTAssertTrue(list.isOwned)
    }

    func testShareRecordIDDefaultsNil() {
        let list = TodoList()

        XCTAssertNil(list.shareRecordID)
    }

    func testZoneIDDefaultsNil() {
        let list = TodoList()

        XCTAssertNil(list.zoneID)
    }

    // MARK: - UUID Tests

    func testEachListHasUniqueId() {
        let list1 = TodoList()
        let list2 = TodoList()

        XCTAssertNotEqual(list1.id, list2.id)
    }

    // MARK: - SwiftData Integration Tests

    func testCascadeDeleteRemovesItems() throws {
        let modelContext = try createInMemoryModelContext()

        let list = ModelFactory.createList()
        let todo = ModelFactory.createTodo()
        todo.parentList = list
        list.items = [todo]

        modelContext.insert(list)
        try modelContext.save()

        // Delete the list
        modelContext.delete(list)
        try modelContext.save()

        // Verify todo was also deleted (cascade)
        let descriptor = FetchDescriptor<TodoItem>()
        let todos = try modelContext.fetch(descriptor)
        XCTAssertEqual(todos.count, 0)
    }

    func testListCanHaveMultipleItems() throws {
        let modelContext = try createInMemoryModelContext()

        let list = ModelFactory.createListWithTodos(todoCount: 5)

        modelContext.insert(list)
        try modelContext.save()

        // Verify all todos are associated
        XCTAssertEqual(list.items?.count, 5)
    }
}
