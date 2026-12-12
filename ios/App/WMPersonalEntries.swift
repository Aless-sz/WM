import Foundation

/// Identity for a single rendering of an in-panel action. No host text,
/// selection, or document context is stored. A new session uses a fresh token.
struct WMPersonalSessionFence {
    private let document: UUID
    private(set) var action = UUID()

    init(document: UUID) { self.document = document }

    mutating func renewActions() { action = UUID() }

    func accepts(_ pending: UUID, document: UUID, visible: Bool, normal: Bool) -> Bool {
        visible && normal && self.document == document && action == pending
    }
}

/// Manually maintained entries. There is no input-proxy, learning, or export path.
struct WMPersonalEntries {
    static let entryLimit = 64
    static let byteLimit = 65_536

    enum Kind: String, Codable, CaseIterable, Identifiable {
        case word, shortcut
        var id: Self { self }
    }

    struct Entry: Codable, Identifiable, Equatable {
        let kind: Kind
        let key: String
        let phrase: String?
        var id: String { kind.rawValue + ":" + WMPersonalEntries.fold(key) }
    }

    enum Failure: Error, Equatable { case invalid, duplicate, full, disabled, damaged }

    private(set) var entries: [Entry] = []

    /// Insertion needs an explicitly empty selection. UIKit's optional
    /// selectedText does not prove absence when nil, so an undisclosed
    /// selection fails closed. No surrounding context is inspected, and
    /// the caller must hold a current session fence.
    static func allowsExplicitUse(normal: Bool, secure: Bool?, selected: @autoclosure () -> String?) -> Bool {
        guard normal, secure == false, let selection = selected() else { return false }
        return selection.isEmpty
    }

    private static func fold(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping
            .lowercased(with: Locale(identifier: "en_US_POSIX"))
            .precomposedStringWithCanonicalMapping
    }

    private static func validated(_ kind: Kind, _ rawKey: String, _ rawPhrase: String?) throws -> Entry {
        guard rawKey.utf8.count <= 192 else { throw Failure.invalid }
        let key = rawKey.trimmingCharacters(in: .whitespaces)
            .precomposedStringWithCanonicalMapping
        switch kind {
        case .word:
            guard rawPhrase == nil, (1...48).contains(key.count),
                  key.unicodeScalars.first.map(CharacterSet.letters.contains) == true,
                  key.unicodeScalars.allSatisfy({ CharacterSet.letters.contains($0)
                      || CharacterSet.nonBaseCharacters.contains($0) || $0 == "'" || $0 == "’" || $0 == "-" })
            else { throw Failure.invalid }
            return Entry(kind: kind, key: key, phrase: nil)
        case .shortcut:
            guard (1...24).contains(key.utf8.count),
                  key.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0)
                      || (97...122).contains($0) || $0 == 95 }),
                  let rawPhrase, rawPhrase.utf8.count <= 256,
                  !rawPhrase.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains)
            else { throw Failure.invalid }
            let phrase = rawPhrase.trimmingCharacters(in: .whitespaces)
            guard !phrase.isEmpty else { throw Failure.invalid }
            return Entry(kind: kind, key: key, phrase: phrase)
        }
    }

    mutating func add(_ kind: Kind, key: String, phrase: String? = nil) throws {
        let entry = try Self.validated(kind, key, phrase)
        guard !entries.contains(where: { $0.id == entry.id }) else { throw Failure.duplicate }
        guard entries.count < Self.entryLimit else { throw Failure.full }
        entries.append(entry)
    }

    mutating func delete(id: String) {
        entries.removeAll { $0.id == id }
    }

    func preview(for key: String) -> String? {
        guard key.utf8.count <= 24 else { return nil }
        let wanted = Kind.shortcut.rawValue + ":" + Self.fold(key)
        return entries.first(where: { $0.id == wanted })?.phrase
    }

    private struct Payload: Codable {
        let version: Int
        let entries: [Entry]
    }

    fileprivate func encode() throws -> Data {
        let bytes = try JSONEncoder().encode(Payload(version: 1, entries: entries))
        guard bytes.count <= Self.byteLimit else { throw Failure.full }
        return bytes
    }

    fileprivate static func decode(_ bytes: Data) throws -> Self {
        guard bytes.count <= byteLimit,
              let payload = try? JSONDecoder().decode(Payload.self, from: bytes),
              payload.version == 1, payload.entries.count <= entryLimit else { throw Failure.damaged }
        var catalog = Self()
        for entry in payload.entries {
            do { try catalog.add(entry.kind, key: entry.key, phrase: entry.phrase) }
            catch { throw Failure.damaged }
            guard catalog.entries.last == entry else { throw Failure.damaged }
        }
        return catalog
    }
}

/// Each caller supplies its own sandbox root; scope separates its feature storage even in tests.
struct WMPersonalEntryStore {
    private let directory: URL
    private var file: URL { directory.appendingPathComponent("entries.json") }

    enum Scope { case app, keyboardExtension }

    init(applicationSupport: URL, scope: Scope = .app) {
        let name = scope == .app ? "WM-PersonalEntries" : "WM-KeyboardPersonalEntries"
        directory = applicationSupport.appendingPathComponent(name, isDirectory: true)
    }

    /// Missing file means consent was never given or was revoked.
    func load() throws -> WMPersonalEntries? {
        let handle: FileHandle
        do { handle = try FileHandle(forReadingFrom: file) }
        catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {
            return nil
        }
        defer { try? handle.close() }
        let bytes = try handle.read(upToCount: WMPersonalEntries.byteLimit + 1) ?? Data()
        return try WMPersonalEntries.decode(bytes)
    }

    /// Call only in response to the visible consent action.
    func enable() throws -> WMPersonalEntries {
        if let existing = try load() { return existing }
        let blank = WMPersonalEntries()
        try write(blank)
        return blank
    }

    /// Does not recreate a revoked store.
    func save(_ catalog: WMPersonalEntries) throws {
        guard try load() != nil else { throw WMPersonalEntries.Failure.disabled }
        try write(catalog)
    }

    /// Removes the opted-in marker and data together; a corrupt store is erasable.
    func disableAndErase() throws {
        do { try FileManager.default.removeItem(at: file) }
        catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile {}
    }

    private func write(_ catalog: WMPersonalEntries) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        var target = directory
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try target.setResourceValues(attributes)
        try catalog.encode().write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try catalog.encode().write(to: file, options: [.atomic])
        #endif
    }
}
