import Foundation

/// App-only rehearsal of the existing LatAm symbol pages. These edits never
/// enter the saved letters library or run on the keyboard extension.
struct WMDraftSymbols {
    enum Layer: String, CaseIterable, Identifiable {
        case numbers, symbols, special
        var id: Self { self }
        var title: String {
            switch self {
            case .numbers: return "Números"
            case .symbols: return "Símbolos"
            case .special: return "Especiales"
            }
        }

        fileprivate var source: [[WMKeyboardLanguage.SymbolKey]] {
            switch self {
            case .numbers:
                return [WMKeyboardLanguage.digitRow]
            case .symbols:
                return WMKeyboardLanguage.esLatam.symbolGrid(extended: false, numberRow: false)
            case .special:
                return WMKeyboardLanguage.esLatam.symbolGrid(extended: true, numberRow: false)
            }
        }
    }

    struct Address: Hashable {
        let layer: Layer
        let row: Int
        let column: Int
    }

    enum Refusal: Error, Equatable { case invalidAddress, stale, invalidAlternate }
    static let maximumAlternates = 12
    private var overrides: [Address: [String]] = [:]
    private(set) var revision = UUID()

    func rows(for layer: Layer) -> [[WMKeyboardLanguage.SymbolKey]] {
        layer.source.enumerated().map { row, keys in
            keys.enumerated().map { column, key in
                let address = Address(layer: layer, row: row, column: column)
                return .init(key.title, overrides[address] ?? key.holds)
            }
        }
    }

    func key(at address: Address) -> WMKeyboardLanguage.SymbolKey? {
        guard let original = originalKey(at: address) else { return nil }
        return .init(original.title, overrides[address] ?? original.holds)
    }

    mutating func setAlternates(_ values: [String], at address: Address, expecting expected: UUID) throws {
        guard revision == expected else { throw Refusal.stale }
        guard let original = originalKey(at: address) else { throw Refusal.invalidAddress }
        guard values.count <= Self.maximumAlternates, values.allSatisfy(Self.validAlternate) else {
            throw Refusal.invalidAlternate
        }
        let normalized = values.map { $0.precomposedStringWithCanonicalMapping }
        guard Set(normalized).count == normalized.count, !normalized.contains(original.title) else {
            throw Refusal.invalidAlternate
        }
        let current = overrides[address] ?? original.holds
        guard normalized != current else { return }
        overrides[address] = normalized == original.holds ? nil : normalized
        revision = UUID()
    }

    mutating func reset(_ layer: Layer) {
        let filtered = overrides.filter { $0.key.layer != layer }
        guard filtered.count != overrides.count else { return }
        overrides = filtered
        revision = UUID()
    }

    private func originalKey(at address: Address) -> WMKeyboardLanguage.SymbolKey? {
        let rows = address.layer.source
        guard rows.indices.contains(address.row), rows[address.row].indices.contains(address.column) else { return nil }
        return rows[address.row][address.column]
    }

    private static func validAlternate(_ value: String) -> Bool {
        value.utf8.count <= 24 && value.count == 1 && value.unicodeScalars.allSatisfy {
            !CharacterSet.controlCharacters.contains($0) && !CharacterSet.whitespacesAndNewlines.contains($0)
        }
    }
}
