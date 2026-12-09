@main
struct ProductionBridgeTests {
    static func main() {
        precondition(WMNativeSuggestions.available, "AOSP corpus unavailable")
        let complete = WMNativeSuggestions.candidates(for: "graci")
        precondition(complete.contains("gracias") && complete.count <= 3)
        precondition(WMNativeSuggestions.candidates(for: "Maña").contains("Mañana"))
        precondition(WMNativeSuggestions.candidates(for: "café", correctionsOnly: true).isEmpty)
        let unique = WMNativeSuggestions.candidates(for: "gracais", correctionsOnly: true)
        precondition(WMSuggestionPolicy.conservativeCorrection("gracais", candidates: unique) == "gracias")
        let ambiguous = WMNativeSuggestions.candidates(for: "graicas", correctionsOnly: true)
        precondition(WMSuggestionPolicy.conservativeCorrection("graicas", candidates: ambiguous) == nil)
        precondition(WMSuggestionPolicy.token(before: "prueba@example", after: "", selection: nil) == nil)
        print("PASS: production Swift adapter, original corpus and conservative autocorrect")
    }
}
