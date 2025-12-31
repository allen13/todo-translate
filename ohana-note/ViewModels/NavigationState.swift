import CloudKit
import Combine
import SwiftUI

// MARK: - Sheet Destinations

/// Represents all possible sheet presentations in the app.
/// Using a single enum prevents sheet presentation race conditions.
enum SheetDestination: Identifiable, Equatable {
    case createList
    case createTodo(TodoList?)
    case editTodo(TodoItem)
    case listDetail(TodoList)
    // Note: Share sheets use .cloudSharingSheet() modifier separately

    var id: String {
        switch self {
        case .createList:
            return "createList"
        case .createTodo(let list):
            return "createTodo-\(list?.id.uuidString ?? "default")"
        case .editTodo(let todo):
            return "editTodo-\(todo.id)"
        case .listDetail(let list):
            return "listDetail-\(list.id)"
        }
    }

    static func == (lhs: SheetDestination, rhs: SheetDestination) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Navigation State

/// Manages navigation state for the app, including sheet presentations.
/// Use this instead of multiple @State booleans for sheets.
///
/// Usage:
/// ```swift
/// @StateObject private var navigationState = NavigationState()
///
/// var body: some View {
///     List { ... }
///     .sheet(item: $navigationState.activeSheet) { destination in
///         switch destination {
///         case .createList:
///             CreateTodoListView(onComplete: { navigationState.dismiss() })
///         case .createTodo(let list):
///             TodoCreationView(todoList: list, onComplete: { navigationState.dismiss() })
///         // ... other cases
///         }
///     }
/// }
/// ```
@MainActor
final class NavigationState: ObservableObject {

    // MARK: - Sheet State

    /// The currently presented sheet, if any.
    @Published var activeSheet: SheetDestination?

    // MARK: - Navigation Path

    /// Navigation path for NavigationStack.
    @Published var path = NavigationPath()

    // MARK: - Loading State

    /// Indicates if a sheet-related operation is loading (e.g., preparing share).
    @Published var isLoadingSheet = false

    // MARK: - Actions

    /// Presents a sheet destination.
    /// - Parameter sheet: The sheet to present.
    func present(_ sheet: SheetDestination) {
        activeSheet = sheet
    }

    /// Dismisses the currently active sheet.
    func dismiss() {
        activeSheet = nil
    }

    /// Presents a sheet after a loading operation completes.
    /// - Parameters:
    ///   - sheet: The sheet to present.
    ///   - prepare: Async preparation work before presenting.
    func presentAfterLoading(
        _ sheet: @escaping @autoclosure () -> SheetDestination,
        prepare: @escaping () async -> Void
    ) {
        isLoadingSheet = true
        Task {
            await prepare()
            isLoadingSheet = false
            activeSheet = sheet()
        }
    }

    // MARK: - Navigation Helpers

    /// Pops to the root of the navigation stack.
    func popToRoot() {
        path = NavigationPath()
    }

    /// Pops one level from the navigation stack.
    func pop() {
        if !path.isEmpty {
            path.removeLast()
        }
    }
}

// MARK: - View Extension for Sheet Handling

extension View {
    /// Applies standard sheet handling with the NavigationState.
    /// - Parameters:
    ///   - navigationState: The navigation state object.
    ///   - content: A closure that returns the view for each sheet destination.
    /// - Returns: A view with sheet handling applied.
    func withSheetHandling(
        _ navigationState: NavigationState,
        @ViewBuilder content: @escaping (SheetDestination) -> some View
    ) -> some View {
        self.sheet(item: Binding(
            get: { navigationState.activeSheet },
            set: { navigationState.activeSheet = $0 }
        )) { destination in
            content(destination)
        }
    }
}
