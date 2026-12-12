import Foundation

var total = 0
var failed = 0
func check(_ name: String, _ condition: Bool) {
    total += 1
    if !condition { failed += 1 }
    print("\(condition ? "PASS" : "FAIL"): \(name)")
}
typealias C = WMVisualRGBAComposition
typealias V = WMVisualPresetCodeV2
let red = WMThemeRGB(red: 255, green: 0, blue: 0)
let blue = WMThemeRGB(red: 0, green: 0, blue: 255)
let green = WMThemeRGB(red: 0, green: 255, blue: 0)
let purple = WMThemeRGB(red: 128, green: 0, blue: 127)
let midGray = WMThemeRGB(red: 128, green: 128, blue: 128)
let zero = V.RGBA(red: 255, green: 100, blue: 0, alpha: 0)
let halfRed = V.RGBA(red: 255, green: 0, blue: 0, alpha: 128)
let opaque = V.RGBA(red: 0, green: 0, blue: 255, alpha: 255)
check("alpha zero preserves backdrop", C.composite(zero, over: blue) == blue)
check("alpha 255 preserves source", C.composite(opaque, over: red) == blue)
check("encoded sRGB source-over has deterministic rounding", C.composite(halfRed, over: blue) == purple)
check("WCAG endpoints and same-color contrast", abs(C.contrast(C.black, C.white) - 21) < 1e-10
      && C.contrast(red, red) == 1)
check("WCAG midgray contrast is gamma-correct", abs(C.contrast(midGray, C.white) - 3.9494396480491156) < 1e-10)
check("black and white text chosen on the final opaque fill", C.readable(C.white).ink == C.black
      && C.readable(C.black).ink == C.white && C.readable(midGray).ink == C.black)
let defaults = Dictionary(uniqueKeysWithValues: V.ColorRole.allCases.map { ($0, green) })
let preset = V(family: .allBlack, colors: [.board: halfRed, .letters: zero, .toolbar: opaque], radii: [:])!
let example = C.resolve(preset, defaults: defaults, matte: blue)
check("board over matte, transparent role over board, opaque role unchanged", example?[.board]?.fill == purple
      && example?[.letters]?.fill == purple && example?[.toolbar]?.fill == blue)
check("all eight resolved surfaces; absent role inherits, not transparent", example?.count == 8
      && example?[.suggestions]?.fill == green && example?[.alternates]?.fill == green)
check("contrast follows composed fill, not transparent source", example?[.letters] == C.readable(purple))
check("incomplete reference palette rejected", C.resolve(preset, defaults: [.board: red], matte: blue) == nil)
print("RGBA preview: \(total - failed)/\(total) passed; \(failed) failed")
if failed > 0 { exit(1) }
