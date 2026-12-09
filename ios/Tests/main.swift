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

let total = cases.count + extraCount
print("\(total - failures)/\(total) passed; \(failures) failed")
exit(failures == 0 ? 0 : 1)
