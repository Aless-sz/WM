import Foundation

/// Editable LatAm symbol layers for the app-only draft library. Neither edits
/// nor draft files are loaded or applied by the keyboard extension.
struct WMDraftSymbols {
    enum Layer: String, CaseIterable, Identifiable, Codable {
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

    struct Address: Hashable, Codable {
        let layer: Layer
        let row: Int
        let column: Int
    }

    enum Refusal: Error, Equatable { case invalidAddress, stale, invalidAlternate, invalidArchive }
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

extension WMDraftSymbols {
    struct BaseIdentity: Codable, Equatable {
        struct Cell: Codable, Equatable {
            let title: Data
            let holds: [Data]
        }

        struct Page: Codable, Equatable {
            let layer: Layer
            let rows: [[Cell]]
        }

        let revision: Int
        let pages: [Page]
    }

    // Exact bytes retain distinctions Swift's canonical equivalence would
    // collapse. The manifest gates compatibility; it is not authentication.
    static let baseIdentity = BaseIdentity(revision: 1, pages: Layer.allCases.map { layer in
        BaseIdentity.Page(layer: layer, rows: layer.source.map { row in
            row.map { BaseIdentity.Cell(title: Data($0.title.utf8), holds: $0.holds.map { Data($0.utf8) }) }
        })
    })

    struct Archived: Codable, Equatable {
        struct Cell: Codable, Equatable {
            let address: Address
            let alternates: [String]
        }

        let cells: [Cell]
        static let empty = Self(cells: [])
    }

    var archive: Archived {
        let cells = Layer.allCases.flatMap { layer in
            layer.source.enumerated().flatMap { row, keys in
                keys.indices.compactMap { column -> Archived.Cell? in
                    let address = Address(layer: layer, row: row, column: column)
                    return overrides[address].map { Archived.Cell(address: address, alternates: $0) }
                }
            }
        }
        return Archived(cells: cells)
    }

    static func restore(_ archive: Archived) throws -> Self {
        let cellLimit = baseIdentity.pages.reduce(0) { $0 + $1.rows.reduce(0) { $0 + $1.count } }
        guard archive.cells.count <= cellLimit else { throw Refusal.invalidArchive }
        var draft = Self()
        var seen: Set<Address> = []
        for cell in archive.cells {
            guard seen.insert(cell.address).inserted,
                  let original = draft.originalKey(at: cell.address),
                  cell.alternates != original.holds,
                  cell.alternates.count <= maximumAlternates,
                  cell.alternates.allSatisfy(validAlternate),
                  cell.alternates.allSatisfy({
                      $0.utf8.elementsEqual($0.precomposedStringWithCanonicalMapping.utf8)
                  }) else { throw Refusal.invalidArchive }
            try draft.setAlternates(cell.alternates, at: cell.address, expecting: draft.revision)
        }
        return draft
    }
}
