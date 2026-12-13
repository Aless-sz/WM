import Foundation

let cases: [(String, String, String?, String?, Bool, String)] = [
    ("period after letter", ".", "hola", "", true, ". "),
    ("comma after letter", ",", "hola", "", true, ", "),
    ("accented letter", ".", "café", "", true, ". "),
    ("enye", ",", "ñ", "", true, ", "),
    ("decomposed accent", ".", "cafe\u{0301}", "", true, ". "),
    ("uppercase", ".", "HOLA", "", true, ". "),
    ("digit", ".", "12", "", true, "."),
    ("decimal comma", ",", "12", "", true, ","),
    ("empty before", ".", "", "", true, "."),
    ("unknown before", ".", nil, "", true, "."),
    ("unknown after", ".", "hola", nil, true, "."),
    ("middle of word", ".", "ho", "la", true, "."),
    ("existing space", ",", "hola", " mundo", true, ","),
    ("trailing whitespace", ".", "hola ", "", true, "."),
    ("disabled period", ".", "hola", "", false, "."),
    ("disabled comma", ",", "hola", "", false, ","),
    ("emoji before", ".", "🙂", "", true, "."),
    ("repeated punctuation", ".", "hola.", "", true, "."),
    ("question", "?", "hola", "", true, "?"),
    ("exclamation", "!", "hola", "", true, "!"),
    ("letter input", "a", "hol", "", true, "a"),
    ("multi-character input", "...", "hola", "", true, "...")
]
var failures = 0
for (name, mark, before, after, enabled, expected) in cases {
    let actual = WMEditingPolicy.punctuation(mark, before: before, after: after, enabled: enabled)
    if actual == expected { print("PASS: \(name)") }
    else { failures += 1; print("FAIL: \(name)") }
}
var extraCount = 0
func check(_ name: String, _ condition: Bool) {
    extraCount += 1
    if condition { print("PASS: \(name)") }
    else { failures += 1; print("FAIL: \(name)") }
}

check("does not add space when replacing selected text",
      WMEditingPolicy.punctuation(".", before: "hola", after: "", enabled: true, selection: "texto") == ".")
check("empty selection allows spacing",
      WMEditingPolicy.punctuation(",", before: "hola", after: "", enabled: true, selection: "") == ", ")

var contextReads = 0
func context(_ text: String) -> String? { contextReads += 1; return text }

_ = WMEditingPolicy.punctuation("a", before: context("hola"), after: context(""), enabled: true,
                               selection: context(""))
check("a letter does not read context", contextReads == 0)
_ = WMEditingPolicy.punctuation(".", before: context("hola"), after: context(""), enabled: false,
                               selection: context(""))
check("disabled spacing does not read context", contextReads == 0)
_ = WMEditingPolicy.punctuation(",", before: context("hola"), after: context(""), enabled: true, selection: "x")
check("a replacement does not read surrounding text", contextReads == 0)
let spaced = WMEditingPolicy.punctuation(".", before: context("hola"), after: context(""), enabled: true,
                                        selection: context(""))
check("eligible punctuation reads each value once", spaced == ". " && contextReads == 3)

check("word after whitespace", WMSuggestionPolicy.token(before: "buen día ma", after: "", selection: nil) == "ma")
check("selected text suppresses suggestions", WMSuggestionPolicy.token(before: "ca", after: "", selection: "x") == nil)
let unknownRight = WMSuggestionPolicy.snapshot(after: nil, selection: nil, before: "graci", purpose: .suggestions)
check("unknown cursor boundary allows explicit suffix only",
      unknownRight?.appendOnly == true && unknownRight?.atEnd == false
      && unknownRight.flatMap { WMSuggestionPolicy.explicitSuffix("gracias", to: $0) } == "as")
check("unknown cursor boundary never substitutes or deletes",
      unknownRight.flatMap { WMSuggestionPolicy.explicitSuffix("graciax", to: $0) } == "ax"
      && unknownRight.flatMap { WMSuggestionPolicy.explicitSuffix("grupo", to: $0) } == nil
      && WMSuggestionPolicy.snapshot(after: nil, selection: nil, before: "gracais", purpose: .correction) == nil)
check("inside a word is refused", WMSuggestionPolicy.token(before: "ca", after: "fé", selection: nil) == nil)
check("address is not a token", WMSuggestionPolicy.token(before: "x@dominio", after: "", selection: nil) == nil)
check("digits are not a token", WMSuggestionPolicy.token(before: "abc123", after: "", selection: nil) == nil)
check("single letter is not enough", WMSuggestionPolicy.token(before: "a", after: "", selection: nil) == nil)
check("ñ and accent are accepted", WMSuggestionPolicy.token(before: "ñá", after: "", selection: nil) == "ñá")
check("token length is bounded", WMSuggestionPolicy.token(before: String(repeating: "a", count: 33), after: "", selection: nil) == nil)
check("preserves initial capitalization", WMSuggestionPolicy.matchCase("mañana", to: "Ma") == "Mañana")
check("preserves uppercase", WMSuggestionPolicy.matchCase("café", to: "CA") == "CAFÉ")

check("unique adjacent transposition can auto-correct", WMSuggestionPolicy.conservativeCorrection("gracais", candidates: ["gracias"]) == "gracias")
check("ambiguous corrections stay manual", WMSuggestionPolicy.conservativeCorrection("graicas", candidates: ["gracias", "gráficas"]) == nil)
check("short typos are not auto-corrected", WMSuggestionPolicy.conservativeCorrection("chlie", candidates: ["chile"]) == "chile" && WMSuggestionPolicy.conservativeCorrection("paot", candidates: ["pato"]) == nil)
check("names with capitals stay manual", WMSuggestionPolicy.conservativeCorrection("Santigao", candidates: ["santiago"]) == nil)
check("append is not a transposition", WMSuggestionPolicy.conservativeCorrection("santiag", candidates: ["santiago"]) == nil)
check("substitution stays manual", WMSuggestionPolicy.conservativeCorrection("mando", candidates: ["mundo"]) == nil)
check("two separated differences stay manual", WMSuggestionPolicy.conservativeCorrection("gracias", candidates: ["grasica"]) == nil)
let appearanceSample = WMAppearanceTransfer(theme: .amoled, strongerContrast: true, grayscale: false)
let appearanceBytes = try! appearanceSample.encode()
check("appearance settings JSON round trip preserves only supported data",
      (try? WMAppearanceTransfer.decode(appearanceBytes)) == appearanceSample)
let foreignAppearanceInputs = [
    #"{"version":1,"theme":"dark","strongerContrast":false,"grayscale":false,"personalEntries":["secret"]}"#,
    #"{"version":1,"theme":"dark","strongerContrast":1,"grayscale":false}"#,
    #"{"version":true,"theme":"dark","strongerContrast":false,"grayscale":false}"#,
    #"{"version":1,"theme":{"url":"https://example.invalid"},"strongerContrast":false,"grayscale":false}"#,
    #"{"version":1,"theme":"dark","strongerContrast":false}"#,
    #"["dark"]"#
]
check("appearance import rejects unknown fields, wrong types and non-object JSON",
      foreignAppearanceInputs.allSatisfy { (try? WMAppearanceTransfer.decode(Data($0.utf8))) == nil })
