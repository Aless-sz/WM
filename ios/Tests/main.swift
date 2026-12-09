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
print("\(cases.count - failures)/\(cases.count) passed; \(failures) failed")
exit(failures == 0 ? 0 : 1)
