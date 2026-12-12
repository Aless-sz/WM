#if !os(Linux) || !DEBUG || !WM_PRECOMPOSITION_TESTS
#error("The transient precomposition fixture is restricted to the Linux Debug tests.")
#endif

import Foundation

/// Test-only model. It has no UIKit, proxy, file, clipboard, or transport interface.
private struct CompositionFixture {
    enum Selection: Equatable { case none, present, unknown }
    enum RightContext: CaseIterable { case unknown, empty, nonempty }
    enum Invalidation: CaseIterable {
        case externalText, selection, cursor, document, language, mode, traits, lostFocus, hidden, rotation, memoryPressure, cancelled
    }
    enum Choice { case literal, correction }

    struct Target {
        let document: UUID
        /// Opaque revision for a proven focused field/cursor. UUID alone never suffices.
        let revision: UInt64?
        var ordinary: Bool = true
        var secure: Bool? = false
        var focused: Bool = true
        var selection: Selection = .none
        var rightContext: RightContext = .unknown

        var eligible: Bool {
            ordinary && secure == false && focused && selection == .none && revision != nil
        }
    }
    struct Preview: Equatable {
        fileprivate let id: UInt64
        let literal: String
        let correction: String?
    }
    /// The only result contains new text. There is no replacement range or edit operation.
    struct Insertion: Equatable { let text: String }

    private struct Session {
        let document: UUID
        let revision: UInt64
        var word = ""
        var preview: Preview?
    }
    private var session: Session?
    private var nextPreviewID: UInt64 = 0

    @discardableResult
    mutating func begin(explicit: Bool, target: Target) -> Bool {
        session = nil
        guard explicit, target.eligible, let revision = target.revision else { return false }
        session = Session(document: target.document, revision: revision)
        return true
    }

    mutating func ownKey(_ key: Character) -> Bool {
        guard let session,
              key.unicodeScalars.first.map(CharacterSet.letters.contains) == true,
              key.unicodeScalars.allSatisfy({ CharacterSet.letters.contains($0) || CharacterSet.nonBaseCharacters.contains($0) })
        else { return false }
        let next = session.word + String(key)
        guard next.count <= 32, next.utf8.count <= 256 else { return false }
        self.session?.word = next
        self.session?.preview = nil
        return true
    }

    mutating func preview(allowedCorrections: [String]) -> Preview? {
        guard let session, !session.word.isEmpty else { return nil }
        let correction: String?
        if allowedCorrections.count == 1, let candidate = allowedCorrections.first,
           candidate != session.word, candidate.utf8.count <= 256, (1...32).contains(candidate.count),
           candidate.allSatisfy({ letter in
               letter.unicodeScalars.first.map(CharacterSet.letters.contains) == true
                   && letter.unicodeScalars.allSatisfy({ CharacterSet.letters.contains($0) || CharacterSet.nonBaseCharacters.contains($0) })
           }) {
            correction = candidate
        } else {
            correction = nil
        }
        nextPreviewID &+= 1
        let preview = Preview(id: nextPreviewID, literal: session.word, correction: correction)
        self.session?.preview = preview
        return preview
    }

    mutating func confirm(_ preview: Preview, choice: Choice, target: Target) -> Insertion? {
        // Consume on every confirmation attempt, even if stale or refused. No replay.
        defer { session = nil }
        guard let session, session.preview == preview, target.eligible,
              session.document == target.document, target.revision == session.revision else { return nil }
        // Right context provides no evidence of selection, focus or session identity.
        // Even `.nonempty` permits only the requested insertion at the verified cursor,
        // never replacement or a claim that the cursor is at the end of the document.
        switch choice {
        case .literal: return Insertion(text: preview.literal)
        case .correction: return preview.correction.map { Insertion(text: $0) }
        }
    }

    mutating func invalidate(_ reason: Invalidation) { session = nil }
}

