import Foundation

let synthetic = """
{"format":"wmkeyboard-layout","version":1,"layout":{"id":"asset_es_latam","layers":{"letters":{"rows":[
[{"label":"q"},{"label":"w","longPress":["ŵ"]},{"label":"e"}],
[{"label":"a"},{"label":"b"}],
[{"label":"⇧","action":{"type":"shift"},"width":1.5},{"label":"z"},{"label":"⌫","action":{"type":"delete"},"width":1.5}],
[{"label":"?123","action":{"type":"symbols"},"width":1.5},{"label":"🌐","action":{"type":"language_switch"}},{"label":" ","action":{"type":"space"},"width":4},{"label":"⏎","action":{"type":"enter"},"width":1.5}]
]}}}}
"""
let sample = Data(synthetic.utf8)
var failures = 0
var total = 0
func check(_ name: String, _ ok: @autoclosure () -> Bool) {
    total += 1
    if ok() { print("PASS: \(name)") }
    else { failures += 1; print("FAIL: \(name)") }
}
func rejected(_ action: () throws -> Void) -> Bool {
    do { try action(); return false } catch { return true }
}

do {
    let baseline = try WMDraftLayout(asset: sample)
    var draft = baseline
    let q = baseline.rows[0][0].id
    let w = baseline.rows[0][1].id
    let space = baseline.rows[3].first(where: { $0.action == .space })!.id
    let oldRevision = draft.revision
    try draft.move(q, beforeSlot: .init(row: 0, column: 3), expecting: oldRevision)
    check("drag slot to end of same row shifts index after removal", draft.rows[0].map(\.label) == ["w", "e", "q"])
    check("draft copy remains independent of original", baseline.rows[0].map(\.label) == ["q", "w", "e"])
    check("accepted edits preserve stable key identity", draft.rows[0][0].id == w && draft.rows[0][2].id == q)
    let beforeStale = draft
    check("a stale action never moves the new occupant", rejected { try draft.move(w, beforeSlot: .init(row: 1, column: 0), expecting: oldRevision) } && draft == beforeStale)
    check("a system key cannot move or resize",
          rejected { try draft.move(space, beforeSlot: .init(row: 1, column: 0), expecting: draft.revision) }
          && rejected { try draft.setWidth(4, for: space, expecting: draft.revision) } && draft == beforeStale)
    let down = draft.slot(for: q, moving: .down)!
    try draft.move(q, beforeSlot: down, expecting: draft.revision)
    check("down moves to the last slot of a shorter row", draft.rows[1].map(\.label) == ["a", "b", "q"])
    check("moves neither lose nor duplicate keys", Set(draft.rows.flatMap { $0.map(\.id) }) == Set(baseline.rows.flatMap { $0.map(\.id) }))
    try draft.setWidth(5, for: q, expecting: draft.revision)
    try draft.setGeometry(height: 48, spacing: 6, expecting: draft.revision)
    check("width, height and spacing are editable, bounded draft geometry", draft.key(q)?.widthTicks == 5 && draft.keyHeight == 48 && draft.spacing == 6)
    var unchanged = draft
    try draft.setGeometry(height: 48, spacing: 6, expecting: draft.revision)
    check("no-op leaves revision and state untouched", draft == unchanged)
    check("out-of-bounds width and geometry cause no partial mutation",
          rejected { try draft.setWidth(7, for: q, expecting: draft.revision) }
          && rejected { try draft.setGeometry(height: 400, spacing: 0, expecting: draft.revision) } && draft == unchanged)
    try draft.setAlternatives(["a\u{0301}", "à"], for: q, expecting: draft.revision)
    check("alternatives normalize to NFC", draft.key(q)?.alternatives.first?.utf8.count == 2)
    unchanged = draft
    check("duplicates, controls and overlong alternative lists fail without mutation",
          rejected { try draft.setAlternatives(["á", "a\u{0301}"], for: q, expecting: draft.revision) }
          && rejected { try draft.setAlternatives(["﷽\n"], for: q, expecting: draft.revision) }
          && rejected { try draft.setAlternatives(Array(repeating: "a", count: 13), for: q, expecting: draft.revision) }
          && draft == unchanged)
    for id in draft.rows[0].map(\.id).dropLast() {
        try draft.move(id, beforeSlot: .init(row: 1, column: 0), expecting: draft.revision)
    }
    unchanged = draft
    check("moving the last key out of a row is rejected atomically",
          rejected { try draft.move(draft.rows[0][0].id, beforeSlot: .init(row: 1, column: 0), expecting: draft.revision) }
          && draft == unchanged)
    check("incompatible assets and missing required actions are rejected",
          rejected { _ = try WMDraftLayout(asset: Data(synthetic.replacingOccurrences(of: "\"type\":\"enter\"", with: "\"type\":\"shift\"").utf8)) }
          && rejected { _ = try WMDraftLayout(asset: Data(count: WMDraftLayout.maxAssetBytes + 1)) })
    let frames = Dictionary(uniqueKeysWithValues: baseline.rows[0].enumerated().map { index, key in
        (key.id, CGRect(x: index * 30, y: 0, width: 28, height: 44))
    })
    check("draft preview drop resolves first, middle and final gap",
          baseline.dropSlot(at: CGPoint(x: 3, y: 24), frames: frames) == .init(row: 0, column: 0)
          && baseline.dropSlot(at: CGPoint(x: 30, y: 24), frames: frames) == .init(row: 0, column: 1)
          && baseline.dropSlot(at: CGPoint(x: 86, y: 24), frames: frames) == .init(row: 0, column: 3))
    check("draft preview refuses incomplete or outside geometry",
          baseline.dropSlot(at: CGPoint(x: 3, y: 24), frames: [:]) == nil
          && baseline.dropSlot(at: CGPoint(x: 12, y: 60), frames: frames) == nil)

    let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: temp) }
    let store = WMLayoutDraftStore(directory: temp)
    var library = try store.load(original: baseline)
    check("missing library is an empty library", library.entries.isEmpty)
    let savedID = try library.save(draft, replacing: nil)
    let duplicateID = try library.save(draft, replacing: nil)
    try store.store(library, original: baseline)
    let loaded = try store.load(original: baseline)
    check("disk roundtrip preserves separate saved and duplicated drafts", loaded == library && savedID != duplicateID)
    let restored = try baseline.restoring(loaded.entries[0].snapshot)
    check("restore reproduces the edited geometry and alternatives with a fresh revision",
          restored.archive == draft.archive && restored.revision != draft.revision)
    var changed = restored
    try changed.setGeometry(height: 51, spacing: 2, expecting: changed.revision)
    _ = try library.save(changed, replacing: savedID)
    check("saving to one draft does not change the duplicated snapshot",
          library.entries[0].snapshot == changed.archive && library.entries[1].snapshot == draft.archive)
    let beforeFull = library.entries.count
    for _ in beforeFull..<WMLayoutDraftLibrary.limit { _ = try library.save(draft, replacing: nil) }
    check("full library fails without evicting a saved draft",
          rejected { _ = try library.save(draft, replacing: nil) } && library.entries.count == WMLayoutDraftLibrary.limit)
    var badRows = restored.archive.rows
    badRows[0][0] = badRows[1][0]
    let bad = WMDraftLayout.Archived(rows: badRows, keyHeight: restored.keyHeight, spacing: restored.spacing)
    check("archive cannot introduce duplicate keys", rejected { _ = try baseline.restoring(bad) })
    badRows = baseline.archive.rows
    badRows[3].swapAt(0, 1)
    let reorderedActions = WMDraftLayout.Archived(rows: badRows, keyHeight: 44, spacing: 4)
    check("archive cannot reorder system action keys", rejected { _ = try baseline.restoring(reorderedActions) })
    try Data(repeating: 32, count: WMLayoutDraftLibrary.byteLimit + 1).write(to: store.file)
    check("oversized file fails before decoding", rejected { _ = try store.load(original: baseline) })
    let broken = Data("not-json".utf8)
    try broken.write(to: store.file)
    let readRejected = rejected { _ = try store.load(original: baseline) }
    let diskAfterFailure = try Data(contentsOf: store.file)
    check("failed reads never overwrite an unreadable library", readRejected && diskAfterFailure == broken)

    if CommandLine.arguments.count > 1 {
        let path = CommandLine.arguments[1]
        let real = try WMDraftLayout(asset: Data(contentsOf: URL(fileURLWithPath: path)))
        check("pinned Android Español (LatAm) asset is valid", real.rows.map(\.count) == [10, 10, 9, 6])
    }
} catch {
    check("draft fixtures can be executed: \(error)", false)
}
print("Layout draft: \(total - failures)/\(total) passed; \(failures) failed")
if failures > 0 { exit(1) }
