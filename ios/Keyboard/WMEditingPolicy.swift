import Foundation

enum WMEditingPolicy {
    // Only append a space in ordinary prose, never inside an existing word
    // or when the host does not provide enough context.
    static func punctuation(_ mark: String, before: String?, after: String?, enabled: Bool) -> String {
        guard enabled, mark == "." || mark == ",",
              let last = before?.last, last.isLetter,
              let after, after.isEmpty else { return mark }
        return mark + " "
    }
}
