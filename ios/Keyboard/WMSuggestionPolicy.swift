import Foundation

enum WMContextPurpose {
    case suggestions, correction
}

struct WMLocalWritingOptions {
    var suggestions = false
    var correction = false

    func enables(_ purpose: WMContextPurpose) -> Bool {
        switch purpose {
        case .suggestions: return suggestions
        case .correction: return correction
        }
    }
}

enum WMSuggestionPolicy {
    struct Snapshot {
        let token: String
        let atEnd: Bool
        let appendOnly: Bool
    }

    enum Language: UInt32 {
        // Keep in sync with WM_IOS_LANG_* in wm_ios_engine.h.
        case spanish = 0, english = 1, french = 2

        func accepts(_ character: Character) -> Bool {
            if WMSuggestionPolicy.latinLetters.contains(character) { return true }
            switch self {
            case .spanish: return WMSuggestionPolicy.spanishLetters.contains(character)
            case .english: return false
            case .french: return WMSuggestionPolicy.frenchLetters.contains(character)
            }
        }
    }

    private static let latinLetters = Set("abcdefghijklmnopqrstuvwxyz")
    private static let spanishLetters = Set("ñáéíóúü")
    private static let frenchLetters = Set("àâæçéèêëîïôœùûüÿ")
    private static let rightBoundaries = Set(".,;:!?¡¿")

    static func token(before: String?, after: String?, selection: String?) -> String? {
        snapshot(after: after, selection: selection, before: before, purpose: .suggestions)?.token
    }

    // Check selection and the right boundary before retrieving any left context.
    // Unknown right context is never interpreted as the end of the document.
    // For explicit completion only, an unknown right side permits adding a suffix without deletion.
    static func snapshot(after: @autoclosure () -> String?, selection: @autoclosure () -> String?,
                         before: @autoclosure () -> String?, purpose: WMContextPurpose,
                         language: Language = .spanish) -> Snapshot? {
        guard selection()?.isEmpty != false else { return nil }
        let right = after()
        switch purpose {
        case .suggestions:
            guard right?.first.map({ $0.isWhitespace || rightBoundaries.contains($0) }) ?? true else { return nil }
        case .correction:
            guard right?.isEmpty == true else { return nil }
        }
        guard let before = before() else { return nil }
        let tail = Array(before.reversed().prefix(33).prefix(while: { !$0.isWhitespace }))
        guard tail.count >= 2, tail.count <= 32 else { return nil }
        let token = String(tail.reversed())
        let key = token.precomposedStringWithCanonicalMapping.lowercased()
        guard key.allSatisfy({ language.accepts($0) }) else { return nil }
        return Snapshot(token: token, atEnd: right?.isEmpty == true, appendOnly: right == nil)
    }

    static func explicitSuffix(_ candidate: String, to snapshot: Snapshot) -> String? {
        guard snapshot.appendOnly, candidate.hasPrefix(snapshot.token),
              candidate.count > snapshot.token.count else { return nil }
        return String(candidate.dropFirst(snapshot.token.count))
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
