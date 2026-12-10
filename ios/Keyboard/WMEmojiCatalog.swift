import Foundation

/// Stable original category IDs/order; labels are localized for WM-iOS.
enum WMEmojiCategory: String, CaseIterable {
    case smileys, people, animals, nature, food, travel, activities, objects, symbols, flags

    var display: (icon: String, label: String) {
        switch self {
        case .smileys: return ("😀", "Caras")
        case .people: return ("👋", "Personas")
        case .animals: return ("🐵", "Animales")
        case .nature: return ("💐", "Naturaleza")
        case .food: return ("🍇", "Comida")
        case .travel: return ("🌍", "Viajes")
        case .activities: return ("🎃", "Actividades")
        case .objects: return ("👓", "Objetos")
        case .symbols: return ("🏧", "Símbolos")
        case .flags: return ("🏁", "Banderas")
        }
    }
}

struct WMEmojiCatalog {
    struct Tone {
        let code: String
        let glyph: String
    }

    static let maxBytes = 128 * 1024
    static let catalogCount = 1_923
    static let toneCount = 2_040
    static let bundled: WMEmojiCatalog = {
        guard let url = Bundle.main.url(forResource: "WMEmojiData", withExtension: "tsv"),
              let file = try? FileHandle(forReadingFrom: url) else { return fallback }
        defer { try? file.close() }
        guard let bytes = try? file.read(upToCount: maxBytes + 1), let catalog = parse(bytes) else {
            return fallback
        }
        return catalog
    }()

    private let grid: [WMEmojiCategory: [String]]
    private let children: [String: [String]]
    private let skinTones: [String: [Tone]]

    func bases(in category: WMEmojiCategory) -> [String] { grid[category] ?? [] }
    func forms(for base: String) -> [String] { children[Self.matchKey(base)] ?? [] }
    func tones(for base: String) -> [Tone] { skinTones[Self.matchKey(base)] ?? [] }

    static func parse(_ bytes: Data) -> WMEmojiCatalog? {
        guard !bytes.isEmpty, bytes.count <= maxBytes, let text = String(data: bytes, encoding: .utf8) else { return nil }
        var lines = text.split(separator: "\n").makeIterator()
        guard lines.next() == "WMEmoji\t1" else { return nil }
        var grid: [WMEmojiCategory: [String]] = [:]
        var children: [String: [String]] = [:]
        var allForms = Set<String>()
        var gridKeys = Set<String>()
        var skinTones: [String: [Tone]] = [:]
        var toneKeys = Set<String>()
        var toneGlyphs = Set<String>()
        var tonesSeen = false
        while let line = lines.next() {
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == 4 else { return nil }
            switch fields[0] {
            case "c":
                guard !tonesSeen, let category = WMEmojiCategory(rawValue: String(fields[1])),
                      validGlyph(fields[2]), fields[3].isEmpty || validGlyph(fields[3]) else { return nil }
                let glyph = String(fields[2])
                let key = matchKey(glyph)
                guard allForms.count < catalogCount, allForms.insert(key).inserted else { return nil }
                if fields[3].isEmpty {
                    grid[category, default: []].append(glyph)
                    gridKeys.insert(key)
                } else {
                    children[matchKey(String(fields[3])), default: []].append(glyph)
                }
            case "v":
                tonesSeen = true
                guard validGlyph(fields[1]), validGlyph(fields[3]), validTone(fields[2]) else { return nil }
                let key = matchKey(String(fields[1]))
                let glyph = String(fields[3])
                let code = String(fields[2])
                guard toneKeys.count < toneCount, allForms.contains(key),
                      !allForms.contains(matchKey(glyph)), toneGlyphs.insert(glyph).inserted,
                      toneKeys.insert(key + "\t" + code).inserted else { return nil }
                skinTones[key, default: []].append(Tone(code: code, glyph: glyph))
            default:
                return nil
            }
        }
        guard allForms.count == catalogCount, toneKeys.count == toneCount,
              grid.count == WMEmojiCategory.allCases.count, children.keys.allSatisfy(gridKeys.contains) else { return nil }
        return WMEmojiCatalog(grid: grid, children: children, skinTones: skinTones)
    }

    private static func validGlyph(_ value: Substring) -> Bool {
        let scalarCount = value.unicodeScalars.count
        guard (1...64).contains(value.utf8.count), scalarCount <= 16 else { return false }
        for scalar in value.unicodeScalars {
            let allowedASCIIKeycap = scalar.value == 35 || scalar.value == 42 || (48...57).contains(scalar.value)
            guard (scalar.value >= 0xA9 || allowedASCIIKeycap),
                  !CharacterSet.whitespacesAndNewlines.contains(scalar) else { return false }
        }
        return true
    }

    private static func validTone(_ value: Substring) -> Bool {
        let numbers = value.split(separator: ",", omittingEmptySubsequences: false)
        return (1...2).contains(numbers.count) && numbers.allSatisfy { s in
            s.utf8.count == 1 && s.utf8.first.map { (49...53).contains($0) } == true
        }
    }

    private static func matchKey(_ glyph: String) -> String {
        glyph.replacingOccurrences(of: "\u{FE0F}", with: "")
    }

    private static let fallback = WMEmojiCatalog(grid: [
        .smileys: ["😀", "😃", "😂", "😊", "❤️"], .people: ["👋", "👍", "🙏"], .animals: ["🐵", "🐶", "🐱"],
        .nature: ["💐", "🌸", "🌱"], .food: ["🍇", "🍎", "🍞"], .travel: ["🌍", "🚕", "✈️"],
        .activities: ["🎃", "🎉", "⚽"], .objects: ["👓", "💻", "📱"], .symbols: ["🏧", "✅", "❌"],
        .flags: ["🏁", "🚩", "🇨🇱"]
    ], children: [:], skinTones: [:])
}
