import Foundation

var total = 0, failures = 0
func check(_ condition: Bool, _ label: String) {
    total += 1
    if !condition { failures += 1 }
    print("\(condition ? "PASS" : "FAIL"): \(label)")
}

let toolbox = WMToolboxOrder(stored: ["symbols", "cursor", "emoji", "calculator"])
let primary = WMToolbarOrder(order: ["symbols", "emoji", "cursor"], enabled: ["symbols", "emoji", "cursor"])
var model = WMSecondaryToolbar()
check(!model.shown(ordinaryField: true, typingSurface: true)
      && model.items == [.calculator, .symbols], "first-run opt-out preserves the supported default tool choices")
check(model.toolboxItems(toolbox.items, ordinaryField: true) == toolbox.items
      && model.primaryItems(primary.active, ordinaryField: true) == primary.active,
      "first-run toolbar and toolbox retain their existing order")
model.isEnabled = true
check(model.shown(ordinaryField: true, typingSurface: true)
      && !model.shown(ordinaryField: false, typingSurface: true)
      && !model.shown(ordinaryField: true, typingSurface: false),
      "only an ordinary typing surface can render the opted-in row")
check(model.toolboxItems(toolbox.items, ordinaryField: true) == [.cursor, .emoji]
      && model.primaryItems(primary.active, ordinaryField: true) == [.emoji, .cursor],
      "an active pin has no duplicate on either existing surface")
check(model.toolboxItems(toolbox.visible(ordinaryField: false), ordinaryField: false) == [.symbols]
      && model.primaryItems(primary.active, ordinaryField: false) == primary.active,
      "other fields keep their legacy filters and do not lose Symbols to a hidden row")
let folder = WMToolboxFolder(stored: ["symbols", "emoji"])
check(folder.cells(visible: model.toolboxItems(toolbox.items, ordinaryField: true), ordinaryField: true)
      == [.tool(.cursor), .tool(.emoji)], "temporarily pinning one member does not erase its folder")
model.toggle(.emoji)
model.move(.emoji, earlier: true)
check(model.items == [.calculator, .emoji, .symbols]
      && model.canMove(.emoji, earlier: true), "add and move preserve local order")
model.move(.calculator, earlier: true)
model.move(.cursor, earlier: false)
check(model.items == [.calculator, .emoji, .symbols], "out-of-bounds and missing tool moves are no-ops")
let restored = WMSecondaryToolbar(stored: model.stored)
check(restored.isEnabled && restored.items == model.items && restored.stored == model.stored,
      "persisted opt-in and order round-trip exactly")
model.isEnabled = false
check(model.toolboxItems(toolbox.items, ordinaryField: true) == toolbox.items
      && folder.cells(visible: model.toolboxItems(toolbox.items, ordinaryField: true), ordinaryField: true)
         == [.folder([.symbols, .emoji]), .tool(.cursor), .tool(.calculator)]
      && model.primaryItems(primary.active, ordinaryField: true) == primary.active
      && WMSecondaryToolbar(stored: model.stored).items == model.items,
      "turning off returns tools without mutating order, folder, or draft pins")
let empty = WMSecondaryToolbar(stored: ["on"])
check(empty.shown(ordinaryField: true, typingSurface: true) && empty.items.isEmpty
      && empty.toolboxItems(toolbox.items, ordinaryField: true) == toolbox.items,
      "deliberately empty enabled row remains configurable without reserving tools")
for invalid: [String] in [[], ["maybe"], ["on", "paste"], ["on", "cursor", "cursor"],
                          ["on", "cursor", "symbols", "calculator", "emoji", "extra"]] {
    let rejected = WMSecondaryToolbar(stored: invalid)
    check(!rejected.isEnabled && rejected.items == WMSecondaryToolbar.defaultItems,
          "malformed preference fails safely: \(invalid)")
}
check(WMSecondaryToolbar.rowHeight == 40, "independent row starts at the existing toolbar height")
print("Secondary toolbar: \(total - failures)/\(total) passed; \(failures) failed")
if failures != 0 { exit(1) }
