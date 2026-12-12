import Foundation

var total = 0, failures = 0
func check(_ condition: Bool, _ label: String) {
    total += 1
    if !condition { failures += 1 }
    print("\(condition ? "PASS" : "FAIL"): \(label)")
}
let order = WMToolboxOrder(stored: ["cursor", "symbols", "emoji", "calculator"])
let folder = WMToolboxFolder(stored: ["emoji", "cursor"])
check(folder.stored == ["emoji", "cursor"], "folder preserves member order")
check(folder.cells(visible: order.items, ordinaryField: true)
      == [.folder([.emoji, .cursor]), .tool(.symbols), .tool(.calculator)], "group lives in earliest member slot")
check(order.stored == ["cursor", "symbols", "emoji", "calculator"], "flat order remains independent")
check(folder.cells(visible: order.visible(ordinaryField: false), ordinaryField: false)
      == [.tool(.symbols)], "private field exposes no folder or inaccessible member")
let mixed = WMToolboxFolder(stored: ["symbols", "cursor"])
check(mixed.cells(visible: [.symbols], ordinaryField: false) == [.tool(.symbols)],
      "hidden members never hide the allowed Symbols tool")
check(mixed.cells(visible: [.symbols], ordinaryField: true) == [.tool(.symbols)],
      "folder with one visible member collapses to that tool")
check(WMToolboxFolder(stored: ["cursor", "not-a-tool"]).members.isEmpty
      && WMToolboxFolder(stored: ["cursor", "cursor"]).members.isEmpty,
      "unknown and duplicate stored keys fail closed")
check(WMToolboxFolder(stored: ["emoji"]).members.isEmpty
      && WMToolboxFolder(stored: Array(repeating: "emoji", count: 5)).members.isEmpty,
      "min and max membership are enforced")
check(WMToolboxFolder().cells(visible: order.items, ordinaryField: true) == order.items.map { .tool($0) },
      "default and dissolved folders preserve legacy layout")
print("Toolbox folder: \(total - failures)/\(total) passed; \(failures) failed")
if failures != 0 { exit(1) }
