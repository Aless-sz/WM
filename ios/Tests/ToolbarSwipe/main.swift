import Foundation

var total = 0
var failures = 0
func check(_ name: String, _ condition: Bool) {
    total += 1
    if condition { print("PASS: \(name)") }
    else { failures += 1; print("FAIL: \(name)") }
}

var tap = WMToolbarSwipePolicy()
check("movement at slop stays a tap", tap.move(dx: 8, dy: 8) == .waiting)
var down = WMToolbarSwipePolicy()
check("downward tie may acquire intent", down.move(dx: -9, dy: 9) == .downward)
check("48 points does not yet execute", down.move(dx: 0, dy: 48) == .downward)
check("past 48 points executes", down.move(dx: 0, dy: 49) == .fired)
check("fired intent is terminal", down.move(dx: 0, dy: 0) == .fired)
var lateral = WMToolbarSwipePolicy()
check("sideways first gives up and does not reacquire",
      lateral.move(dx: 9, dy: 7) == .rejected && lateral.move(dx: 0, dy: 100) == .rejected)
var upward = WMToolbarSwipePolicy()
check("upward first gives up", upward.move(dx: 0, dy: -9) == .rejected)
var cancelled = WMToolbarSwipePolicy()
_ = cancelled.move(dx: 0, dy: 12)
cancelled.cancel()
check("cancelled drag cannot execute", cancelled.move(dx: 0, dy: 80) == .rejected)
var invalid = WMToolbarSwipePolicy()
check("non-finite movement rejects", invalid.move(dx: .nan, dy: 50) == .rejected)
var jumping = WMToolbarSwipePolicy()
check("direct valid jump can fire", jumping.move(dx: 4, dy: 60) == .fired)
check("existing opt-out migrates without enabling",
      WMToolbarSwipeAction.restore(nil, legacyHide: false) == .off)
check("existing opt-in and explicit preference migrate predictably",
      WMToolbarSwipeAction.restore("invalid", legacyHide: true) == .hide
      && WMToolbarSwipeAction.restore("toolbox", legacyHide: false) == .toolbox)
check("settings and emoji do not accept an action",
      WMToolbarSwipeAction.allCases.allSatisfy { !$0.accepts(ordinarySurface: false) })
check("permitted action cycle includes off",
      WMToolbarSwipeAction.hide.next == .toolbox && WMToolbarSwipeAction.toolbox.next == .off
      && WMToolbarSwipeAction.off.next == .hide && !WMToolbarSwipeAction.off.accepts(ordinarySurface: true))
var toolbox = WMToolboxOrder()
check("tool drop moves only visible tool slots",
      toolbox.drop(.emoji, onto: .symbols, expecting: [.emoji, .cursor, .symbols])
      && toolbox.items == [.cursor, .calculator, .symbols, .emoji])
let beforeDrop = toolbox.items
check("tool drop rejects stale or invisible targets",
      !toolbox.drop(.emoji, onto: .symbols, expecting: [.emoji, .cursor, .symbols])
      && !toolbox.drop(.emoji, onto: .calculator, expecting: [.cursor, .symbols, .emoji])
      && toolbox.items == beforeDrop)
check("tool drop onto the same position does not save",
      !toolbox.drop(.emoji, onto: .emoji, expecting: toolbox.items) && toolbox.items == beforeDrop)
print("Toolbar swipe: \(total - failures)/\(total) passed; \(failures) failed")
if failures > 0 { exit(1) }
