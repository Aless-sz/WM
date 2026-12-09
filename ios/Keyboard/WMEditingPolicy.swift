import Foundation

enum WMEditingPolicy {
    // Only append a space in ordinary prose, never inside an existing word
    // or when replacing selected text or the host does not provide enough context.
    // Evaluate document context only for enabled punctuation.
    static func punctuation(_ mark: String, before: @autoclosure () -> String?, after: @autoclosure () -> String?,
                            enabled: Bool, selection: @autoclosure () -> String? = nil) -> String {
        guard enabled, mark == "." || mark == ",",
              selection()?.isEmpty != false,
              let last = before()?.last, last.isLetter,
              after()?.isEmpty == true else { return mark }
        return mark + " "
    }
}
