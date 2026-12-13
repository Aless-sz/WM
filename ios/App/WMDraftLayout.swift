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

    /// Identity uses exact bundled bytes, not a Swift hash (which varies per process).
    /// This gates compatibility, not authenticity of an externally supplied file.
    struct BaseIdentity: Codable, Equatable {
        let formatVersion: Int
        let layoutID: String
        let layoutVersion: Int
        let bytes: Data
    }

    let base: BaseIdentity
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
            let version: Int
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
              asset.layout.id == "asset_es_latam", asset.layout.version == 2,
              let source = asset.layout.layers["letters"]?.rows
        else { throw Fault.unsupportedAsset }
        base = BaseIdentity(formatVersion: asset.version, layoutID: asset.layout.id,
                            layoutVersion: asset.layout.version, bytes: data)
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

    /// Resolve a gap from the rendered preview only; incomplete or stale geometry
    /// cannot write. A later move still checks the captured edit revision.
    func dropSlot(at point: CGPoint, frames: [Key.ID: CGRect]) -> Address? {
        guard point.x.isFinite, point.y.isFinite else { return nil }
        let margin = CGFloat(spacing) / 2
        for (row, keys) in rows.enumerated() {
            let rects = keys.compactMap { frames[$0.id] }
            guard rects.count == keys.count, rects.allSatisfy({ !$0.isEmpty && !$0.isInfinite && !$0.isNull }) else { continue }
            guard zip(rects, rects.dropFirst()).allSatisfy({ $0.0.midX < $0.1.midX }) else { continue }
            let bounds = rects.reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -margin, dy: -margin)
            guard bounds.contains(point) else { continue }
            let column = rects.firstIndex(where: { point.x < $0.midX }) ?? keys.count
            return Address(row: row, column: column)
        }
        return nil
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
        // Sum only validated widths; a decoded Int.max must not trap here.
        guard rows.allSatisfy({ $0.reduce(0) { $0 + $1.widthTicks } <= 32 }) else { throw Fault.invalidShape }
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

extension WMDraftLayout {
    /// Only edits and positions survive, not actionable key labels or the live revision.
    struct Archived: Codable, Equatable {
        struct Cell: Codable, Equatable {
            let id: Int
            let widthTicks: Int
            let alternatives: [String]
        }

        let rows: [[Cell]]
        let keyHeight: Int
        let spacing: Int
    }

    var archive: Archived {
        Archived(rows: rows.map { $0.map {
            Archived.Cell(id: $0.id, widthTicks: $0.widthTicks, alternatives: $0.alternatives)
        } }, keyHeight: keyHeight, spacing: spacing)
    }

    func restoring(_ archive: Archived) throws -> Self {
        guard archive.rows.count == 4, archive.rows.allSatisfy({ (1...12).contains($0.count) })
        else { throw Fault.invalidShape }
        let originals = rows.flatMap { $0 }
        let archived = archive.rows.flatMap { $0 }
        guard archived.count == originals.count,
              Set(archived.map(\.id)) == Set(originals.map(\.id)) else { throw Fault.invalidShape }
        let actionOrder = originals.filter { $0.action != nil }.map(\.id)
        let restoredActionOrder = archived.filter { actionOrder.contains($0.id) }.map(\.id)
        guard actionOrder == restoredActionOrder else { throw Fault.reservedKey }
        var next = self
        next.rows = try archive.rows.enumerated().map { row, cells in
            try cells.map { cell in
                guard var key = originals.first(where: { $0.id == cell.id }) else { throw Fault.invalidKey }
                if key.action != nil {
                    guard key.widthTicks == cell.widthTicks, key.alternatives == cell.alternatives,
                          address(of: key.id)?.row == row else { throw Fault.reservedKey }
                }
                key.setWidth(cell.widthTicks)
                key.setAlternatives(cell.alternatives)
                return key
            }
        }
        next.keyHeight = archive.keyHeight
        next.spacing = archive.spacing
        try next.validate()
        next.revision = UUID()
        return next
    }
}

struct WMLayoutDraftLibrary: Codable, Equatable {
    static let limit = 8
    static let byteLimit = 131_072

    struct Entry: Codable, Equatable, Identifiable {
        let id: UUID
        let snapshot: WMDraftLayout.Archived
        // Absent only in v1/v2 archives.
        let symbols: WMDraftSymbols.Archived?
    }

    enum Issue: Error, Equatable {
        case full, invalid, notFound, legacy, incompatible, recoveryExists, nothingToRecover
    }
    private var version = 3
    private var base: WMDraftLayout.BaseIdentity?
    private var symbolBase: WMDraftSymbols.BaseIdentity?
    private(set) var entries: [Entry] = []

    init(original: WMDraftLayout) {
        base = original.base
        symbolBase = WMDraftSymbols.baseIdentity
    }

    mutating func save(_ draft: WMDraftLayout, symbols: WMDraftSymbols,
                       replacing id: UUID?) throws -> UUID {
        guard version == 3, base == draft.base, symbolBase == WMDraftSymbols.baseIdentity
        else { throw Issue.incompatible }
        try draft.validate()
        let snapshot = symbols.archive
        if let id {
            guard let index = entries.firstIndex(where: { $0.id == id }) else { throw Issue.notFound }
            entries[index] = Entry(id: id, snapshot: draft.archive, symbols: snapshot)
            return id
        }
        guard entries.count < Self.limit else { throw Issue.full }
        let entry = Entry(id: UUID(), snapshot: draft.archive, symbols: snapshot)
        entries.append(entry)
        return entry.id
    }

