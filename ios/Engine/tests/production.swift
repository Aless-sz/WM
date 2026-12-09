@main
struct ProductionBridgeTests {
    static func main() {
        precondition(WMNativeSuggestions.available, "AOSP corpus unavailable")
        precondition(WMNativeSuggestions.available(for: .english) && WMNativeSuggestions.available(for: .french))
        precondition(WMNativeSuggestions.candidates(for: "Helicopt", language: .english).contains("Helicopter"))
        precondition(WMNativeSuggestions.candidates(for: "Écol", language: .french).contains("École"))
        precondition(WMNativeSuggestions.candidates(for: "écol", language: .english).isEmpty)
        precondition(WMNativeSuggestions.candidates(for: "école", language: .french, correctionsOnly: true).isEmpty)
        print("PASS: original English and French production dictionaries over Swift/Rust ABI")
        let complete = WMNativeSuggestions.candidates(for: "graci")
        precondition(complete.contains("gracias") && complete.count <= 3)
        precondition(WMNativeSuggestions.candidates(for: "Maña").contains("Mañana"))
        precondition(WMNativeSuggestions.candidates(for: "café", correctionsOnly: true).isEmpty)
        let unique = WMNativeSuggestions.candidates(for: "gracais", correctionsOnly: true)
        precondition(WMSuggestionPolicy.conservativeCorrection("gracais", candidates: unique) == "gracias")
        let ambiguous = WMNativeSuggestions.candidates(for: "graicas", correctionsOnly: true)
        precondition(WMSuggestionPolicy.conservativeCorrection("graicas", candidates: ambiguous) == nil)
        precondition(WMSuggestionPolicy.token(before: "prueba@example", after: "", selection: nil) == nil)
        let centers = ["qwertyuiop", "asdfghjklñ", "zxcvbnm"].enumerated().flatMap { row, names in
            names.enumerated().map { column, name in
                WMNativeGlide.Key(x: 20 + (Float(column) + 0.45 * Float(row)) * 40,
                                  y: 20 + Float(row) * 46, label: String(name))
            }
        }
        let waypoints = "hola".map { glyph in centers.first { $0.label == String(glyph) }! }
        var stroke = [WMGlidePoint]()
        for index in 0..<(waypoints.count - 1) {
            let a = waypoints[index], b = waypoints[index + 1]
            for step in 0..<6 {
                let fraction = Float(step) / 6
                stroke.append(WMGlidePoint(x: a.x + (b.x - a.x) * fraction, y: a.y + (b.y - a.y) * fraction,
                                           elapsedMilliseconds: UInt32(stroke.count * 20)))
            }
        }
        let end = waypoints.last!
        stroke.append(WMGlidePoint(x: end.x, y: end.y, elapsedMilliseconds: UInt32(stroke.count * 20)))
        let glide = WMNativeGlide.suggestions(points: stroke, centers: centers, width: 40)
        precondition(!glide.isEmpty && glide.count <= 3, "Original Rust glide returned no valid candidates")
        precondition(WMNativeGlide.suggestions(points: stroke, centers: centers + [centers[0]], width: 40).isEmpty)
        print("PASS: native Rust glide called from Swift on a synthetic spatial trajectory")
        print("PASS: production Swift adapter, original corpus and conservative autocorrect")
    }
}
