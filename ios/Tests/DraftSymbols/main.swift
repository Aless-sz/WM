import Foundation

var total = 0
var failed = 0
func check(_ name: String, _ condition: @autoclosure () -> Bool) {
    total += 1
    if condition() { print("PASS: \(name)") }
    else { failed += 1; print("FAIL: \(name)") }
}

var draft = WMDraftSymbols()
let leading = WMDraftSymbols.Address(layer: .numbers, row: 0, column: 0)
let firstSymbol = WMDraftSymbols.Address(layer: .symbols, row: 0, column: 0)
check("numbers preserve pinned labels and alternate characters",
      draft.rows(for: .numbers) == [WMKeyboardLanguage.digitRow]
      && draft.key(at: leading)?.holds == ["!", "¹", "₁"])
check("primary page preserves hidden filler holds",
      draft.rows(for: .symbols) == WMKeyboardLanguage.esLatam.symbolGrid(extended: false, numberRow: false)
      && draft.key(at: firstSymbol)?.holds.first == "=")
check("extended page follows the Android-derived LatAm rows, including euro and arrows",
      draft.rows(for: .special) == WMKeyboardLanguage.esLatam.symbolGrid(extended: true, numberRow: false)
      && draft.rows(for: .special).flatMap { $0 }.contains { $0.title == "€" }
      && draft.rows(for: .special).joined().contains { $0.title == "←" || $0.holds.contains("←") })
let before = draft.revision
try! draft.setAlternates(["ñ", "e\u{0301}"], at: leading, expecting: before)
check("only the selected layer is edited and graphemes are normalized",
      draft.key(at: leading)?.holds == ["ñ", "é"]
      && draft.key(at: leading)?.holds.last?.utf8.count == 2
      && draft.key(at: firstSymbol)?.holds.first == "=")
let edited = draft.revision
check("rejects stale edits without mutation",
      (try? draft.setAlternates([], at: leading, expecting: before)) == nil && draft.revision == edited)
let invalid = WMDraftSymbols.Address(layer: .numbers, row: 1, column: 0)
check("rejects invalid addresses and malformed or duplicate alternates",
      (try? draft.setAlternates(["@"], at: invalid, expecting: edited)) == nil
      && [[" "], ["x\n"], ["é", "e\u{0301}"], ["1"], ["ab"], Array(repeating: "a", count: 13)].allSatisfy {
          (try? draft.setAlternates($0, at: leading, expecting: edited)) == nil
      } && draft.revision == edited)
draft.reset(.numbers)
check("restore returns the original without changing another layer",
      draft.key(at: leading)?.holds == ["!", "¹", "₁"]
      && draft.key(at: firstSymbol)?.holds.first == "="
      && draft.revision != edited)
let amendment = WMDraftSymbols.Archived.Cell(address: leading, alternates: [])
let recorded = WMDraftSymbols.Archived(cells: [amendment])
let restored = try! WMDraftSymbols.restore(recorded)
check("empty amendments survive and remain distinct from the default",
      restored.archive == recorded && restored.key(at: leading)?.holds == [])
let malformed: [WMDraftSymbols.Archived] = [
    .init(cells: [amendment, amendment]),
    .init(cells: [.init(address: invalid, alternates: [])]),
    .init(cells: [.init(address: leading, alternates: ["e\u{0301}"])]),
    .init(cells: [.init(address: leading, alternates: ["x", "x"])]),
    .init(cells: [.init(address: leading, alternates: ["!","¹","₁"])])
]
check("archive rejects duplicate addresses, invalid or noncanonical alternates and redundant originals",
      malformed.allSatisfy { (try? WMDraftSymbols.restore($0)) == nil })
check("base manifest pins layer order, original row and exact UTF-8",
      WMDraftSymbols.baseIdentity.pages.map(\.layer) == [.numbers, .symbols, .special]
      && WMDraftSymbols.baseIdentity.pages.first?.rows.first?.first?.title == Data("1".utf8)
      && WMDraftSymbols.baseIdentity.pages.first?.rows.first?.first?.holds == ["!", "¹", "₁"].map { Data($0.utf8) })
var ordered = WMDraftSymbols()
let orderStart = ordered.revision
check("only in-bounds alternate movement is offered",
      !ordered.canMoveAlternate(at: leading, index: 0, direction: .up)
      && ordered.canMoveAlternate(at: leading, index: 0, direction: .down)
      && !ordered.canMoveAlternate(at: leading, index: Int.max, direction: .down)
      && !ordered.canMoveAlternate(at: invalid, index: 0, direction: .down))
check("out-of-bounds move does not mutate the archive or revision",
      (try? ordered.moveAlternate(at: leading, index: Int.min, direction: .up, expecting: orderStart)) == nil
      && ordered.revision == orderStart && ordered.archive == .empty)
try! ordered.moveAlternate(at: leading, index: 1, direction: .up, expecting: orderStart)
check("movement changes the first hint and survives a v3 Codable round trip",
      ordered.key(at: leading)?.holds == ["¹", "!", "₁"]
      && (try? JSONDecoder().decode(WMDraftSymbols.Archived.self,
                                    from: JSONEncoder().encode(ordered.archive))) == ordered.archive
      && (try? WMDraftSymbols.restore(ordered.archive))?.key(at: leading)?.holds == ["¹", "!", "₁"]
      && ordered.key(at: firstSymbol)?.holds.first == "=")
let orderEdited = ordered.revision
check("stale reorder does not target the key from a new revision",
      (try? ordered.moveAlternate(at: leading, index: 0, direction: .down, expecting: orderStart)) == nil
      && ordered.revision == orderEdited && ordered.key(at: leading)?.holds.first == "¹")
check("popup grid stays row-major with a partial final row",
      ordered.alternatePreview(at: leading, columns: 2) == [["¹", "!"], ["₁"]]
      && ordered.alternatePreview(at: leading) == [["¹", "!", "₁"]]
      && ordered.alternatePreview(at: leading, columns: 1) == [["¹"], ["!"], ["₁"]])
check("preview rejects invalid addresses or unsupported columns without mutating",
      ordered.alternatePreview(at: leading, columns: Int.max) == nil
      && ordered.alternatePreview(at: leading, columns: -1) == nil
      && ordered.alternatePreview(at: invalid) == nil && ordered.revision == orderEdited
      && restored.alternatePreview(at: leading) == [])
try! ordered.moveAlternate(at: leading, index: 0, direction: .down, expecting: orderEdited)
check("returning to source order drops the redundant customization",
      ordered.archive == .empty && ordered.key(at: leading)?.holds == ["!", "¹", "₁"])
print("Draft symbol layers: \(total - failed)/\(total) passed; \(failed) failed")
if failed > 0 { exit(1) }
