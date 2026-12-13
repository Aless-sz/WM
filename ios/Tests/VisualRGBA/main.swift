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
let regularStates = C.resolveStates(preset, defaults: defaults, matte: blue)
check("pressed preview preserves all eight rest values exactly", regularStates?.count == 8
      && V.ColorRole.allCases.allSatisfy { regularStates?[$0]?.rest == example?[$0] })
check("board stays fixed; each interactive role has a pressed sample", regularStates?[.board]?.pressed == nil
      && V.ColorRole.allCases.filter { $0 != .board }.allSatisfy { regularStates?[$0]?.pressed != nil })
let expectedDerivation = WMThemeRGB(red: 160, green: 64, blue: 159)
check("derived letter shade blends toward its label and is reused across keys and active chips",
      regularStates?[.letters]?.pressed == C.readable(expectedDerivation)
      && regularStates?[.modifiers]?.pressed?.fill == expectedDerivation
      && regularStates?[.space]?.pressed?.fill == expectedDerivation
      && regularStates?[.enter]?.pressed?.fill == expectedDerivation
      && regularStates?[.toolbar]?.pressed?.fill == expectedDerivation
      && regularStates?[.suggestions]?.pressed?.fill == expectedDerivation)
let selectedPopup = WMThemeRGB(red: 0, green: 191, blue: 0)
check("selected alternate derives from popup, independently of shared key press",
      regularStates?[.alternates]?.pressed == C.readable(selectedPopup))
let fullyTransparent = C.resolveStates(preset, defaults: defaults, matte: blue, keyPressOverlay: zero)
check("explicit transparent press reveals each idle face, not the board or default press",
      fullyTransparent?[.toolbar]?.pressed == example?[.toolbar]
      && fullyTransparent?[.modifiers]?.pressed == example?[.modifiers]
      && fullyTransparent?[.alternates]?.pressed == regularStates?[.alternates]?.pressed)
let hardPress = C.resolveStates(preset, defaults: defaults, matte: blue, keyPressOverlay: opaque)
check("explicit opaque press replaces key fill and chooses readable ink on final result",
      hardPress?[.letters]?.pressed == C.readable(blue) && hardPress?[.enter]?.pressed?.ink == C.white)
let frostStates = C.resolveStates(preset, defaults: defaults, matte: blue, keyPressOverlay: C.frostPress)
let frostLetters = WMThemeRGB(red: 185, green: 115, blue: 185)
let frostToolbar = WMThemeRGB(red: 115, green: 115, blue: 255)
check("Frost source-over resolves the same opacity over different underlying role faces",
      frostStates?[.letters]?.pressed == C.readable(frostLetters)
      && frostStates?[.toolbar]?.pressed == C.readable(frostToolbar)
      && frostStates?[.board] == regularStates?[.board]
      && frostStates?[.alternates] == regularStates?[.alternates])
let frostDark = C.resolveStates(preset, defaults: defaults, matte: C.black, keyPressOverlay: C.frostPress)
check("reference matte propagates through transparent board and letter to pressed contrast",
      frostDark?[.letters]?.pressed == C.readable(.init(red: 185, green: 115, blue: 115))
      && frostDark?[.letters]?.pressed != frostStates?[.letters]?.pressed)
check("pressed preview requires a complete reference palette", C.resolveStates(preset, defaults: [.board: red], matte: blue) == nil)
check("preview does not extend the wire format",
      preset.code.utf8.count == V.characterCount && V(code: preset.code) == preset)
let backdrops = C.compareBackdrops(preset, defaults: defaults)
let lightBaseline = C.resolveStates(preset, defaults: defaults, matte: C.white)
let darkBaseline = C.resolveStates(preset, defaults: defaults, matte: C.black)
check("backdrop audit covers all eight roles and preserves independent reference results",
      backdrops?.count == 8 && V.ColorRole.allCases.allSatisfy {
          backdrops?[$0]?.light == lightBaseline?[$0] && backdrops?[$0]?.dark == darkBaseline?[$0]
      })