    mutating func remove(_ id: UUID) throws {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { throw Issue.notFound }
        entries.remove(at: index)
    }

    func encoded(validating original: WMDraftLayout) throws -> Data {
        try validate(original)
        let data = try JSONEncoder().encode(self)
        guard data.count <= Self.byteLimit else { throw Issue.full }
        return data
    }

    static func decode(_ data: Data, original: WMDraftLayout) throws -> Self {
        var library = try parsed(data)
        if library.version == 1 {
            guard library.base == nil else { throw Issue.incompatible }
            try library.validateLettersOnly(original)
            throw Issue.legacy
        }
        if library.version == 2 {
            guard library.base == original.base else { throw Issue.incompatible }
            try library.validateLettersOnly(original)
            library.upgradeLettersOnly()
            // Reading a v2 file does not rewrite it. The first explicit
            // save/delete writes a validated, atomically encoded v3 file.
        }
        try library.validate(original)
        return library
    }

    fileprivate static func recoverLegacy(_ data: Data, original: WMDraftLayout) throws -> Self {
        var library = try parsed(data)
        guard library.version == 1, library.base == nil else { throw Issue.nothingToRecover }
        try library.validateLettersOnly(original)
        library.base = original.base
        library.upgradeLettersOnly()
        return library
    }

    private static func parsed(_ data: Data) throws -> Self {
        guard data.count <= Self.byteLimit,
              let decoded = try? JSONDecoder().decode(Self.self, from: data) else { throw Issue.invalid }
        return decoded
    }

    private func validate(_ original: WMDraftLayout) throws {
        guard version == 3, base == original.base, symbolBase == WMDraftSymbols.baseIdentity
        else { throw Issue.incompatible }
        try validateEntries(original)
        for item in entries {
            guard let symbols = item.symbols, (try? WMDraftSymbols.restore(symbols)) != nil
            else { throw Issue.incompatible }
        }
    }

    private func validateLettersOnly(_ original: WMDraftLayout) throws {
        guard symbolBase == nil, entries.allSatisfy({ $0.symbols == nil })
        else { throw Issue.incompatible }
        try validateEntries(original)
    }

    private mutating func upgradeLettersOnly() {
        entries = entries.map { Entry(id: $0.id, snapshot: $0.snapshot, symbols: .empty) }
        symbolBase = WMDraftSymbols.baseIdentity
        version = 3
    }

    private func validateEntries(_ original: WMDraftLayout) throws {
        guard entries.count <= Self.limit, Set(entries.map(\.id)).count == entries.count else { throw Issue.invalid }
        for item in entries {
            guard (try? original.restoring(item.snapshot)) != nil else { throw Issue.incompatible }
        }
    }
}

/// An app-target-only file, never exported or shared with the keyboard.
struct WMLayoutDraftStore {
    let directory: URL
    // Keep the original pathname so an upgrade never forgets an old file.
    var file: URL { directory.appendingPathComponent("drafts-v1.json") }
    var recoveryFile: URL { directory.appendingPathComponent("drafts-preserved.json") }

    func load(original: WMDraftLayout) throws -> WMLayoutDraftLibrary {
        guard let data = try readArchive() else { return WMLayoutDraftLibrary(original: original) }
        return try WMLayoutDraftLibrary.decode(data, original: original)
    }

    /// Intended only for an explicit confirmation. A matching v1 shape is not
    /// proof of the original asset. Preserve its exact bytes before rebinding.
    func recoverLegacy(original: WMDraftLayout) throws -> WMLayoutDraftLibrary {
        guard let bytes = try readArchive() else { throw WMLayoutDraftLibrary.Issue.nothingToRecover }
        let library = try WMLayoutDraftLibrary.recoverLegacy(bytes, original: original)
        let data = try library.encoded(validating: original)
        try ensureRecoverySlot()
        try FileManager.default.copyItem(at: file, to: recoveryFile)
        try write(data)
        return library
    }

    /// Preserve an incompatible/unreadable archive at the fixed app-only
    /// recovery location before allowing a new library. Never delete it.
    func recoverIncompatible(original: WMDraftLayout) throws -> WMLayoutDraftLibrary {
        do {
            _ = try load(original: original)
            throw WMLayoutDraftLibrary.Issue.nothingToRecover
        } catch let issue as WMLayoutDraftLibrary.Issue {
            guard issue == .invalid || issue == .incompatible else { throw issue }
        }
        try ensureRecoverySlot()
        try FileManager.default.moveItem(at: file, to: recoveryFile)
        return WMLayoutDraftLibrary(original: original)
    }

    private func ensureRecoverySlot() throws {
        if FileManager.default.fileExists(atPath: recoveryFile.path) {
            throw WMLayoutDraftLibrary.Issue.recoveryExists
        }
    }

    private func readArchive() throws -> Data? {
        let handle: FileHandle
        do { handle = try FileHandle(forReadingFrom: file) }
        catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
            return nil
        }
        defer { try? handle.close() }
        var data = Data()
        while data.count <= WMLayoutDraftLibrary.byteLimit {
            guard let chunk = try handle.read(upToCount: WMLayoutDraftLibrary.byteLimit + 1 - data.count),
                  !chunk.isEmpty else { break }
            data.append(chunk)
        }
        return data
    }

    func store(_ library: WMLayoutDraftLibrary, original: WMDraftLayout) throws {
        // A failed read is not permission to replace a newer or damaged file.
        _ = try load(original: original)
        try write(library.encoded(validating: original))
    }

    private func write(_ data: Data) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        var folder = directory
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try folder.setResourceValues(flags)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: file, options: .atomic)
        #endif
    }
}
