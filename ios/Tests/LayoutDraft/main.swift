import Foundation

let synthetic = """
{"format":"wmkeyboard-layout","version":1,"layout":{"id":"asset_es_latam","version":2,"layers":{"letters":{"rows":[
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
    let number = WMDraftSymbols.Address(layer: .numbers, row: 0, column: 0)
    let symbol = WMDraftSymbols.Address(layer: .symbols, row: 0, column: 0)
    let special = WMDraftSymbols.Address(layer: .special, row: 0, column: 0)
    var layerDraft = WMDraftSymbols()
    try layerDraft.setAlternates(["ñ"], at: number, expecting: layerDraft.revision)
    try layerDraft.setAlternates([], at: symbol, expecting: layerDraft.revision)
    try layerDraft.setAlternates(["é"], at: special, expecting: layerDraft.revision)
    let savedID = try library.save(draft, symbols: layerDraft, replacing: nil)
    let duplicateID = try library.save(draft, symbols: layerDraft, replacing: nil)
    try store.store(library, original: baseline)
    let loaded = try store.load(original: baseline)
    check("disk roundtrip preserves separate saved and duplicated drafts", loaded == library && savedID != duplicateID)
    let layersOnDisk = try WMDraftSymbols.restore(loaded.entries[0].symbols!)
    check("one saved draft reopens all three layers including an explicitly empty hold",
          layersOnDisk.key(at: number)?.holds == ["ñ"]
          && layersOnDisk.key(at: symbol)?.holds == []
          && layersOnDisk.key(at: special)?.holds == ["é"]
          && layersOnDisk.revision != layerDraft.revision)
    layerDraft.reset(.numbers)
    check("unsaved layer changes do not affect the copied or saved draft",
          loaded.entries[0].symbols == loaded.entries[1].symbols && loaded.entries[0].symbols != layerDraft.archive)
    let differentBytes = try WMDraftLayout(asset: sample + Data([32]))
    check("base identity preserves format and layout versions plus exact asset bytes",
          baseline.base.formatVersion == 1 && baseline.base.layoutVersion == 2
          && baseline.base.layoutID == "asset_es_latam" && baseline.base.bytes == sample)
    check("a structurally identical but byte-different base cannot open or overwrite a saved archive",
          rejected { _ = try store.load(original: differentBytes) }
          && rejected { try store.store(loaded, original: differentBytes) })
    check("a different nested asset version is rejected",
          rejected { _ = try WMDraftLayout(asset: Data(synthetic.replacingOccurrences(
            of: "\"version\":2", with: "\"version\":3").utf8)) })
    var removable = loaded
    try removable.remove(savedID)
    check("admin removal removes only the selected draft",
          removable.entries.map(\.id) == [duplicateID] && rejected { try removable.remove(savedID) })

    let newBytes = try Data(contentsOf: store.file)
    let modernObject = try JSONSerialization.jsonObject(with: newBytes) as! [String: Any]
    var v2 = modernObject
    v2["version"] = 2
    v2.removeValue(forKey: "symbolBase")
    v2["entries"] = (v2["entries"] as! [[String: Any]]).map { entry -> [String: Any] in
        var lettersOnly = entry
        lettersOnly.removeValue(forKey: "symbols")
        return lettersOnly
    }
    let v2Bytes = try JSONSerialization.data(withJSONObject: v2)
    try v2Bytes.write(to: store.file)
    let compatible = try store.load(original: baseline)
    let v2Readback = try Data(contentsOf: store.file)
    check("v2 opens in memory without writing and supplies untouched default symbol layers",
          compatible.entries.map(\.id) == loaded.entries.map(\.id)
          && compatible.entries.map(\.snapshot) == loaded.entries.map(\.snapshot)
          && compatible.entries.allSatisfy { $0.symbols == .empty }
          && v2Readback == v2Bytes)
    try store.store(compatible, original: baseline)
    let explicitBytes = try Data(contentsOf: store.file)
    let explicitV3 = try JSONSerialization.jsonObject(with: explicitBytes) as! [String: Any]
    check("the next explicit v2 save writes format v3", explicitV3["version"] as? Int == 3)

    func corruptV3(_ mutation: (inout [String: Any]) -> Void) throws -> Data {
        var payload = modernObject
        mutation(&payload)
        return try JSONSerialization.data(withJSONObject: payload)
    }
    let changedIdentity = try corruptV3 {
        var generated = $0["symbolBase"] as! [String: Any]
        generated["revision"] = 999
        $0["symbolBase"] = generated
    }
    try changedIdentity.write(to: store.file)
    let wrongBaseRejected = rejected { _ = try store.load(original: baseline) }
    let wrongBaseWriteRejected = rejected { try store.store(compatible, original: baseline) }
    let untouchedBase = try Data(contentsOf: store.file)
    check("changed base identity fails closed without overwriting its bytes",
          wrongBaseRejected && wrongBaseWriteRejected && untouchedBase == changedIdentity)

    let missingLayers = try corruptV3 {
        var entries = $0["entries"] as! [[String: Any]]
        entries[0].removeValue(forKey: "symbols")
        $0["entries"] = entries
    }
    check("v3 cannot silently discard missing symbol amendments",
          rejected { _ = try WMLayoutDraftLibrary.decode(missingLayers, original: baseline) })

    let disguisedV2 = try corruptV3 { $0["version"] = 2 }
    check("v2 discriminator cannot hide v3 layer data",
          rejected { _ = try WMLayoutDraftLibrary.decode(disguisedV2, original: baseline) })

    // Simulate the exact old application payload with no base manifest.
    var legacyObject = v2
    legacyObject["version"] = 1
    legacyObject.removeValue(forKey: "base")
    let legacyBytes = try JSONSerialization.data(withJSONObject: legacyObject, options: [.prettyPrinted, .sortedKeys])
    try legacyBytes.write(to: store.file)
    var foundLegacy = false
    do { _ = try store.load(original: baseline) }
    catch WMLayoutDraftLibrary.Issue.legacy { foundLegacy = true }
    let oldBytes = try Data(contentsOf: store.file)
    check("v1 is detected without any automatic rewrite",
          foundLegacy && oldBytes == legacyBytes && rejected { try store.store(loaded, original: baseline) })
    let migrated = try store.recoverLegacy(original: baseline)
    let preserved = try Data(contentsOf: store.recoveryFile)
    let migrationReadback = try store.load(original: baseline)
    check("explicit v1 recovery preserves exact old bytes and migrates validated drafts",
          preserved == legacyBytes && migrated == compatible && migrationReadback == compatible)
    try legacyBytes.write(to: store.file)
    check("an existing recovery file prevents a second recovery",
          rejected { _ = try store.recoverLegacy(original: baseline) })
    let preservedAgain = try Data(contentsOf: store.recoveryFile)
    check("a refused recovery does not overwrite its backup", preservedAgain == legacyBytes)
    try newBytes.write(to: store.file)

    let restored = try baseline.restoring(loaded.entries[0].snapshot)
    check("restore reproduces the edited geometry and alternatives with a fresh revision",
          restored.archive == draft.archive && restored.revision != draft.revision)
    var changed = restored
    try changed.setGeometry(height: 51, spacing: 2, expecting: changed.revision)
    _ = try library.save(changed, symbols: layerDraft, replacing: savedID)
    check("saving to one draft does not change the duplicate's letters or layers",
          library.entries[0].snapshot == changed.archive && library.entries[1].snapshot == draft.archive
          && library.entries[0].symbols == layerDraft.archive && library.entries[1].symbols == layersOnDisk.archive)
    let beforeFull = library.entries.count
    for _ in beforeFull..<WMLayoutDraftLibrary.limit { _ = try library.save(draft, symbols: layerDraft, replacing: nil) }
    check("full library fails without evicting a saved draft",
          rejected { _ = try library.save(draft, symbols: layerDraft, replacing: nil) } && library.entries.count == WMLayoutDraftLibrary.limit)
    var badRows = restored.archive.rows
    badRows[0][0] = badRows[1][0]
    let bad = WMDraftLayout.Archived(rows: badRows, keyHeight: restored.keyHeight, spacing: restored.spacing)
    check("archive cannot introduce duplicate keys", rejected { _ = try baseline.restoring(bad) })
    badRows = baseline.archive.rows
    badRows[0][0] = .init(id: q, widthTicks: Int.max, alternatives: [])
    let overflowing = WMDraftLayout.Archived(rows: badRows, keyHeight: 44, spacing: 4)
    check("untrusted widths are rejected before the row sum", rejected { _ = try baseline.restoring(overflowing) })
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

    let badHome = temp.appendingPathComponent("unreadable")
    try FileManager.default.createDirectory(at: badHome, withIntermediateDirectories: true)
    let badStore = WMLayoutDraftStore(directory: badHome)
    try broken.write(to: badStore.file)
    check("write refuses to replace a corrupt archive", rejected { try badStore.store(loaded, original: baseline) })
    let recovered = try badStore.recoverIncompatible(original: baseline)
    let badPreserved = try Data(contentsOf: badStore.recoveryFile)
    check("explicit fresh recovery preserves corrupt bytes and leaves an empty compatible draft library",
          badPreserved == broken && recovered.entries.isEmpty
          && !FileManager.default.fileExists(atPath: badStore.file.path))
    try badStore.store(recovered, original: baseline)
    check("recovery never quarantines a compatible archive", rejected { _ = try badStore.recoverIncompatible(original: baseline) })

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