check("matte dependence propagates through explicit alpha zero, but inherited and opaque faces stay fixed",
      backdrops?[.board]?.differs(pressed: false) == true
      && backdrops?[.letters]?.differs(pressed: false) == true
      && backdrops?[.toolbar]?.differs(pressed: false) == false
      && backdrops?[.modifiers]?.differs(pressed: false) == false)
check("board is fixed in both states and has no retained-ink diagnostic",
      backdrops?[.board]?.sample(darkMatte: false, pressed: true) == backdrops?[.board]?.light.rest
      && backdrops?[.board]?.sample(darkMatte: true, pressed: true) == backdrops?[.board]?.dark.rest
      && backdrops?[.board]?.retainedInkRatio(darkMatte: false) == nil)
let whitePress = V.RGBA(red: 255, green: 255, blue: 255, alpha: 255)
let darkDefaults = Dictionary(uniqueKeysWithValues: V.ColorRole.allCases.map { ($0, C.black) })
let noOverrides = V(family: .allBlack, colors: [:], radii: [:])!
let inverted = C.compareBackdrops(noOverrides, defaults: darkDefaults, keyPressOverlay: whitePress)
check("best possible ink never conceals low contrast when idle ink is retained",
      inverted?[.enter]?.light.pressed?.ratio == 21 && inverted?[.enter]?.retainedInkRatio(darkMatte: false) == 1
      && inverted?[.enter]?.dark.pressed?.ink == C.black
      && inverted?[.enter]?.retainedInkRatio(darkMatte: true) == 1)
check("opaque press can eliminate matte dependence within interactive roles",
      C.compareBackdrops(preset, defaults: defaults, keyPressOverlay: whitePress)?[.letters]?.differs(pressed: true) == false)
check("normal text threshold is unrounded; reject below-border and nonfinite values",
      !C.meetsNormalTextReference(4.49999) && C.meetsNormalTextReference(4.5)
      && !C.meetsNormalTextReference(.infinity) && !C.meetsNormalTextReference(.nan))
check("both backgrounds require a complete fixed palette",
      C.compareBackdrops(preset, defaults: [.board: C.white]) == nil)
var themeInks = Dictionary(uniqueKeysWithValues: V.ColorRole.allCases.map { ($0, C.white) })
themeInks[.modifiers] = C.black
themeInks[.alternates] = red
let inkDefaults = Dictionary(uniqueKeysWithValues: V.ColorRole.allCases.map { ($0, green) })
let inkFixture = V(family: .allBlack, colors: [.board: zero, .letters: zero], radii: [:])!
let inkAudit = C.compareBackdrops(inkFixture, defaults: inkDefaults, referenceInks: themeInks)
check("held theme ink exposes contrast loss already at rest",
      inkAudit?[.letters]?.referenceInkRatio(darkMatte: false, pressed: false) == 1
      && inkAudit?[.letters]?.referenceInkRatio(darkMatte: true, pressed: false) == 21
      && inkAudit?[.letters]?.light.rest.ratio == 21)
check("distinct role inks do not fall back to the general label ink",
      inkAudit?[.modifiers]?.referenceInk == C.black
      && inkAudit?[.modifiers]?.referenceInkRatio(darkMatte: false, pressed: false) == C.contrast(C.black, green)
      && inkAudit?[.alternates]?.referenceInk == red)
let lightenedBlack = WMThemeRGB(red: 64, green: 64, blue: 64)
check("Android-inspired press derivation uses fixed reference label ink even when low contrast",
      inkAudit?[.letters]?.light.pressed?.fill == C.white
      && inkAudit?[.letters]?.dark.pressed?.fill == lightenedBlack
      && inkAudit?[.suggestions]?.dark.pressed?.fill == lightenedBlack
      && inkAudit?[.letters]?.referenceInkRatio(darkMatte: false, pressed: true) == 1)
