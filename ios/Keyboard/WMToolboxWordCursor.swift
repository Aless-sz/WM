import Foundation

/// A word-navigation subset. No contextual text is stored, and only the side
/// requested by the user is fetched after the normal-field gate passes.
enum WMToolboxWordCursor {
    enum Direction: Equatable { case backward, forward }
    private static let limit = 64

    static func offset(_ direction: Direction, normal: Bool, secure: Bool?,
                       selected: @autoclosure () -> String?,
                       before: @autoclosure () -> String?, after: @autoclosure () -> String?) -> Int? {
        guard normal, secure == false, selected()?.isEmpty != false else { return nil }
        switch direction {
        case .backward:
            guard let text = before() else { return nil }
            return distance(in: text.reversed().prefix(limit + 1)).map { -$0 }
        case .forward:
            guard let text = after() else { return nil }
            return distance(in: text.prefix(limit + 1))
        }
    }

    private static func distance<S: Sequence>(in characters: S) -> Int? where S.Element == Character {
        var skipped = 0
        var metWord = false
        for ch in characters {
            // Refuse to cross line breaks or complex graphemes. For traversed
            // characters, Swift, scalar and UTF-16 lengths always agree.
            if ch.isNewline { break }
            guard ch.unicodeScalars.count == 1, let scalar = ch.unicodeScalars.first,
                  scalar.value <= 0xFFFF else { return nil }
            let isWord = CharacterSet.alphanumerics.contains(scalar)
            if metWord, !isWord { break }
            metWord = metWord || isWord
            guard skipped < limit else { return nil }
            skipped += 1
        }
        return metWord && skipped > 0 ? skipped : nil
    }
}
