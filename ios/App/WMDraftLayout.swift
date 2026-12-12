import Foundation

/// App-only draft: never exported to, activated or loaded by the typed-text extension.
struct WMDraftLayout: Equatable {
    enum Action: String, Decodable, CaseIterable, Hashable {
        case shift, delete, symbols, globe = "language_switch", space, enter
    }

    struct Key: Equatable, Identifiable {
        let id: Int
        let label: String
        let action: Action?
        private(set) var widthTicks: Int
        private(set) var alternatives: [String]

        fileprivate init(id: Int, label: String, action: Action?, widthTicks: Int, alternatives: [String]) {
            self.id = id
            self.label = label
            self.action = action
            self.widthTicks = widthTicks
            self.alternatives = alternatives
        }

        fileprivate mutating func setWidth(_ ticks: Int) { widthTicks = ticks }
        fileprivate mutating func setAlternatives(_ candidates: [String]) { alternatives = candidates }
    }

    struct Address: Equatable {
        let row: Int
        let column: Int
    }

    enum Move: Equatable { case left, right, up, down }
    enum Fault: Error, Equatable { case unsupportedAsset, invalidShape, invalidKey, staleEdit, reservedKey }
    static let maxAssetBytes = 32_768
    static let maxAlternatives = 12
    static let movableWidth = 2...6 // half-units
    static let spacingRange = 2...8
    static let heightRange = 36...56

    private(set) var rows: [[Key]]
    private(set) var keyHeight = 44
    private(set) var spacing = 4
    private(set) var revision = UUID()

    private struct Asset: Decodable {
        struct Layout: Decodable {
            struct Layer: Decodable {
                struct Cell: Decodable {
                    struct Role: Decodable { let type: Action }
                    let label: String
                    let width: Double?
                    let action: Role?
                    let longPress: [String]?
                }
                let rows: [[Cell]]
            }
            let id: String
            let layers: [String: Layer]
        }
        let format: String
        let version: Int
        let layout: Layout
    }

    init(asset data: Data) throws {
        guard data.count <= Self.maxAssetBytes else { throw Fault.unsupportedAsset }
        let asset = try JSONDecoder().decode(Asset.self, from: data)
        guard asset.format == "wmkeyboard-layout", asset.version == 1,
              asset.layout.id == "asset_es_latam",
              let source = asset.layout.layers["letters"]?.rows
        else { throw Fault.unsupportedAsset }
        var id = 0
        self.rows = try source.map { row in
            try row.map { cell in
                let ticks = (cell.width ?? 1) * 2
                guard ticks.isFinite, (2...8).contains(ticks), ticks.rounded() == ticks else { throw Fault.invalidKey }
                defer { id += 1 }
                return Key(id: id, label: cell.label, action: cell.action?.type, widthTicks: Int(ticks),
                           alternatives: cell.longPress ?? [])
            }
        }
        try validate()
    }

    func address(of id: Key.ID) -> Address? {
        for (row, keys) in rows.enumerated() {
            if let column = keys.firstIndex(where: { $0.id == id }) { return Address(row: row, column: column) }
        }
        return nil
    }

    func key(_ id: Key.ID) -> Key? {
        guard let at = address(of: id) else { return nil }
        return rows[at.row][at.column]
    }

    /// Destination is a slot before an existing key or immediately after the row.
    /// Same-row slot indexes are resolved before removal, like Android dropLanding.
    mutating func move(_ id: Key.ID, beforeSlot slot: Address, expecting expected: UUID) throws {
        guard revision == expected, let from = address(of: id) else { throw Fault.staleEdit }
        guard rows.indices.contains(slot.row), (0...rows[slot.row].count).contains(slot.column) else { throw Fault.invalidShape }
        let key = rows[from.row][from.column]
        guard key.action == nil else { throw Fault.reservedKey }
        try edit { next in
            next.rows[from.row].remove(at: from.column)
            let column = slot.column - (slot.row == from.row && slot.column > from.column ? 1 : 0)
            next.rows[slot.row].insert(key, at: column)
        }
    }

