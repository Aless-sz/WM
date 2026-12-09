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
check("missing after context is refused", WMSuggestionPolicy.token(before: "ca", after: nil, selection: nil) == nil)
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
check("keyboard height setting wraps", WMKeyboardSize.standard.next == .tall && WMKeyboardSize.tall.next == .compact)
let sizedKeyboard = WMKeyboardDimensions(size: .standard, expandedSpacing: true, insetSides: true)
check("narrow keyboard doesn't lose width for side margins", sizedKeyboard.edgeInset(availableWidth: 320) == 4)
check("invalid viewport stays at base margin", sizedKeyboard.edgeInset(availableWidth: .infinity) == 4)
check("roomy keyboard applies selected dimensions", sizedKeyboard.edgeInset(availableWidth: 390) == 10 && sizedKeyboard.columnGap == 6 && sizedKeyboard.rowGap == 7)
check("theme corner editor cycles bounded styles", WMKeyCorners.standard.radius == 10 && WMKeyCorners.square.next.radius == 15)
check("French disables Spanish dictionary", !WMKeyboardLanguage.french.hasLocalDictionary && WMKeyboardLanguage.esLatam.hasLocalDictionary)
check("French AZERTY letter rows match original", WMKeyboardLanguage.frenchRows == ["azertyuiop", "qsdfghjklm", "wxcvbn'"])
check("French holds preserve accented characters", WMKeyboardLanguage.frenchHolds["e"]?.contains("é") == true && WMKeyboardLanguage.frenchHolds["c"]?.contains("ç") == true)
check("extended symbols retain alternate operators", WMKeyboardLanguage.extendedHolds["="]?.contains("≠") == true && WMKeyboardLanguage.extendedSymbolRows[1].contains("€"))
check("offline calculator accepts decimal comma and signed operands", (try? WMQuickCalc.calculate("-1,5", .multiply, "2")) == "-3")
check("offline calculator division returns exact result for sample", (try? WMQuickCalc.calculate("3", .divide, "4")) == "0.75")
check("offline calculator rejects expressions and large input", (try? WMQuickCalc.calculate("1+2", .add, "3")) == nil
      && (try? WMQuickCalc.calculate(String(repeating: "9", count: 19), .add, "1")) == nil)
check("offline calculator guards zero divisor", (try? WMQuickCalc.calculate("5", .divide, "0")) == nil)

let total = cases.count + extraCount
print("\(total - failures)/\(total) passed; \(failures) failed")
exit(failures == 0 ? 0 : 1)
