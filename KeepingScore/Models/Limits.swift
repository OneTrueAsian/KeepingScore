import SwiftUI

/// Upper bounds for typed numbers. Real games never get near these; they stop a
/// long run of digits from overflowing the arithmetic.
enum Limits {
    static let maxEntry = 1_000_000_000

    /// The typed number, or nil when it isn't a whole number within ±maxEntry.
    static func number(_ text: String) -> Int? {
        guard let value = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)),
              value >= -maxEntry, value <= maxEntry else { return nil }
        return value
    }

    static let maxRounds = 999

    /// Why `number(_:)` rejected this text.
    static func problem(with text: String) -> String {
        let digits = text.trimmingCharacters(in: .whitespacesAndNewlines).drop { $0 == "-" }
        return !digits.isEmpty && digits.allSatisfy(\.isNumber)
            ? "That number is too large."
            : "Scores must be whole numbers."
    }
}

extension EnvironmentValues {
    /// Pinned button bars swallow the screen with large text or a short landscape
    /// window, so there the buttons belong in the scrolling content instead.
    var hasRoomForPinnedFooter: Bool {
        !dynamicTypeSize.isAccessibilitySize && verticalSizeClass != .compact
    }
}
