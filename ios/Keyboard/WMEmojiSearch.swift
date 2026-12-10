import Foundation

/// Exact bundled glyphs and names; normalized text serves search only.
struct WMEmojiSearch {
    static let queryLimit = 32
    static let resultLimit = 48
    static let byteLimit = 512 * 1024

    private struct Entry {
        let glyph: String
        let sequence: String
        let name: String
        let keywords: [String]
    }
    private let entries: [Entry]

    static let bundled: WMEmojiSearch? = {
        guard let url = Bundle.main.url(forResource: "WMEmojiSearch", withExtension: "tsv"),
              let file = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? file.close() }
        guard let bytes = try? file.read(upToCount: byteLimit + 1) else { return nil }
        return parse(bytes)
    }()

    static func parse(_ bytes: Data) -> WMEmojiSearch? {
        guard bytes.count <= byteLimit, let text = String(data: bytes, encoding: .utf8) else { return nil }
        var lines = text.split(separator: "\n").makeIterator()
        guard lines.next() == "# emoji\tcategory\ten keywords\tbn keywords\tparent\tname" else { return nil }
        var entries: [Entry] = []
        var seen = Set<String>()
        while let row = lines.next() {
            let fields = row.split(separator: "\t", omittingEmptySubsequences: false)
            guard fields.count == 6, entries.count < WMEmojiCatalog.catalogCount,
                  (1...64).contains(fields[0].utf8.count),
                  (1...240).contains(fields[5].utf8.count),
                  fields[2].utf8.count <= 2048, fields[3].utf8.count <= 2048 else { return nil }
            let glyph = String(fields[0])
            let sequence = matchSequence(glyph)
            guard seen.insert(sequence).inserted else { return nil }
            let keywords = fields[2...3].flatMap { $0.split(separator: ",").map { fold(String($0)) } }
            entries.append(Entry(glyph: glyph, sequence: sequence, name: fold(String(fields[5])),
                                 keywords: keywords + (spanishAliases[glyph] ?? [])))
        }
        return entries.count == WMEmojiCatalog.catalogCount ? WMEmojiSearch(entries: entries) : nil
    }

    func matches(_ input: String) -> [String] {
        guard input.count <= Self.queryLimit, input.utf8.count <= Self.queryLimit * 4 else { return [] }
        let term = Self.fold(input)
        guard !term.isEmpty else { return [] }
        let sequence = Self.matchSequence(input.trimmingCharacters(in: .whitespacesAndNewlines))
        if let exact = entries.first(where: { $0.sequence == sequence }) { return [exact.glyph] }
        guard term.count >= 2 else { return [] }

        let words = term.split(separator: " ")
        // Keep one bounded top-K, sorted by rank and then source order.
        // A later equal-rank hit must never evict an earlier one.
        var best: [(rank: Int, glyph: String)] = []
        best.reserveCapacity(Self.resultLimit)
        for row in entries {
            let rank: Int
            if row.name == term { rank = 0 }
            else if row.name.hasPrefix(term) { rank = 1 }
            else if row.keywords.contains(term) { rank = 2 }
            else if row.name.contains(term) || row.keywords.contains(where: { $0.hasPrefix(term) }) { rank = 3 }
            else if words.count > 1, words.allSatisfy({ word in
                row.name.contains(word) || row.keywords.contains(where: { $0.hasPrefix(word) })
            }) { rank = 4 }
            else { continue }
            if best.count == Self.resultLimit {
                guard let worst = best.last, rank < worst.rank else { continue }
                best.removeLast()
            }
            let hit = (rank: rank, glyph: row.glyph)
            if let last = best.last, rank < last.rank,
               let index = best.firstIndex(where: { $0.rank > rank }) {
                best.insert(hit, at: index)
            } else {
                best.append(hit)
            }
        }
        return best.map(\.glyph)
    }

    private static func matchSequence(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{FE0F}", with: "")
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    // A few explicit offline Spanish aliases; all other terms come from Android.
    private static let spanishAliases: [String: [String]] = [
        "😀": ["feliz", "sonrisa", "cara"], "😂": ["risa", "lagrimas", "llorar"],
        "❤️": ["corazon", "amor", "rojo"], "👋": ["hola", "saludo", "mano"],
        "👍": ["pulgar", "bien"], "🐈": ["gato", "mascota"], "🐕": ["perro", "mascota"],
        "🍎": ["manzana", "fruta"], "🍕": ["pizza", "comida"], "🚗": ["auto", "coche", "carro"],
        "✈️": ["avion", "viaje"], "🇨🇱": ["chile", "bandera chilena"],
        "🌈": ["arcoiris", "arco iris"], "☀️": ["sol"], "🌧️": ["lluvia"],
        "💻": ["computador", "ordenador", "portatil"], "🎉": ["fiesta", "felicidades"],
        "⚽": ["futbol", "pelota"], "🏠": ["casa", "hogar"]
    ]
}
