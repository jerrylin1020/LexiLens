import Foundation

/// Normalizes the user-configured context-explanation trigger key to a single
/// lowercase ASCII letter, falling back to the default when input is empty or
/// has no usable letter.
enum ContextExplanationHotkey {
    static let `default` = "e"

    static func normalize(_ raw: String?) -> String {
        guard
            let raw,
            let letter = raw.lowercased().first(where: { $0.isLetter && $0.isASCII })
        else {
            return Self.default
        }
        return String(letter)
    }
}
