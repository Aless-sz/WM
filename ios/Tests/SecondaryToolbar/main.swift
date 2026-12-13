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
check(model.toolboxItems(toolbox.items, ordinaryField: true, rowVisible: true) == toolbox.items
      && model.primaryItems(primary.active, ordinaryField: true, rowVisible: true) == primary.active,
      "first-run toolbar and toolbox retain their existing order")
model.isEnabled = true
check(model.shown(ordinaryField: true, typingSurface: true)
      && !model.shown(ordinaryField: false, typingSurface: true)
      && !model.shown(ordinaryField: true, typingSurface: false),
      "only an ordinary typing surface can render the opted-in row")
check(model.toolboxItems(toolbox.items, ordinaryField: true, rowVisible: true) == [.cursor, .emoji]
      && model.primaryItems(primary.active, ordinaryField: true, rowVisible: true) == [.emoji, .cursor],
      "an active pin has no duplicate on either existing surface")
check(model.toolboxItems(toolbox.visible(ordinaryField: false), ordinaryField: false, rowVisible: true) == [.symbols]
      && model.primaryItems(primary.active, ordinaryField: false, rowVisible: true) == primary.active,
      "other fields keep their legacy filters and do not lose Symbols to a hidden row")
let folder = WMToolboxFolder(stored: ["symbols", "emoji"])
check(folder.cells(visible: model.toolboxItems(toolbox.items, ordinaryField: true, rowVisible: true), ordinaryField: true)
      == [.tool(.cursor), .tool(.emoji)], "temporarily pinning one member does not erase its folder")
// Opening the toolbox/settings panel is a visibility change, not an opt-out.
let beforePresentation = model.stored
let visibleWhileTyping = model.shown(ordinaryField: true, typingSurface: true)
let visibleInToolbox = model.shown(ordinaryField: true, typingSurface: false)
let fromPanel = model.toolboxItems(toolbox.visible(ordinaryField: true), ordinaryField: true,
                                  rowVisible: visibleInToolbox)
check(visibleWhileTyping && !visibleInToolbox && fromPanel == toolbox.items,
      "opening the toolbox restores pinned tools without an opt-out")
check(folder.cells(visible: fromPanel, ordinaryField: true)
      == [.folder([.symbols, .emoji]), .tool(.cursor), .tool(.calculator)],
      "the hidden row restores the folder and its position based on the saved order")
check(model.primaryItems(primary.active, ordinaryField: true, rowVisible: visibleInToolbox)
      == primary.active, "a temporarily absent row reserves no primary controls")
check(model.toolboxItems(toolbox.visible(ordinaryField: false), ordinaryField: false, rowVisible: false)
      == [.symbols], "fallback never exposes filtered tools in a nonordinary field")
check(model.toolboxItems([.cursor], ordinaryField: true, rowVisible: false) == [.cursor],
      "fallback never adds items not supplied by the caller")
check(Set(model.toolboxItems(toolbox.items, ordinaryField: true, rowVisible: visibleWhileTyping))
      .isDisjoint(with: Set(model.items))
      && model.stored == beforePresentation && toolbox.stored == ["symbols", "cursor", "emoji", "calculator"],
      "returning to typing suppresses duplicates without changing either stored order")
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
check(model.toolboxItems(toolbox.items, ordinaryField: true, rowVisible: true) == toolbox.items
      && folder.cells(visible: model.toolboxItems(toolbox.items, ordinaryField: true, rowVisible: true), ordinaryField: true)
         == [.folder([.symbols, .emoji]), .tool(.cursor), .tool(.calculator)]
      && model.primaryItems(primary.active, ordinaryField: true, rowVisible: true) == primary.active
      && WMSecondaryToolbar(stored: model.stored).items == model.items,
      "turning off returns tools without mutating order, folder, or draft pins")
let empty = WMSecondaryToolbar(stored: ["on"])
check(empty.shown(ordinaryField: true, typingSurface: true) && empty.items.isEmpty
      && empty.toolboxItems(toolbox.items, ordinaryField: true, rowVisible: true) == toolbox.items,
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
