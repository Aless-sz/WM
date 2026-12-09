import Foundation

enum WMSuggestionPolicy {
    private static let spanishLetters = Set("abcdefghijklmnñopqrstuvwxyzáéíóúü")
    private static let rightBoundaries = Set(".,;:!?¡¿")

    static func token(before: String?, after: String?, selection: String?) -> String? {
        guard selection?.isEmpty != false, let before, let after,
              after.first.map({ $0.isWhitespace || rightBoundaries.contains($0) }) ?? true else { return nil }
        let tail = Array(before.reversed().prefix(33).prefix(while: { !$0.isWhitespace }))
        guard tail.count >= 2, tail.count <= 32 else { return nil }
        let token = String(tail.reversed())
        let key = token.precomposedStringWithCanonicalMapping.lowercased()
        guard key.allSatisfy({ spanishLetters.contains($0) }) else { return nil }
        return token
    }

    static func matchCase(_ candidate: String, to original: String) -> String {
        if original == original.uppercased() { return candidate.uppercased() }
        if let first = original.first, first.isUppercase {
            return candidate.prefix(1).uppercased() + String(candidate.dropFirst())
        }
        return candidate
    }
}