check("appearance import rejects new schema, unknown theme and oversized documents",
      (try? WMAppearanceTransfer.decode(Data(#"{"version":2,"theme":"dark","strongerContrast":false,"grayscale":false}"#.utf8))) == nil
      && (try? WMAppearanceTransfer.decode(Data(#"{"version":1,"theme":"unknown","strongerContrast":false,"grayscale":false}"#.utf8))) == nil
      && (try? WMAppearanceTransfer.decode(Data(repeating: 32, count: WMAppearanceTransfer.maxBytes + 1))) == nil)


let appearanceValid = #"{"version":1,"theme":"amoled","strongerContrast":true,"grayscale":false}"#
func appearanceDecode(_ source: String) -> WMAppearanceTransfer? {
    try? WMAppearanceTransfer.decode(Data(source.utf8))
}
check("appearance import rejects duplicate keys including escaped spelling",
      [#"{"version":2,"version":1,"theme":"amoled","strongerContrast":true,"grayscale":false}"#,
       #"{"version":1,"theme":"light","th\u0065me":"amoled","strongerContrast":true,"grayscale":false}"#,
       #"{"version":1,"theme":"amoled","strongerContrast":true,"grayscale":false,"grayscale":true}"#]
      .allSatisfy { appearanceDecode($0) == nil })
check("appearance import accepts valid escapes, whitespace and field order",
      appearanceDecode(" \t\r\n" + #"{"grayscale":false,"th\u0065me":"amol\u0065d","strongerContrast":true,"version":1}"# + "\n") == appearanceSample)
check("appearance import rejects malformed JSON, bad escapes and trailing objects",
      [String(appearanceValid.dropLast()), appearanceValid + "{}",
       String(appearanceValid.dropLast()) + ",}",
       appearanceValid.replacingOccurrences(of: "amoled", with: #"amol\ued"#),
       appearanceValid.replacingOccurrences(of: "amoled", with: #"amol\qed"#),
       appearanceValid.replacingOccurrences(of: "amoled", with: #"amol\ud800ed"#),
       appearanceValid.replacingOccurrences(of: "amoled", with: "amol\ned"),
       appearanceValid + "\u{00a0}"].allSatisfy { appearanceDecode($0) == nil }
      && (try? WMAppearanceTransfer.decode(Data([255]))) == nil)
check("appearance import rejects loose scalar types and noninteger versions",
      ["1.0", "1e0", "01", "+1", "\"1\"", "null"].allSatisfy {
          appearanceDecode(appearanceValid.replacingOccurrences(of: #""version":1"#, with: #""version":"# + $0)) == nil
      }
      && ["0", "null", "[]", "\"true\""].allSatisfy {
          appearanceDecode(appearanceValid.replacingOccurrences(of: ":true", with: ":" + $0)) == nil
      })
let exactlyAppearanceLimit = appearanceValid + String(repeating: " ", count: WMAppearanceTransfer.maxBytes - appearanceValid.utf8.count)
check("appearance byte limit accepts exactly 2048, rejects one byte more",
      appearanceDecode(exactlyAppearanceLimit) == appearanceSample
      && appearanceDecode(exactlyAppearanceLimit + " ") == nil)
func readAppearanceFixture(_ contents: String) -> WMAppearanceTransfer? {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    do {
        try Data(contents.utf8).write(to: url, options: .atomic)
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try WMAppearanceTransfer.read(from: handle)
    } catch { return nil }
}
check("appearance bounded file reader keeps the same byte limit",
      readAppearanceFixture(exactlyAppearanceLimit) == appearanceSample
      && readAppearanceFixture(exactlyAppearanceLimit + " ") == nil
      && readAppearanceFixture("") == nil)

check("AMOLED variants retain distinct Android suggestion and popup colors",
      [WMThemePreset.pitchBlack, .allBlack].allSatisfy {
          $0.amoledSuggestionsRGB == 0x15171B && $0.amoledPopupRGB == 0x24262C
      })
check("non-AMOLED presets keep their prior suggestion and popup fills",
      WMThemePreset.allCases.filter { $0 != .pitchBlack && $0 != .allBlack }.allSatisfy {
          $0.amoledSuggestionsRGB == nil && $0.amoledPopupRGB == nil
      })

check("system theme is default", WMThemeMode.restore(nil, legacyDark: nil) == .system)
check("migrate explicit light and dark", WMThemeMode.restore(nil, legacyDark: false) == .light && WMThemeMode.restore(nil, legacyDark: true) == .dark)
check("stored mode takes priority", WMThemeMode.restore("system", legacyDark: true) == .system)
check("system theme follows current appearance", WMThemeMode.system.resolvesDark(systemDark: true) && !WMThemeMode.system.resolvesDark(systemDark: false))
check("explicit modes ignore system appearance", WMThemeMode.dark.resolvesDark(systemDark: false) && !WMThemeMode.light.resolvesDark(systemDark: true))
check("theme cycle loops", WMThemeMode.system.next == .light && WMThemeMode.light.next == .dark && WMThemeMode.dark.next == .system)

let off = WMLocalWritingOptions()
let suggestionOnly = WMLocalWritingOptions(suggestions: true, correction: false)
let correctionOnly = WMLocalWritingOptions(suggestions: false, correction: true)
let both = WMLocalWritingOptions(suggestions: true, correction: true)
check("both writing features are off by default", !off.enables(.suggestions) && !off.enables(.correction))
check("suggestion bar does not opt into correction", suggestionOnly.enables(.suggestions) && !suggestionOnly.enables(.correction))
check("correction works independently of suggestion bar", !correctionOnly.enables(.suggestions) && correctionOnly.enables(.correction))
check("both writing features can coexist", both.enables(.suggestions) && both.enables(.correction))
var leftReads = 0
func readLeft() -> String? { leftReads += 1; return "graci" }
_ = WMSuggestionPolicy.snapshot(after: "", selection: "selected", before: readLeft(), purpose: .suggestions)
_ = WMSuggestionPolicy.snapshot(after: "as", selection: nil, before: readLeft(), purpose: .suggestions)
_ = WMSuggestionPolicy.snapshot(after: nil, selection: nil, before: readLeft(), purpose: .correction)
_ = WMSuggestionPolicy.snapshot(after: " ", selection: nil, before: readLeft(), purpose: .correction)
check("rejected contexts never read text to the left", leftReads == 0)
let snapshot = WMSuggestionPolicy.snapshot(after: "", selection: nil, before: readLeft(), purpose: .correction)
check("eligible correction reads left once and records end", snapshot?.token == "graci" && snapshot?.atEnd == true && leftReads == 1)

var simulation = WMAIPrototype()
func prototypeThrows(_ expected: WMAIPrototypeError, _ action: () throws -> Void) -> Bool {
    do { try action(); return false }
    catch let error as WMAIPrototypeError { return error == expected }
    catch { return false }
}
check("AI local model is not enabled", prototypeThrows(.unavailable) {
    _ = try simulation.preview(action: .rewrite, route: .local, explicitlyEntered: "ficticio")
})
check("AI online is not enabled", prototypeThrows(.unavailable) {
    _ = try simulation.preview(action: .rewrite, route: .online, explicitlyEntered: "ficticio")
})
check("AI simulation rejects empty input", prototypeThrows(.empty) {
    _ = try simulation.preview(action: .rewrite, route: .simulation, explicitlyEntered: " ")
})
check("AI simulation caps UTF-8 bytes", prototypeThrows(.tooLong) {
    _ = try simulation.preview(action: .rewrite, route: .simulation, explicitlyEntered: String(repeating: "ñ", count: 513))
})
let aiPreview = try! simulation.preview(action: .rewrite, route: .simulation, explicitlyEntered: " muestra ")
check("fake AI preview is marked and uses only explicit text", aiPreview.previewText == "Simulación (sin IA): muestra")
check("explicit apply is single-use", (try? simulation.confirm(aiPreview)) == aiPreview.previewText
      && prototypeThrows(.stale) { _ = try simulation.confirm(aiPreview) })
let cancelledAI = try! simulation.preview(action: .rewrite, route: .simulation, explicitlyEntered: "texto ficticio")
simulation.invalidate()
check("a cancelled AI preview cannot apply", prototypeThrows(.stale) { _ = try simulation.confirm(cancelledAI) })

var isolatedSession = WMAIPrototype()
_ = try! isolatedSession.preview(action: .rewrite, route: .simulation, explicitlyEntered: "otra prueba")
check("AI preview stays within its session", prototypeThrows(.stale) { _ = try isolatedSession.confirm(aiPreview) })

#if DEBUG && os(Linux) && WM_AI_TEST_DOUBLES
var toyAILocalRequests: [WMAIProviderRequest] = []
var toyAIOnlineRequests: [WMAIProviderRequest] = []
var routedAI = WMAIPrototype(testAdapters: WMAITestAdapters(
    local: { request in
        toyAILocalRequests.append(request)
        return " muestra local "
    },
    online: { request in
        toyAIOnlineRequests.append(request)
        return "muestra online"
    }
))
let toyLocal = try! routedAI.preview(action: .rewrite, route: .local, explicitlyEntered: " A local ")
check("AI local test adapter gets only explicit input and never invokes online",
      toyLocal.previewText == "Simulación local (sin IA): muestra local"
      && toyAILocalRequests.count == 1 && toyAIOnlineRequests.isEmpty
      && toyAILocalRequests.first?.action == .rewrite
      && toyAILocalRequests.first?.explicitText == "A local")
let toyOnline = try! routedAI.preview(action: .rewrite, route: .online, explicitlyEntered: "A online")
check("AI online test adapter remains separate and labels its preview",
      toyOnline.previewText == "Simulación online (sin red): muestra online"
      && toyAIOnlineRequests.first?.explicitText == "A online"
      && toyAILocalRequests.count == 1 && toyAIOnlineRequests.count == 1
      && prototypeThrows(.stale) { _ = try routedAI.confirm(toyLocal) })
check("AI validates explicit input before reaching either test adapter",
      prototypeThrows(.empty) {
          _ = try routedAI.preview(action: .rewrite, route: .local, explicitlyEntered: " ")
      } && prototypeThrows(.tooLong) {
          _ = try routedAI.preview(action: .rewrite, route: .online, explicitlyEntered: String(repeating: "ñ", count: 513))
      } && toyAILocalRequests.count == 1 && toyAIOnlineRequests.count == 1
      && prototypeThrows(.stale) { _ = try routedAI.confirm(toyOnline) })

enum ToyAIError: Error { case unavailable }
var brokenAI = WMAIPrototype(testAdapters: WMAITestAdapters(
    local: { _ in String(repeating: "ñ", count: 1025) },
    online: { _ in throw ToyAIError.unavailable }
))
check("AI rejects oversized preview data and normalizes adapter errors",
      prototypeThrows(.invalidOutput) {
          _ = try brokenAI.preview(action: .rewrite, route: .local, explicitlyEntered: "test")
      } && prototypeThrows(.unavailable) {
          _ = try brokenAI.preview(action: .rewrite, route: .online, explicitlyEntered: "test")
      })
var emptyAI = WMAIPrototype(testAdapters: WMAITestAdapters(local: { _ in "  " }))
check("AI absent route and blank adapter output both fail closed",
      prototypeThrows(.unavailable) {
          _ = try emptyAI.preview(action: .rewrite, route: .online, explicitlyEntered: "test")
      } && prototypeThrows(.invalidOutput) {
          _ = try emptyAI.preview(action: .rewrite, route: .local, explicitlyEntered: "test")
      })
#endif

var spaceDrag = WMSpaceCursor()
check("horizontal space drag wins only off the diagonal",
      WMSpaceCursor.isHorizontal(x: -60, y: 10)
      && !WMSpaceCursor.isHorizontal(x: 10, y: 60)
      && !WMSpaceCursor.isHorizontal(x: 16, y: 16)
      && !WMSpaceCursor.isHorizontal(x: .infinity, y: 0))
check("space drag has a signed dead zone", spaceDrag.advance(to: -15) == 0 && spaceDrag.advance(to: 15) == 0)
check("space drag emits only accumulated delta", spaceDrag.advance(to: -32) == -2 && spaceDrag.advance(to: -38) == 0)
check("space drag reverses direction", spaceDrag.advance(to: -16) == 1 && spaceDrag.advance(to: 16) == 2)
check("space drag bounds event conversion", spaceDrag.advance(to: .infinity) == 0 && spaceDrag.advance(to: 100_000) == 39)
check("new space drag starts independent", { var fresh = WMSpaceCursor(); return fresh.advance(to: 16) == 1 }())

check("toolbar defaults preserve emoji and cursor", WMToolbarOrder().active == [.emoji, .cursor])
check("toolbar legacy cursor off is migrated", WMToolbarOrder(legacyCursor: false).active == [.emoji])
check("toolbar intentionally empty stays empty", WMToolbarOrder(enabled: []).active.isEmpty)
check("toolbar ignores stale and duplicated tokens",
      WMToolbarOrder(order: ["bogus", "symbols", "symbols"], enabled: ["symbols", "bogus", "symbols"]).active == [.symbols])
var toolbar = WMToolbarOrder()
toolbar.move(.symbols, earlier: true)
toolbar.move(.symbols, earlier: true)
toolbar.move(.symbols, earlier: true)
check("toolbar movement is stable at boundary", toolbar.order == [.symbols, .emoji, .cursor] && toolbar.active == [.emoji, .cursor])
toolbar.toggle(.symbols)
toolbar.toggle(.cursor)
check("toolbar unpinned items retain order", toolbar.order == [.symbols, .emoji, .cursor] && toolbar.active == [.symbols, .emoji])
let restoredToolbar = WMToolbarOrder(order: toolbar.order.map { $0.rawValue }, enabled: toolbar.active.map { $0.rawValue })
check("toolbar serializes pinned order and visibility", restoredToolbar.active == [.symbols, .emoji])
toolbar.toggle(.emoji)
toolbar.toggle(.symbols)
check("toolbar may hide all optional tools", toolbar.active.isEmpty && toolbar.order.count == 3)

check("keyboard size caps compact vertical height", WMKeyboardSize.tall.height(compactVertical: true) == 232)
check("keyboard height preserves original default", WMKeyboardSize.standard.height(compactVertical: false) == 270)
var viewportSizing = WMKeyboardDimensions(size: .tall)
check("default compact-height override inherits general preset",
      viewportSizing.height(compactVertical: true) == 232 && viewportSizing.height(compactVertical: false) == 300)
viewportSizing.cycleCompactSize()
check("compact-height override does not change regular height",
      viewportSizing.height(compactVertical: true) == 184 && viewportSizing.height(compactVertical: false) == 300)
viewportSizing.cycleCompactSize()
let editorCompactStep = viewportSizing.height(compactVertical: true)
viewportSizing.cycleCompactSize()
let editorTallStep = viewportSizing.height(compactVertical: true)
viewportSizing.cycleCompactSize()
check("compact-height editor cycles through presets and back to inheritance",
      editorCompactStep == 210 && editorTallStep == 232
        && viewportSizing.compactSizeOverride == nil
        && viewportSizing.height(compactVertical: true) == 232)
viewportSizing.compactSizeOverride = .compact
viewportSizing = WMKeyboardDimensions()
check("reset dimensions drops compact override and keeps legacy heights",
      viewportSizing.compactSizeOverride == nil
        && viewportSizing.height(compactVertical: true) == 210
        && viewportSizing.height(compactVertical: false) == 270)
check("keyboard height setting wraps", WMKeyboardSize.standard.next == .tall && WMKeyboardSize.tall.next == .compact)
let sizedKeyboard = WMKeyboardDimensions(size: .standard, expandedSpacing: true, insetSides: true)
check("narrow keyboard doesn't lose width for side margins", sizedKeyboard.edgeInset(availableWidth: 320) == 4)
check("invalid viewport stays at base margin", sizedKeyboard.edgeInset(availableWidth: .infinity) == 4)
check("toolbar diameter matches Android target at nominal iPhone 14 Pro width",
      WMKeyboardDimensions.preferredToolDiameter == 38
      && (393 - 2 * sizedKeyboard.edgeInset(availableWidth: 393) - 7 * 5) / 8
              >= WMKeyboardDimensions.preferredToolDiameter)
check("roomy keyboard applies selected dimensions", sizedKeyboard.edgeInset(availableWidth: 390) == 10 && sizedKeyboard.columnGap == 7 && sizedKeyboard.rowGap == 8)

let panelBounds = CGRect(x: 0, y: 0, width: 390, height: 220)
let toolbarPanelStart = WMPanelRevealGeometry.start(in: panelBounds,
                                                     opener: CGRect(x: 114, y: -44, width: 48, height: 36))
check("panel reveal pins toolbar opener to the top edge",
      toolbarPanelStart?.pivot == CGPoint(x: 138, y: 0) && toolbarPanelStart?.scale == 0.85)
let clippedPanelStart = WMPanelRevealGeometry.start(in: CGRect(x: 5, y: 10, width: 390, height: 220),
                                                     opener: CGRect(x: 385, y: 12, width: 40, height: 36))
check("panel reveal clamps each opener edge before finding the center",
      clippedPanelStart?.pivot == CGPoint(x: 390, y: 30) && clippedPanelStart?.scale == 0.85)
let fallbackPanelStart = WMPanelRevealGeometry.start(in: panelBounds, opener: .null)
check("panel reveal uses centered fallback for missing opener and rejects tiny bounds",
      fallbackPanelStart?.pivot == CGPoint(x: 195, y: 0) && fallbackPanelStart?.scale == 0.96
      && WMPanelRevealGeometry.start(in: CGRect(x: 0, y: 0, width: 19, height: 220), opener: nil) == nil)
check("opener above a panel reveals from a zero-height top-edge mask",
      toolbarPanelStart?.maskStart == CGRect(x: 114, y: 0, width: 48, height: 0)
      && toolbarPanelStart?.maskCorner == 0)
check("inside opener starts a rounded mask and offset bounds retain local coordinates",
      WMPanelRevealGeometry.start(in: CGRect(x: 5, y: 10, width: 390, height: 220),
                                  opener: CGRect(x: 20, y: 30, width: 80, height: 40))?.maskCorner == 16
      && clippedPanelStart?.maskStart == CGRect(x: 385, y: 12, width: 10, height: 36)
      && clippedPanelStart?.maskCorner == 5 && fallbackPanelStart?.maskStart == nil)
let closeBoard = CGRect(x: 0, y: 0, width: 393, height: 276)
let closeSlot = CGRect(x: 7, y: 47, width: 379, height: 229)
let closeToolbar = WMPanelRevealGeometry.close(in: closeBoard, outgoing: closeSlot,
                                               opener: CGRect(x: 38, y: 2, width: 38, height: 38))
check("panel closes to the clamped returning opener at the 14 Pro width",
      closeToolbar?.from == closeSlot && closeToolbar?.to == CGRect(x: 38, y: 47, width: 38, height: 0))
let closePartial = WMPanelRevealGeometry.close(in: closeBoard,
                                               outgoing: CGRect(x: -7, y: 50, width: 390, height: 240),
                                               opener: CGRect(x: 370, y: 79, width: 32, height: 40))
check("panel exit clips outgoing geometry and each opener edge to keyboard",
      closePartial?.from == CGRect(x: 0, y: 50, width: 383, height: 226)
      && closePartial?.to == CGRect(x: 370, y: 79, width: 13, height: 40))
let closeWithoutOpener = WMPanelRevealGeometry.close(in: closeBoard, outgoing: closeSlot, opener: nil)
check("panel exit fallback shrinks about top center and rejects offscreen slots",
      closeWithoutOpener?.to.midX == closeSlot.midX && closeWithoutOpener?.to.minY == closeSlot.minY
      && closeWithoutOpener?.to.width == closeSlot.width * 0.96
      && WMPanelRevealGeometry.close(in: closeBoard, outgoing: closeSlot.offsetBy(dx: 500, dy: 0), opener: nil) == nil)
check("theme corner editor cycles bounded styles", WMKeyCorners.standard.radius == 8 && WMKeyCorners.square.next.radius == 15)
check("French chooses a separate dictionary", WMKeyboardLanguage.french.suggestionLanguage == .french && WMKeyboardLanguage.esLatam.suggestionLanguage == .spanish)
check("French AZERTY letter rows match original", WMKeyboardLanguage.frenchRows == ["azertyuiop", "qsdfghjklm", "wxcvbn'"])
check("French holds preserve accented characters", WMKeyboardLanguage.frenchHolds["e"]?.contains("é") == true && WMKeyboardLanguage.frenchHolds["c"]?.contains("ç") == true)
let androidSymbols = WMKeyboardLanguage.esLatam.symbolGrid(extended: false, numberRow: true)
check("WM Android symbols show the digit, filler, punctuation, and controls rows in order",
      androidSymbols.map { $0.map(\.title).joined() } == ["1234567890", "=\\<>[]{}|~", "@#$%&-+()/", "*\"':;!?"])
check("Android digit holds preserve punctuation, superscripts, subscripts and fractions",
      androidSymbols[0][7].holds == ["*", "⁸", "₈", "⅛", "⅜", "⅝", "⅞"])
let compactSymbols = WMKeyboardLanguage.esLatam.symbolGrid(extended: false, numberRow: false)
check("Hidden filler row has one accessible first alternate per digit",
      compactSymbols.count == 3 && compactSymbols[0].compactMap { $0.holds.first } == WMKeyboardLanguage.symbolFillRow.map(\.title))
let secondarySymbols = WMKeyboardLanguage.french.symbolGrid(extended: true, numberRow: true)
let compactSecondarySymbols = WMKeyboardLanguage.french.symbolGrid(extended: true, numberRow: false)
check("Extended symbols retain comparison row, euro, and deduplicated hidden alternatives",
      secondarySymbols[0].map(\.title) == WMKeyboardLanguage.symbolComparisonRow.map(\.title)
      && secondarySymbols[2].map(\.title).contains("€")
      && compactSecondarySymbols[0][0].holds == ["←", "⟵", "↔"]
      && compactSecondarySymbols[0].last?.holds == ["≠", "≈", "≤", "≥", "∆", "≫"])
check("French swaps the currency key but retains the original dollar hold",
      WMKeyboardLanguage.french.symbolGrid(extended: false, numberRow: false)[1][2].title == "€"
      && WMKeyboardLanguage.french.symbolGrid(extended: false, numberRow: false)[1][2].holds.first == "$")
check("offline calculator accepts decimal comma and signed operands", (try? WMQuickCalc.calculate("-1,5", .multiply, "2")) == "-3")
check("offline calculator division returns exact result for sample", (try? WMQuickCalc.calculate("3", .divide, "4")) == "0.75")
check("offline calculator rejects expressions and large input", (try? WMQuickCalc.calculate("1+2", .add, "3")) == nil
      && (try? WMQuickCalc.calculate(String(repeating: "9", count: 19), .add, "1")) == nil)
check("offline calculator guards zero divisor", (try? WMQuickCalc.calculate("5", .divide, "0")) == nil)
// Reference in original Android core/tools CalcPercentTest: isolated trailing % only.
check("calculator percent adds and subtracts a share of the left operand",
      (try? WMQuickCalc.calculatePercent("100", .add, "20")) == "120"
      && (try? WMQuickCalc.calculatePercent("1500", .subtract, "20")) == "1200"
      && (try? WMQuickCalc.calculatePercent("4500", .add, "15")) == "5175")
check("calculator percent keeps a literal hundredth for multiplication and division",
      (try? WMQuickCalc.calculatePercent("100", .multiply, "20")) == "20"
      && (try? WMQuickCalc.calculatePercent("100", .divide, "20")) == "500")
check("calculator standalone percent accepts signed decimal comma",
      (try? WMQuickCalc.percent("20")) == "0.2"
      && (try? WMQuickCalc.percent("-12,5")) == "-0.125")
let wmPercentSubtotal = try? WMQuickCalc.calculatePercent("100", .add, "20")
check("calculator percent compounds on a previously displayed result",
      wmPercentSubtotal.flatMap { try? WMQuickCalc.calculatePercent($0, .subtract, "10") } == "108")
check("calculator percent rejects expressions, oversized operands and zero divisor",
      (try? WMQuickCalc.percent("20%")) == nil
      && (try? WMQuickCalc.calculatePercent("10", .add, "2+3")) == nil
      && (try? WMQuickCalc.percent(String(repeating: "9", count: 19))) == nil
      && (try? WMQuickCalc.calculatePercent("100", .divide, "0")) == nil)

func sample(_ t: UInt32, _ x: Float = 10, _ y: Float = 20) -> WMGlidePoint {
    WMGlidePoint(x: x, y: y, elapsedMilliseconds: t)
}
func sampleAcceptedStroke(_ session: inout WMGlideSession) -> WMGlideSession.Stroke? {
    guard session.begin(first: sample(0), key: "m") else { return nil }
    session.append(sample(40, 28), key: "a")
    session.append(sample(100, 51), key: "Ñ")
    return session.end()
}
check("glide only opts in for Spanish normal letter fields",
      WMGlideSession.allowsCapture(optedIn: true, spanish: true, normalField: true, secure: false, letterLayer: true)
      && !WMGlideSession.allowsCapture(optedIn: false, spanish: true, normalField: true, secure: false, letterLayer: true)
      && !WMGlideSession.allowsCapture(optedIn: true, spanish: false, normalField: true, secure: false, letterLayer: true)
      && !WMGlideSession.allowsCapture(optedIn: true, spanish: true, normalField: true, secure: true, letterLayer: true)
      && !WMGlideSession.allowsCapture(optedIn: true, spanish: true, normalField: false, secure: false, letterLayer: true)
      && !WMGlideSession.allowsCapture(optedIn: true, spanish: true, normalField: true, secure: false, letterLayer: false))
check("glide NFC normalizes combining tilde and preserves distinct Spanish letters",
      WMGlideSession.normalizedKey("N\u{0303}") == 241 && WMGlideSession.normalizedKey("n") == 110
      && WMGlideSession.normalizedKey("🇨🇱") == nil && WMGlideSession.normalizedKey("42") == nil)
var glideSession = WMGlideSession()
check("glide cancels clock reversal and clears all samples",
      glideSession.begin(first: sample(0), key: "m")
      && glideSession.append(sample(50), key: "a")
      && !glideSession.append(sample(40), key: "ñ") && glideSession.retainedPointCount == 0)
check("glide cancels non-finite points",
      glideSession.begin(first: sample(0), key: "m")
      && !glideSession.append(sample(50, .infinity), key: "a") && glideSession.retainedPointCount == 0)
check("glide cancels held stroke after its duration limit",
      glideSession.begin(first: sample(0), key: "m")
      && !glideSession.append(sample(8_001), key: "a") && glideSession.retainedPointCount == 0)
_ = glideSession.begin(first: sample(0), key: "h")
for step in 1..<WMGlideSession.maximumPoints { glideSession.append(sample(UInt32(step * 2)), key: "a") }
check("glide caps retained capture before Rust call",
      glideSession.retainedPointCount == 128 && !glideSession.append(sample(300), key: "ñ")
      && glideSession.retainedPointCount == 0)
_ = glideSession.begin(first: sample(0), key: "m")
glideSession.append(sample(60), key: "m")
glideSession.append(sample(100), key: "m")
check("glide does not claim dwell on one key", glideSession.end() == nil)
let firstGlide = sampleAcceptedStroke(&glideSession)
check("glide returns bounded stroke and releases capture",
      firstGlide?.points.count == 3 && glideSession.retainedPointCount == 0)
glideSession.cancel()
check("glide drops a stale result after cancellation", firstGlide.map { !glideSession.takeResult(for: $0.ticket) } == true)
let secondGlide = sampleAcceptedStroke(&glideSession)
check("glide result can be received once only",
      secondGlide.map { glideSession.takeResult(for: $0.ticket) && !glideSession.takeResult(for: $0.ticket) } == true)
check("glide decodes canonical Spanish words only",
      WMGlideSession.decodeCandidates(Array("man\u{0303}ana\ncafé".utf8)[...]) == ["mañana", "café"]
      && WMGlideSession.decodeCandidates(Array("cafe\ncafe".utf8)[...]).isEmpty
      && WMGlideSession.decodeCandidates(Array("izq→".utf8)[...]).isEmpty
      && WMGlideSession.decodeCandidates([UInt8(0xff)][...]).isEmpty)

let unicodeExample = WMUnicodeInspector.describe("n\u{0303}🇨🇱")
check("Unicode inspector preserves grapheme clusters",
      unicodeExample?.count == 2 && unicodeExample?[0].names == ["U+006E", "U+0303"])
check("Unicode inspector preserves every regional indicator",
      unicodeExample?[1].names == ["U+1F1E8", "U+1F1F1"])
check("Unicode inspector limits visible groups and larger input",
      WMUnicodeInspector.describe(String(repeating: "a", count: 30))?.count == 24
      && WMUnicodeInspector.describe(String(repeating: "a", count: 513)) == nil)

check("English layout preserves alternate ñ",
      WMKeyboardLanguage.english.suggestionLanguage == .english && WMKeyboardLanguage.englishRows[1] == "asdfghjkl"
      && WMKeyboardLanguage.englishHolds["n"]?.contains("ñ") == true)

var editedTheme = WMThemeOverrides(stored: ["letters": "amber", "space": "invalid", "unknown": "blue"])
check("Theme overrides validate stored role and swatch names",
      editedTheme.stored == ["letters": "amber"] && editedTheme[.space] == .preset)
editedTheme.cycle(.space)
check("Theme roles change independently and survive a round trip",
      WMThemeOverrides(stored: editedTheme.stored)[.space] == .blue && editedTheme[.letters] == .amber)
for _ in 0..<(WMThemeSwatch.allCases.count - 1) { editedTheme.cycle(.space) }
check("Theme swatches wrap to preset and remove persisted override",
      editedTheme[.space] == .preset && editedTheme.stored == ["letters": "amber"])
check("Opaque theme swatches choose legible ink",
      WMThemeSwatch.amber.usesDarkInk && !WMThemeSwatch.graphite.usesDarkInk)

var editedShapes = WMThemeShapeOverrides(stored: ["key": 12, "action": 4, "modifier": 999, "other": 18])
check("Theme shapes validate role-specific bounded persisted radii",
      editedShapes.stored == ["key": 12, "action": 4] && editedShapes[.modifier] == nil)
check("Theme modifiers inherit key radius while action and toolbar stay independent",
      editedShapes.radius(for: .modifier, baseKeyRadius: 8) == 12
      && editedShapes.radius(for: .action, baseKeyRadius: 8) == 4
      && editedShapes.radius(for: .tool, baseKeyRadius: 8) == 18
      && editedShapes.radius(for: .popup, baseKeyRadius: 8) == 12)
editedShapes.cycle(.tool)
check("Theme tools can use an unfilled state without changing keys",
      editedShapes.radius(for: .tool, baseKeyRadius: 8) == 0
      && editedShapes.radius(for: .key, baseKeyRadius: 8) == 12)
for _ in WMThemeShapeOverrides.steps { editedShapes.cycle(.tool) }
check("Theme per-role cycle restores inheritance at its end",
      editedShapes[.tool] == nil && editedShapes[.action] == 4
      && WMThemeShapeRole.keyRole(action: "enter") == .action && WMThemeShapeRole.keyRole(action: "delete") == .modifier)

check("French accepts canonical accents without changing the document token",
      WMSuggestionPolicy.snapshot(after: "", selection: nil, before: "E\u{0301}col", purpose: .suggestions, language: .french)?.token == "Écol")
check("English excludes accented tokens from its single-word dictionary",
      WMSuggestionPolicy.snapshot(after: "", selection: nil, before: "école", purpose: .suggestions, language: .english) == nil)
check("French does not make unknown right context eligible for correction",
      WMSuggestionPolicy.snapshot(after: nil, selection: nil, before: "éocle", purpose: .correction, language: .french) == nil)

let visualBounds = CGRect(x: 0, y: 0, width: 393, height: 270)
let edgeKey = CGRect(x: 351, y: 112, width: 38, height: 40)
check("alternate hold timing preserves 300ms default and rejects unknown persisted values",
      WMAlternateHoldTiming.restore(nil) == .standard && WMAlternateHoldTiming.restore(-1) == .standard
      && WMAlternateHoldTiming.restore(800) == .standard && WMAlternateHoldTiming.standard.seconds == 0.30)
check("alternate hold timing round trips only bounded accessible presets",
      WMAlternateHoldTiming.allCases.allSatisfy { (100...800).contains($0.rawValue)
          && WMAlternateHoldTiming.restore($0.rawValue) == $0 }
      && WMAlternateHoldTiming.deliberate.seconds == 0.60
      && WMAlternateHoldTiming.fast.label == "200 ms")
check("alternate hold timing cycles before returning to inherited default",
      WMAlternateHoldTiming.standard.next == .patient && WMAlternateHoldTiming.patient.next == .deliberate
      && WMAlternateHoldTiming.deliberate.next == .fast && WMAlternateHoldTiming.fast.next == .standard)
let menuPlacement = WMAlternatePlacement(bounds: visualBounds, anchor: edgeKey, count: 10)
check("Alternate tray wraps and stays inside the iPhone-width board",
      menuPlacement.map { visualBounds.contains($0.panel) && $0.entries.allSatisfy { visualBounds.contains($0) } } == true)
var steered = false
let holdOrigin = CGPoint(x: edgeKey.midX, y: edgeKey.midY)
check("Stationary hold chooses the first alternate without steering",
      menuPlacement?.selection(at: holdOrigin, origin: holdOrigin, steering: &steered)?.index == 0 && !steered)
check("Dragging well outside the alternate tray cancels selection",
      menuPlacement?.selection(at: CGPoint(x: -100, y: -100), origin: holdOrigin, steering: &steered) == nil)
check("Alternate tray rejects zero or unbounded controls",
      WMAlternatePlacement(bounds: visualBounds, anchor: edgeKey, count: 0) == nil
      && WMAlternatePlacement(bounds: visualBounds, anchor: edgeKey, count: 60) == nil)
check("alternate menu uses the original popup default text-size reference",
      WMAlternatePlacement.nominalGlyphPointSize == 18)
let widePopup = WMAlternatePlacement(
    bounds: CGRect(x: 0, y: 0, width: 1e25, height: 280),
    anchor: CGRect(x: 25, y: 160, width: 35, height: 48),
    count: WMAlternatePlacement.maximumEntries)
check("alternate geometry clamps before integer conversion and still bounds all entries",
      widePopup?.entries.count == WMAlternatePlacement.maximumEntries
      && widePopup?.entries.allSatisfy { $0.width <= 42 && $0.height <= 38 } == true)
check("alternate geometry rejects nonfinite coordinates",
      WMAlternatePlacement(bounds: visualBounds,
                           anchor: CGRect(x: CGFloat.infinity, y: 160, width: 35, height: 48), count: 3) == nil)


var editedPressed = WMThemePressedOverrides(stored: ["key": "amber", "enter": "invalid", "other": "lavender"])
check("Pressed theme overrides validate the role and opaque swatch",
      editedPressed.stored == ["key": "amber"] && editedPressed[.enter] == .preset)
editedPressed.cycle(.modifier)
check("Pressed roles persist independently from resting swatches",
      WMThemePressedOverrides(stored: editedPressed.stored)[.modifier] == .blue
      && editedPressed[.key] == .amber && editedTheme[.letters] == .amber)
for _ in 0..<(WMThemeSwatch.allCases.count - 1) { editedPressed.cycle(.modifier) }
check("Pressed color restores UIKit default by cycling to inherited",
      editedPressed[.modifier] == .preset && editedPressed[.key] == .amber
      && WMThemePressedRole.keyRole(action: "enter") == .enter
      && WMThemePressedRole.keyRole(action: "shift") == .modifier)

check("Word cursor moves one word left or right with simple accented text",
      WMToolboxWordCursor.offset(.backward, normal: true, secure: false,
                                 selected: nil, before: "hola mundo ", after: nil) == -6
      && WMToolboxWordCursor.offset(.forward, normal: true, secure: false,
                                    selected: nil, before: nil, after: "! árbol viejo") == 7)
var wordReads = 0
func countedWord() -> String? { wordReads += 1; return "mundo" }
check("Word cursor does not read context in protected or uncertain fields or with selection",
      WMToolboxWordCursor.offset(.backward, normal: false, secure: false, selected: nil, before: countedWord(), after: countedWord()) == nil
      && WMToolboxWordCursor.offset(.forward, normal: true, secure: nil, selected: nil, before: countedWord(), after: countedWord()) == nil
      && WMToolboxWordCursor.offset(.backward, normal: true, secure: false, selected: "x", before: countedWord(), after: countedWord()) == nil
      && wordReads == 0)
check("Word cursor reads only the user-requested side",
      WMToolboxWordCursor.offset(.forward, normal: true, secure: false, selected: nil, before: countedWord(), after: countedWord()) == 5
      && wordReads == 1)
check("Word cursor rejects uncertain Unicode offsets and oversized words",
      WMToolboxWordCursor.offset(.forward, normal: true, secure: false, selected: nil, before: nil, after: "👩‍💻hola") == nil
      && WMToolboxWordCursor.offset(.forward, normal: true, secure: false, selected: nil, before: nil,
                                    after: String(repeating: "a", count: 65)) == nil)

let emojiBytes = try? Data(contentsOf: URL(fileURLWithPath: "Keyboard/WMEmojiData.tsv"))
let originalEmoji = emojiBytes.flatMap(WMEmojiCatalog.parse)
check("Full original emoji catalogue retains all ten base categories",
      originalEmoji.map { catalogue in
          WMEmojiCategory.allCases.reduce(0) { $0 + catalogue.bases(in: $1).count } == 1_726
      } == true)
check("Emoji entries preserve order, the Chile flag and presentation selectors",
      originalEmoji?.bases(in: .smileys).first == "😀"
      && originalEmoji?.bases(in: .people).first == "👋"
      && originalEmoji?.bases(in: .flags).contains("🇨🇱") == true
      && originalEmoji?.bases(in: .symbols).contains("#️⃣") == true)
check("Emoji retains original linked role forms and exact skin-tone sequences",
      originalEmoji?.forms(for: "🧑‍💻").contains("👩‍💻") == true
      && originalEmoji?.tones(for: "👋").contains { $0.code == "5" && $0.glyph == "👋🏿" } == true
      && originalEmoji?.tones(for: "🤝").contains { $0.code.contains(",") } == true)
check("Emoji parser rejects truncated catalogues and input exceeding its byte cap",
      WMEmojiCatalog.parse(Data("WMEmoji\t1\nc\tsmileys\t😀\t\n".utf8)) == nil
      && WMEmojiCatalog.parse(Data(repeating: 0, count: WMEmojiCatalog.maxBytes + 1)) == nil)

var toolboxOrder = WMToolboxOrder(stored: ["calculator", "bad", "calculator"])
check("Toolbox order accepts one instance of each actionable tool",
      toolboxOrder.stored == ["calculator", "emoji", "cursor", "symbols"])
check("Toolbox field gate keeps only ordinary symbols outside normal fields",
      toolboxOrder.visible(ordinaryField: false) == [.symbols])
toolboxOrder.move(.symbols, earlier: true)
check("Toolbox movement is bounded and survives restoring saved order",
      !toolboxOrder.canMove(.calculator, earlier: true)
      && WMToolboxOrder(stored: toolboxOrder.stored).items == [.calculator, .emoji, .symbols, .cursor])

let transferCodeV1Golden = "267442222222222222222222222229K26PJ24X64"
let transferCodeV1 = WMVisualPresetCode(
    family: .allBlack,
    colors: [.board: WMThemeRGB(red: 0, green: 0, blue: 0),
             .toolbar: WMThemeRGB(red: 30, green: 32, blue: 37)],
    radii: [.key: 0, .popup: 18]
)
check("manual visual code v1 preserves inheritance and exact opaque black and zero corner radius",
      transferCodeV1?.code == transferCodeV1Golden
      && WMVisualPresetCode(code: transferCodeV1Golden) == transferCodeV1
      && transferCodeV1?.colors.count == 2 && transferCodeV1?.radii.count == 2)
check("manual visual code v1 round trips every local preset and role",
      WMThemePreset.allCases.allSatisfy { family in
          let radii = Dictionary(uniqueKeysWithValues: zip(WMThemeShapeRole.allCases, [4, 8, 12, 16, 18]))
          let rgb = WMThemeRGB(red: 255, green: 128, blue: 2)
          let colors = Dictionary(uniqueKeysWithValues: WMThemeColorRole.allCases.map { ($0, rgb) })
          let full = WMVisualPresetCode(family: family, colors: colors, radii: radii)
          let empty = WMVisualPresetCode(family: family, colors: [:], radii: [:])
          return full.flatMap { WMVisualPresetCode(code: $0.code) } == full && full != nil
              && empty.flatMap { WMVisualPresetCode(code: $0.code) } == empty && empty != nil
      })
check("manual visual code validates known version and field bits even with a correct checksum",
      [
        "2A7442222222222222222222222229K26PJ25QWZ", // unsupported version
        "267L42222222222222222222222229K26PJ248CU", // unsupported family
        "267842222222222222222222222229K26PJ24VZN", // reserved role flag
        "267442222222422222222222222229K26PJ25R78", // unused RGB bytes
        "267442222222222222222222222229K26PJ2G746", // unsupported radius step
        "267442222222222222222222222229K26RJ24VSU", // reserved shape bit
      ].allSatisfy { WMVisualPresetCode(code: $0) == nil }
      && WMVisualPresetCode(family: .allBlack, colors: [:], radii: [.key: 19]) == nil)
let transferCodeV1BadGlyphs = [
    "", String(transferCodeV1Golden.dropLast()), transferCodeV1Golden + "2", transferCodeV1Golden + "\n",
    transferCodeV1Golden.lowercased(), "１" + String(transferCodeV1Golden.dropFirst(3)),
    "O" + String(transferCodeV1Golden.dropFirst()), String(repeating: "2", count: 8_192),
]
check("manual visual code requires the canonical ASCII alphabet and fixed size",
      transferCodeV1BadGlyphs.allSatisfy { WMVisualPresetCode(code: $0) == nil })
let transferCodeV1Glyphs = Array(transferCodeV1Golden)
check("manual visual code detects every single glyph error in its reference packet",
      transferCodeV1Glyphs.indices.allSatisfy { position in
          "23456789ABCDEFGHJKLMNPQRSTUVWXYZ".allSatisfy { glyph in
              guard glyph != transferCodeV1Glyphs[position] else { return true }
              var changed = transferCodeV1Glyphs
              changed[position] = glyph
              return WMVisualPresetCode(code: String(changed)) == nil
          }
      })


let editorRed = WMThemeRGB(red: 255, green: 0, blue: 0)
let editorTransparent = WMThemeEditorRGBA(rgb: editorRed, alpha: 128)
check("Android hex lengths and alpha are parsed without dropping transparency",
      WMThemeEditorRGBA.parse("#80FF0000") == .color(editorTransparent)
      && WMThemeEditorRGBA.parse("f00", currentAlpha: 128) == .color(editorTransparent)
      && WMThemeEditorRGBA.parse("ff0000", currentAlpha: 128) == .color(editorTransparent)
      && editorTransparent.opaqueRGB == nil
      && WMThemeEditorRGBA.parse("FFFF0000") == .color(.init(rgb: editorRed, alpha: 255)))
check("editor hex rejects ambiguous and oversized values; v1 storage remains opaque",
      ["FFFF", "  F00", "ＦＦＦ", "ffff00z0", "0000000000000", "##f00"].allSatisfy {
          WMThemeEditorRGBA.parse($0) == .invalid
      } && WMThemeRGB(hex: "#80FF0000") == nil && editorTransparent.hex == "#80FF0000")
check("HSV round trip preserves eight-bit channels for representative colors",
      WMThemeRGB.androidEditorPresets.allSatisfy { WMThemeEditorHSV(rgb: $0).rgb == $0 }
      && WMThemeEditorHSV(rgb: WMThemeRGB(red: 64, green: 64, blue: 64)).rgb
          == WMThemeRGB(red: 64, green: 64, blue: 64))
var editorWheel = WMThemeEditorHSV(rgb: editorRed)
editorWheel.chooseWheel(x: 1, y: 0)
let editorWheelRed = editorWheel.rgb
editorWheel.chooseWheel(x: -2, y: 0)
let editorWheelCyan = editorWheel.rgb
editorWheel.chooseWheel(x: 0, y: 0)
check("wheel preserves brightness and clamps coordinates to the circle",
      editorWheelRed == editorRed && editorWheelCyan == WMThemeRGB(red: 0, green: 255, blue: 255)
      && editorWheel.rgb == WMThemeRGB(red: 255, green: 255, blue: 255))

var visualDraftFixture = WMVisualCodeDraft()
for char in "0oIO1_" { visualDraftFixture.append(char) }
check("manual visual input filters invalid glyphs without touching host text",
      visualDraftFixture.text.isEmpty && visualDraftFixture.preview == nil)
for char in transferCodeV1Golden + "2" { visualDraftFixture.append(char) }
check("manual visual input caps at 40 and formats without changing the validated draft",
      visualDraftFixture.text == transferCodeV1Golden && visualDraftFixture.preview == transferCodeV1
      && WMVisualCodeDraft.groups(visualDraftFixture.text).count == 8)
visualDraftFixture.backspace()
check("manual input edit invalidates the preview", visualDraftFixture.preview == nil)

let legacyVisual = WMStoredVisualPreset(
    family: .pitchBlack,
    colors: WMThemeOverrides(stored: ["letters": "lavender"]),
    shapes: WMThemeShapeOverrides(stored: ["popup": 8]))
check("wire converts a legacy swatch without altering the editor snapshot",
      legacyVisual.wire?.colors[.letters]?.hex == "#D2BCFA"
      && legacyVisual.colors.stored["letters"] == "lavender")
let visualHome = FileManager.default.temporaryDirectory.appendingPathComponent("wm-visual-test-" + UUID().uuidString)
do {
    defer { try? FileManager.default.removeItem(at: visualHome) }
    let store = WMVisualCodeStore(applicationSupport: visualHome)
    let importCandidate = transferCodeV1!
    var visual = WMVisualCodeRecord(active: legacyVisual)
    let empty = try store.load()
    check("generating and previewing do not persist or mutate legacy appearance",
          empty == nil && visual.previous == nil && visual.active == legacyVisual)
    visual.confirm(importCandidate)
    try store.save(visual)
    let loaded = try store.load()
    check("confirm stores active and prior visual appearance together",
          loaded?.active.wire == importCandidate && loaded?.previous == legacyVisual)
    visual.confirm(importCandidate) // no-op import preserves the undo slot
    visual.edited(WMStoredVisualPreset(family: .forest, colors: WMThemeOverrides(), shapes: WMThemeShapeOverrides()))
    try store.save(visual)
    let edited = try store.load()
    check("legacy editor changes write the authoritative file without losing undo",
          edited?.active.family == .forest && edited?.previous == legacyVisual)
    visual.restore()
    try store.save(visual)
    let restored = try store.load()
    check("restore consumes undo and preserves original swatch and inherited radius exactly",
          restored?.active == legacyVisual && restored?.previous == nil)
    let visualFile = visualHome.appendingPathComponent("WM-VisualPreset/visual-preset.json")
    let savedBytes = try Data(contentsOf: visualFile)
    var invalidJSON = try JSONSerialization.jsonObject(with: savedBytes) as! [String: Any]
    invalidJSON["version"] = 99
    let invalidBytes = try JSONSerialization.data(withJSONObject: invalidJSON)
    let invalidRecord = try JSONDecoder().decode(WMVisualCodeRecord.self, from: invalidBytes)
    let invalidWrite: Void? = try? store.save(invalidRecord)
    let afterInvalidWrite = try Data(contentsOf: visualFile)
    check("an invalid replacement leaves the previous visual file byte-for-byte intact",
          invalidWrite == nil && afterInvalidWrite == savedBytes)
    try Data("{".utf8).write(to: visualFile)
    let parsedMalformed = try? store.load()
    try Data(repeating: 65, count: WMVisualCodeStore.maxBytes + 1).write(to: visualFile)
    check("visual file rejects malformed or overlong records", parsedMalformed == nil && (try? store.load()) == nil)
} catch {
    check("local visual store did not throw", false)
}

let editorPresets = WMThemeRGB.androidEditorPresets.map(\.hex)
check("RGB editor palette matches the 21 Android swatches in order",
      editorPresets == [
        "#4C8DF6", "#3B82C4", "#00897B", "#3E8E5A", "#7CB342",
        "#F9A825", "#E07B39", "#CE4257", "#B84A8E", "#8E5AC8",
        "#5C6BC0", "#7A8699", "#6D4C41", "#546E7A", "#37393F",
        "#FFFFFF", "#DDDDE2", "#9A9AA2", "#505057", "#202024", "#000000"
      ])

var editedRGB = WMThemeOverrides(stored: ["board": "#0a102f", "letters": "amber", "enter": "#FFFFFF00", "unknown": "#AABBCC"])
check("RGB imports exactly three opaque channels and serializes canonical uppercase",
      editedRGB.stored == ["board": "#0A102F", "letters": "amber"]
      && WMThemeRGB(hex: "#A0B!00") == nil && WMThemeRGB(hex: "#F") == nil)
editedRGB.setCustomRGB(WMThemeRGB(red: 255, green: 255, blue: 255), for: .letters)
check("RGB is applied per role without changing another role or swatches",
      editedRGB.label(for: .letters) == "#FFFFFF" && editedRGB.label(for: .board) == "#0A102F"
      && editedRGB.customRGB(for: .letters)?.usesDarkInk == true
      && editedRGB.customRGB(for: .board)?.usesDarkInk == false)
editedRGB.reset(.board)
editedRGB.cycle(.letters)
check("RGB reset is scoped and swatch cycling replaces that role's RGB",
      editedRGB.stored == ["letters": "blue"] && editedRGB.customRGB(for: .letters) == nil)

let searchBytes = try? Data(contentsOf: URL(fileURLWithPath: "Keyboard/WMEmojiSearch.tsv"))
let emojiIndex = searchBytes.flatMap(WMEmojiSearch.parse)

// Synthetic catalogue: numerous low-priority matches arrive before the
// highest-priority terms. Results must still be source-stable within ranks.
let syntheticSearchGlyphs = (0..<WMEmojiCatalog.catalogCount).compactMap {
    UnicodeScalar(0xE000 + $0).map { String($0) }
}
let syntheticSearchRows = syntheticSearchGlyphs.enumerated().map { index, glyph in
    let name = index >= syntheticSearchGlyphs.count - 20 ? "face"
        : (index >= syntheticSearchGlyphs.count - 100 ? "face shape" : "round face")
    return "\(glyph)\tcategory\t\t\t\t\(name)"
}
let syntheticSearchInput = ["# emoji\tcategory\ten keywords\tbn keywords\tparent\tname"] + syntheticSearchRows
let syntheticSearchIndex = WMEmojiSearch.parse(Data(syntheticSearchInput.joined(separator: "\n").utf8))
let expectedLatePriority = Array(syntheticSearchGlyphs.suffix(20))
    + Array(syntheticSearchGlyphs.suffix(100).prefix(28))
check("Offline emoji search evicts lower ranks and preserves source order across a full catalogue",
      syntheticSearchIndex?.matches("face") == expectedLatePriority)
check("Offline emoji search ranks exact source names ahead of keyword hits",
      emojiIndex?.matches("cat").first == "🐈" && emojiIndex?.matches("  CAT  ").first == "🐈")
check("Offline emoji search handles a Spanish alias and preserves an exact sequence",
      emojiIndex?.matches("gato").contains("🐈") == true && emojiIndex?.matches("#️⃣") == ["#️⃣"])
check("Offline emoji search rejects oversized queries and caps results",
      emojiIndex?.matches(String(repeating: "a", count: WMEmojiSearch.queryLimit + 1)).isEmpty == true
      && emojiIndex.map { $0.matches("face").count <= WMEmojiSearch.resultLimit } == true)


do {
    let local = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: local) }
    let store = WMPersonalEntryStore(applicationSupport: local)
    let inactive = try store.load()
    check("Personal entries have no default consent or directory", inactive == nil
          && !FileManager.default.fileExists(atPath: local.path))
    var catalog = try store.enable()
    try catalog.add(.word, key: "cafe\u{0301}")
    try catalog.add(.shortcut, key: "sal1", phrase: "Hola de prueba.")
    check("Personal entries reject normalized duplicates without replacing text",
          (try? catalog.add(.word, key: "CAFÉ")) == nil
          && (try? catalog.add(.shortcut, key: "SAL1", phrase: "Otro")) == nil)
    try store.save(catalog)
    let loaded = try store.load()
    check("Personal entries round trip and preview only exact shortcut",
          loaded?.entries.map(\.key) == ["café", "sal1"]
          && loaded?.preview(for: "SAL1") == "Hola de prueba."
          && loaded?.preview(for: "sal") == nil)
    check("Personal entries reject control, excess text and unsupported shortcut keys",
          (try? catalog.add(.shortcut, key: "test", phrase: "uno\ndos")) == nil
          && (try? catalog.add(.shortcut, key: "test", phrase: String(repeating: "a", count: 257))) == nil
          && (try? catalog.add(.shortcut, key: "ñ", phrase: "válido")) == nil)
    var full = WMPersonalEntries()
    for i in 0..<WMPersonalEntries.entryLimit { try full.add(.shortcut, key: "t\(i)", phrase: "ficticio") }
    check("Personal entries cap combined storage at 64", (try? full.add(.word, key: "extra")) == nil)
    if let id = catalog.entries.first?.id { catalog.delete(id: id) }
    try store.save(catalog)
    let shortened = try store.load()
    check("Personal entry removal persists without deleting other entries", shortened?.entries.count == 1)
    let file = local.appendingPathComponent("WM-PersonalEntries/entries.json")
    try Data(repeating: 88, count: WMPersonalEntries.byteLimit + 1).write(to: file)
    var damaged = false
    do { _ = try store.load() } catch WMPersonalEntries.Failure.damaged { damaged = true }
    check("Personal entries reject oversized local files", damaged)
    try store.disableAndErase()
    try store.disableAndErase()
    let disabled = try store.load()
    check("Revocation erases data and stale saves cannot recreate it", disabled == nil
          && !FileManager.default.fileExists(atPath: file.path) && (try? store.save(catalog)) == nil)
} catch {
    check("Personal entry filesystem smoke test", false)
}


do {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("wm-lexicon-scopes-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let app = WMPersonalEntryStore(applicationSupport: root)
    let keyboard = WMPersonalEntryStore(applicationSupport: root, scope: .keyboardExtension)
    var fromApp = try app.enable()
    try fromApp.add(.word, key: "ficticio")
    try app.save(fromApp)
    let disabled = try keyboard.load()
    check("Extension opt-in and path are independent from the app", disabled == nil)
    var fromKeyboard = try keyboard.enable()
    try fromKeyboard.add(.shortcut, key: "demo1", phrase: "Mensaje de prueba.")
    try keyboard.save(fromKeyboard)
    let phrase = try keyboard.load()?.preview(for: "DEMO1")
    let appKeys = try app.load()?.entries.map(\.key)
    check("Extension shortcut survives file readback without altering app entries",
          phrase == "Mensaje de prueba." && appKeys == ["ficticio"])
    try keyboard.disableAndErase()
    let revoked = try keyboard.load()
    let appStillEnabled = try app.load() != nil
    check("Revocation does not affect app and stale writes cannot restore extension consent",
          revoked == nil && (try? keyboard.save(fromKeyboard)) == nil && appStillEnabled)
} catch {
    check("Extension lexicon persistence smoke test", false)
}

do {
    var selectionReads = 0
    func selection(_ value: String?) -> String? {
        selectionReads += 1
        return value
    }
    let allowed = WMPersonalEntries.allowsExplicitUse(normal: true, secure: false, selected: selection(""))
    let unknown = WMPersonalEntries.allowsExplicitUse(normal: true, secure: false, selected: selection(nil))
    let selected = WMPersonalEntries.allowsExplicitUse(normal: true, secure: false, selected: selection("ficticio"))
    check("Explicit lexicon insertion requires a reported empty selection",
          allowed && !unknown && !selected && selectionReads == 3)
    let privateField = WMPersonalEntries.allowsExplicitUse(normal: true, secure: true, selected: selection(""))
    let unknownTraits = WMPersonalEntries.allowsExplicitUse(normal: true, secure: nil, selected: selection(""))
    let specialField = WMPersonalEntries.allowsExplicitUse(normal: false, secure: false, selected: selection(""))
    check("Restricted or unknown field traits deny insertion without querying selection",
          !privateField && !unknownTraits && !specialField && selectionReads == 3)
}

do {
    let document = UUID()
    let other = UUID()
    var fence = WMPersonalSessionFence(document: document)
    let issued = fence.action
    check("Personal session requires the same document, visible window, and known ordinary traits",
          fence.accepts(issued, document: document, visible: true, normal: true)
          && !fence.accepts(issued, document: other, visible: true, normal: true)
          && !fence.accepts(issued, document: document, visible: false, normal: true)
          && !fence.accepts(issued, document: document, visible: true, normal: false))
    fence.renewActions()
    check("Re-render revokes every stale personal panel action",
          !fence.accepts(issued, document: document, visible: true, normal: true)
          && fence.accepts(fence.action, document: document, visible: true, normal: true))
    let reopened = WMPersonalSessionFence(document: document)
    check("Closing and reopening the same document does not revive an old action",
          !reopened.accepts(fence.action, document: document, visible: true, normal: true))
}

let memoryPlanning = WMAIMemoryBudget.Request(weightsBytes: 1000, kvBytesPerToken: 8,
    fixedBytes: 120, budgetBytes: 1200, modelContextTokens: 128, promptTokens: 7, reserveOutputTokens: 3)
func memoryRefusal(_ change: (inout WMAIMemoryBudget.Request) -> Void) -> WMAIMemoryBudget.Refusal? {
    var request = memoryPlanning
    change(&request)
    do { _ = try WMAIMemoryBudget.plan(request); return nil }
    catch { return error as? WMAIMemoryBudget.Refusal }
}
check("app AI planning preserves prompt and output reserve at the exact byte bound",
      (try? WMAIMemoryBudget.plan(memoryPlanning)) == .init(requiredContextTokens: 10, estimatedBytes: 1200))
check("app AI planning refuses missing KV or fixed cost without guessing",
      memoryRefusal { $0.kvBytesPerToken = 0 } == .invalidMetadata
      && memoryRefusal { $0.fixedBytes = 0 } == .invalidMetadata)
check("app AI planning refuses one byte less without silently shortening the prompt",
      memoryRefusal { $0.budgetBytes = 1199 } == .exceedsBudget
      && memoryRefusal { $0.modelContextTokens = 9 } == .exceedsModelContext)
check("app AI planning refuses overflow without constructing a session",
      memoryRefusal { $0.promptTokens = Int.max } == .exceedsModelContext
      && memoryRefusal { $0.kvBytesPerToken = Int.max } == .exceedsBudget
      && memoryRefusal { $0.weightsBytes = Int.max; $0.budgetBytes = Int.max } == .exceedsBudget)

var toolboxSubset = WMToolboxOrder()
check("toolbox subset reorder preserves hidden and pinned slots",
      toolboxSubset.rearrange(visible: [.emoji, .cursor], arranged: [.cursor, .emoji])
      && toolboxSubset.items == [.cursor, .calculator, .emoji, .symbols])
let orderBeforeStaleRequest = toolboxSubset.items
check("toolbox subset reorder rejects stale or duplicate positions",
      !toolboxSubset.rearrange(visible: [.emoji, .cursor], arranged: [.cursor, .emoji])
      && !toolboxSubset.rearrange(visible: [.cursor, .emoji], arranged: [.emoji, .emoji])
      && toolboxSubset.items == orderBeforeStaleRequest)

let defaultHints = WMKeyHintStyle.restore(position: nil, size: nil)
check("key hints preserve the legacy default", defaultHints.position == .topEnd && defaultHints.size.points == 8.5)
let invalidHints = WMKeyHintStyle.restore(position: "untrusted", size: "large")
check("key hints reject invalid stored positions independently", invalidHints.position == .topEnd && invalidHints.size.points == 10)
let restoredHints = WMKeyHintStyle.restore(position: "bottomStart", size: "invalid")
check("key hints reject invalid stored sizes independently", restoredHints.position == .bottomStart && restoredHints.size == .standard)
let hintBox = CGSize(width: 30, height: 40)
let hintGlyph = CGSize(width: 6.1, height: 10.1)
for (position, x, y) in [(WMKeyHintStyle.Position.topEnd, 19.0, 1.0), (.bottomEnd, 19, 28),
                          (.topStart, 4, 1), (.bottomStart, 4, 28), (.topCenter, 11.5, 1), (.bottomCenter, 11.5, 28)] {
    let hint = WMKeyHintStyle(position: position).frame(keySize: hintBox, hintSize: hintGlyph, primary: .zero)
    check("key hint stays inside the key: " + position.rawValue, hint == CGRect(x: x, y: y, width: 7, height: 11))
}
check("key hint yields to the primary glyph", defaultHints.frame(keySize: hintBox, hintSize: hintGlyph,
      primary: CGRect(x: 12, y: 10, width: 8, height: 13)) == nil)
check("key hint keeps a clear corner", defaultHints.frame(keySize: hintBox, hintSize: hintGlyph,
      primary: CGRect(x: 10, y: 15, width: 8, height: 13)) != nil)
check("key hint rejects insufficient size and nonfinite values",
      defaultHints.frame(keySize: CGSize(width: 12, height: 14), hintSize: hintGlyph, primary: .zero) == nil
      && defaultHints.frame(keySize: CGSize(width: CGFloat.infinity, height: 40), hintSize: hintGlyph, primary: .zero) == nil)
check("key hint position cycles through all six options",
      Set(WMKeyHintStyle.Position.allCases.map { $0.next }).count == 6
      && WMKeyHintStyle.Position.bottomCenter.next == .topEnd)
check("key hint size cycles back to the legacy default", WMKeyHintStyle.Size.standard.next.next.next == .standard)

let total = cases.count + extraCount
print("\(total - failures)/\(total) passed; \(failures) failed")
exit(failures == 0 ? 0 : 1)
