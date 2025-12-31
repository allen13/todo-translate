import Foundation

extension Array {
    /// Splits the array into chunks of the specified size.
    /// - Parameter size: The maximum size of each chunk.
    /// - Returns: An array of arrays, each containing at most `size` elements.
    ///
    /// Example:
    /// ```swift
    /// [1, 2, 3, 4, 5].chunked(into: 2)
    /// // Returns [[1, 2], [3, 4], [5]]
    /// ```
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
