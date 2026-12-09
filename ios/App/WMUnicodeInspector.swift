struct WMUnicodeInspector {
    struct Entry: Equatable {
        let glyph: String
        let names: [String]
    }

    /// Only entered text; no scanning clipboard/document. Bound before enumeration.
    static func describe(_ text: String) -> [Entry]? {
        guard text.utf8.count <= 512 else { return nil }
        return text.prefix(24).map { cluster in
            Entry(glyph: String(cluster), names: cluster.unicodeScalars.map { scalar in
                let hex = String(scalar.value, radix: 16, uppercase: true)
                return "U+" + String(repeating: "0", count: max(0, 4 - hex.count)) + hex
            })
        }
    }
}