let selectedWithRedInk = WMThemeRGB(red: 64, green: 191, blue: 0)
check("alternate press uses its own reference label without shading the board",
      inkAudit?[.alternates]?.dark.pressed?.fill == selectedWithRedInk
      && inkAudit?[.board]?.dark.pressed == nil)
check("explicit Frost-style overlay overrides shared press derivation, not the alternate",
      C.compareBackdrops(inkFixture, defaults: inkDefaults, referenceInks: themeInks,
                         keyPressOverlay: opaque)?[.letters]?.dark.pressed?.fill == blue
      && C.compareBackdrops(inkFixture, defaults: inkDefaults, referenceInks: themeInks,
                            keyPressOverlay: opaque)?[.alternates]?.dark.pressed?.fill == selectedWithRedInk)
check("an incomplete role ink palette fails closed; legacy preview without it does not",
      C.compareBackdrops(inkFixture, defaults: inkDefaults, referenceInks: [.board: C.white]) == nil
      && C.compareBackdrops(inkFixture, defaults: inkDefaults)?[.letters]?.referenceInk == nil)
check("fixed role ink is a render reference, not a serialized override",
      V(code: inkFixture.code) == inkFixture && inkFixture.colors.count == 2)
let shapeSample = V(family: .allBlack, colors: [.letters: zero],
                    radii: [.key: 12, .action: 16, .tool: 0, .popup: 0])!
check("letter radius and inherited modifier radius use the same key source",
      C.faceShape(.letters, preset: shapeSample) == .init(radius: 12, hasOverride: true, hidesFace: false)
      && C.faceShape(.modifiers, preset: shapeSample) == C.faceShape(.letters, preset: shapeSample))
check("return and space reference the same serialized shape role",
      C.faceShape(.enter, preset: shapeSample) == .init(radius: 16, hasOverride: true, hidesFace: false)
      && C.faceShape(.space, preset: shapeSample) == C.faceShape(.enter, preset: shapeSample))
check("zero toolbar radius removes only its circle; a zero popup is a square face",
      C.faceShape(.toolbar, preset: shapeSample) == .init(radius: 0, hasOverride: true, hidesFace: true)
      && C.faceShape(.alternates, preset: shapeSample) == .init(radius: 0, hasOverride: true, hidesFace: false))
check("absent shapes retain representative iOS defaults",
      C.faceShape(.toolbar, preset: noOverrides) == .init(radius: 19, hasOverride: false, hidesFace: false)
      && C.faceShape(.letters, preset: noOverrides) == .init(radius: 8, hasOverride: false, hidesFace: false)
      && C.faceShape(.alternates, preset: noOverrides) == .init(radius: 8, hasOverride: false, hidesFace: false))
check("board and suggestions don't acquire a radius from v2",
      C.faceShape(.board, preset: shapeSample) == nil && C.faceShape(.suggestions, preset: shapeSample) == nil)
let separateShape = V(family: .ocean, colors: [:], radii: [.key: 18, .modifier: 4])!
check("explicit modifier wins without inheriting into the toolbar circle",
      C.faceShape(.modifiers, preset: separateShape) == .init(radius: 4, hasOverride: true, hidesFace: false)
      && C.faceShape(.toolbar, preset: separateShape) == C.faceShape(.toolbar, preset: noOverrides))
let beforeShapePreview = shapeSample.code
_ = V.ColorRole.allCases.compactMap { C.faceShape($0, preset: shapeSample) }
check("shape preview is read-only and alpha survives decoding with zero radii intact",
      shapeSample.code == beforeShapePreview && V(code: beforeShapePreview) == shapeSample
      && V(code: beforeShapePreview)?.colors[.letters]?.alpha == 0)
print("RGBA preview: \(total - failed)/\(total) passed; \(failed) failed")
if failed > 0 { exit(1) }

