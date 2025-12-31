import SwiftData

extension ModelContext {

    /// Saves the context and returns a Result indicating success or failure.
    /// Always logs errors for debugging.
    ///
    /// Usage:
    /// ```swift
    /// switch modelContext.saveWithResult() {
    /// case .success:
    ///     // Handle success
    /// case .failure(let error):
    ///     self.error = error
    /// }
    /// ```
    @discardableResult
    func saveWithResult() -> Result<Void, Error> {
        do {
            try save()
            return .success(())
        } catch {
            print("❌ ModelContext save failed: \(error)")
            return .failure(error)
        }
    }

    /// Saves the context, calling the error handler on failure.
    ///
    /// Usage:
    /// ```swift
    /// modelContext.save { error in
    ///     self.state = .error("Failed to save: \(error.localizedDescription)")
    /// }
    /// ```
    func save(onError: (Error) -> Void) {
        switch saveWithResult() {
        case .success:
            break
        case .failure(let error):
            onError(error)
        }
    }

    /// Saves the context, returning true on success and false on failure.
    /// Logs errors automatically.
    ///
    /// Usage:
    /// ```swift
    /// guard modelContext.saveQuietly() else {
    ///     showErrorAlert = true
    ///     return
    /// }
    /// ```
    @discardableResult
    func saveQuietly() -> Bool {
        switch saveWithResult() {
        case .success:
            return true
        case .failure:
            return false
        }
    }
}