    func slot(for id: Key.ID, moving direction: Move) -> Address? {
        guard let at = address(of: id), rows[at.row][at.column].action == nil else { return nil }
        switch direction {
        case .left:
            return at.column > 0 ? Address(row: at.row, column: at.column - 1) : nil
        case .right:
            return at.column + 1 < rows[at.row].count ? Address(row: at.row, column: at.column + 2) : nil
        case .up, .down:
            let destination = at.row + (direction == .up ? -1 : 1)
            guard rows.indices.contains(destination) else { return nil }
            return Address(row: destination, column: min(at.column, rows[destination].count))
        }
    }

    mutating func setWidth(_ ticks: Int, for id: Key.ID, expecting expected: UUID) throws {
        guard revision == expected, let at = address(of: id) else { throw Fault.staleEdit }
        guard rows[at.row][at.column].action == nil else { throw Fault.reservedKey }
        guard Self.movableWidth.contains(ticks) else { throw Fault.invalidKey }
        try edit { $0.rows[at.row][at.column].setWidth(ticks) }
    }

    mutating func setAlternatives(_ candidates: [String], for id: Key.ID, expecting expected: UUID) throws {
        guard revision == expected, let at = address(of: id) else { throw Fault.staleEdit }
        guard rows[at.row][at.column].action == nil else { throw Fault.reservedKey }
        guard candidates.count <= Self.maxAlternatives, candidates.allSatisfy(Self.validGlyph) else { throw Fault.invalidKey }
        let normalized = candidates.map { $0.precomposedStringWithCanonicalMapping }
        guard Set(normalized).count == normalized.count else { throw Fault.invalidKey }
        try edit { $0.rows[at.row][at.column].setAlternatives(normalized) }
    }

    mutating func setGeometry(height: Int, spacing: Int, expecting expected: UUID) throws {
        guard revision == expected else { throw Fault.staleEdit }
        try edit { $0.keyHeight = height; $0.spacing = spacing }
    }

    /// This checks draft structure only. There is deliberately no activation API.
    func validate() throws {
        guard rows.count == 4, rows.allSatisfy({ (1...12).contains($0.count) }),
              rows.allSatisfy({ $0.reduce(0) { $0 + $1.widthTicks } <= 32 }),
              Self.heightRange.contains(keyHeight), Self.spacingRange.contains(spacing)
        else { throw Fault.invalidShape }
        let keys = rows.flatMap { $0 }
        guard Set(keys.map(\.id)).count == keys.count,
              keys.allSatisfy({ key in
                  (key.action == .space ? key.label == " " : Self.validLabel(key.label))
                  && (key.action == nil ? Self.movableWidth : 2...8).contains(key.widthTicks)
                  && key.alternatives.count <= Self.maxAlternatives
                  && key.alternatives.allSatisfy(Self.validGlyph)
                  && Set(key.alternatives).count == key.alternatives.count
              }) else { throw Fault.invalidKey }
        let actions = keys.compactMap(\.action)
        guard actions.count == Action.allCases.count, Set(actions) == Set(Action.allCases),
              rows[0].allSatisfy({ $0.action == nil }), rows[1].allSatisfy({ $0.action == nil }),
              Set(rows[2].compactMap(\.action)) == Set([.shift, .delete]),
              Set(rows[3].compactMap(\.action)) == Set([.symbols, .globe, .space, .enter])
        else { throw Fault.invalidShape }
    }

    private static func validGlyph(_ value: String) -> Bool {
        value.utf8.count <= 24 && value.count == 1 && validLabel(value)
    }

    private static func validLabel(_ value: String) -> Bool {
        !value.isEmpty && value.utf8.count <= 24 && value.count <= 5
            && value.unicodeScalars.allSatisfy {
                !CharacterSet.controlCharacters.contains($0) && !CharacterSet.whitespacesAndNewlines.contains($0)
            }
    }

    private mutating func edit(_ edit: (inout Self) -> Void) throws {
        var next = self
        edit(&next)
        try next.validate()
        if next != self {
            next.revision = UUID()
            self = next
        }
    }
}
