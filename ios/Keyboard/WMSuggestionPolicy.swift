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

    // Only undo a single adjacent transposition, when the lexical engine found
    // one possible correction. Do not guess after an insertion or substitution.
    static func conservativeCorrection(_ token: String, candidates: [String]) -> String? {
        guard candidates.count == 1, let candidate = candidates.first,
              token == token.lowercased() else { return nil }
        let a = Array(token.precomposedStringWithCanonicalMapping)
        let b = Array(candidate.precomposedStringWithCanonicalMapping)
        guard a.count >= 5, a.count == b.count else { return nil }
        let mismatches = a.indices.filter { a[$0] != b[$0] }
        guard mismatches.count == 2 else { return nil }
        let i = mismatches[0], j = mismatches[1]
        guard j == i + 1, a[i] == b[j], a[j] == b[i] else { return nil }
        return candidate
    }

    static func matchCase(_ candidate: String, to original: String) -> String {
        if original == original.uppercased() { return candidate.uppercased() }
        if let first = original.first, first.isUppercase {
            return candidate.prefix(1).uppercased() + String(candidate.dropFirst())
        }
        return candidate
    }
}