@main
private enum TransientPrecompositionTests {
    static func main() {
        var checks = 0
        var failures = 0
        func check(_ name: String, _ condition: @autoclosure () -> Bool) {
            checks += 1
            if condition() { print("PASS: \(name)") }
            else { failures += 1; print("FAIL: \(name)") }
        }

        let document = UUID()
        let normal = CompositionFixture.Target(document: document, revision: 4)
        var fixture = CompositionFixture()
        func enter(_ word: String) -> Bool { word.allSatisfy { fixture.ownKey($0) } }
        func ready() -> CompositionFixture.Preview {
            precondition(fixture.begin(explicit: true, target: normal) && enter("gracais"))
            return fixture.preview(allowedCorrections: ["gracias"])!
        }

        check("default off without explicit entry", !fixture.begin(explicit: false, target: normal) && !fixture.ownKey("a"))
        for right in CompositionFixture.RightContext.allCases {
            var target = normal
            target.rightContext = right
            let before = "inicio "
            let after = right == .nonempty ? " fin" : ""
            var host = before + after
            let preview = ready()
            check("preview contains literal and candidate (\(right))", preview.literal == "gracais" && preview.correction == "gracias")
            check("synthetic host is unchanged before confirmation (\(right))", host == before + after)
            if let result = fixture.confirm(preview, choice: .correction, target: target) {
                host.insert(contentsOf: result.text, at: host.index(host.startIndex, offsetBy: before.count))
            }
            check("explicit confirmation inserts between unchanged host text (\(right))", host == before + "gracias" + after)
            check("confirmation is single-use (\(right))", fixture.confirm(preview, choice: .literal, target: target) == nil)
        }

        let oldPreview = ready()
        let newPreview = ready()
        check("preview from a prior session rejects even identical text",
              oldPreview != newPreview && fixture.confirm(oldPreview, choice: .literal, target: normal) == nil)
        let beforeAdditionalKey = ready()
        check("additional key invalidates preview", fixture.ownKey("a")
              && fixture.confirm(beforeAdditionalKey, choice: .literal, target: normal) == nil)

        for reason in CompositionFixture.Invalidation.allCases {
            let preview = ready()
            fixture.invalidate(reason)
            check("invalidation removes pending word and confirmation (\(reason))",
                  fixture.preview(allowedCorrections: []) == nil && !fixture.ownKey("a")
                   && fixture.confirm(preview, choice: .literal, target: normal) == nil)
        }

        let wrongDocument = CompositionFixture.Target(document: UUID(), revision: 4)
        let movedCursor = CompositionFixture.Target(document: document, revision: 5)
        let unprovenTarget = CompositionFixture.Target(document: document, revision: nil)
        var selected = normal; selected.selection = .present
        var unknownSelection = normal; unknownSelection.selection = .unknown
        var secure = normal; secure.secure = true
        var unknownTraits = normal; unknownTraits.secure = nil
        var urlOrEmail = normal; urlOrEmail.ordinary = false
        var lostFocus = normal; lostFocus.focused = false
        for (name, target) in [
            ("other document", wrongDocument), ("cursor in same document", movedCursor),
            ("unknown target revision", unprovenTarget), ("active selection", selected),
            ("unknown selection", unknownSelection), ("secure host", secure),
            ("unknown secure trait", unknownTraits), ("URL/email host", urlOrEmail), ("lost focus", lostFocus)
        ] {
            let preview = ready()
            check("no insert for \(name)", fixture.confirm(preview, choice: .literal, target: target) == nil)
            if !target.eligible {
                check("cannot start in \(name)", !fixture.begin(explicit: true, target: target))
            }
        }

        _ = ready()
        let ambiguous = fixture.preview(allowedCorrections: ["gracias", "gráficas"])!
        check("ambiguous correction allows only literal", ambiguous.correction == nil
              && fixture.confirm(ambiguous, choice: .literal, target: normal)?.text == "gracais")
        _ = ready()
        let invalid = fixture.preview(allowedCorrections: ["gracias\n"])!
        check("bounded legal correction is required", invalid.correction == nil
              && fixture.confirm(invalid, choice: .correction, target: normal) == nil)

        let decomposed = "e\u{0301}"
        let limit = String(repeating: decomposed, count: 32)
        check("Unicode limit counts graphemes, not scalars or bytes",
              fixture.begin(explicit: true, target: normal) && enter(limit)
              && !fixture.ownKey("a") && fixture.preview(allowedCorrections: [])?.literal.utf8.count == 96)
        let pathological = Character("a" + String(repeating: "\u{0301}", count: 130))
        check("byte cap protects a single unusually long grapheme",
              fixture.begin(explicit: true, target: normal) && !fixture.ownKey(pathological))
        check("non-word keys do not enter the local buffer", !fixture.ownKey("🙂") && !fixture.ownKey("\n"))

        print("Transient precomposition fixture: \(checks - failures)/\(checks) passed; \(failures) failed")
        if failures != 0 { exit(1) }
    }
}
