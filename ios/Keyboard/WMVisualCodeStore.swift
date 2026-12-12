import Foundation

/// Local input for the fixed v1 wire alphabet. This is never a host text field.
struct WMVisualCodeDraft {
    static let keys = Array("23456789ABCDEFGHJKLMNPQRSTUVWXYZ")
    private(set) var text = ""
    var preview: WMVisualPresetCode? { WMVisualPresetCode(code: text) }

    mutating func append(_ character: Character) {
        guard text.utf8.count < WMVisualPresetCode.characterCount, Self.keys.contains(character) else { return }
        text.append(character)
    }

    mutating func backspace() { if !text.isEmpty { text.removeLast() } }

    static func groups(_ text: String) -> [String] {
        var result = [String]()
        for (index, character) in text.prefix(WMVisualPresetCode.characterCount).enumerated() {
            if index % 5 == 0 { result.append("") }
            result[result.count - 1].append(character)
        }
        return result
    }
}

/// Keep native swatch names verbatim so a restore does not change editor semantics.
struct WMStoredVisualPreset: Codable, Equatable {
    private let familyID: String
    private let colorValues: [String: String]
    private let radiusValues: [String: Int]

    init(family: WMThemePreset, colors: WMThemeOverrides, shapes: WMThemeShapeOverrides) {
        familyID = family.rawValue
        colorValues = colors.stored
        radiusValues = shapes.stored
    }

    init(imported code: WMVisualPresetCode) {
        familyID = code.family.rawValue
        colorValues = Dictionary(uniqueKeysWithValues: code.colors.map { ($0.key.rawValue, $0.value.hex) })
        radiusValues = Dictionary(uniqueKeysWithValues: code.radii.map { ($0.key.rawValue, $0.value) })
    }

    var family: WMThemePreset { WMThemePreset(rawValue: familyID) ?? .automatic }
    var colors: WMThemeOverrides { WMThemeOverrides(stored: colorValues) }
    var shapes: WMThemeShapeOverrides { WMThemeShapeOverrides(stored: radiusValues) }

    var valid: Bool {
        WMThemePreset(rawValue: familyID) != nil && colors.stored == colorValues && shapes.stored == radiusValues
    }

    var wire: WMVisualPresetCode? {
        var rgb: [WMThemeColorRole: WMThemeRGB] = [:]
        var radii: [WMThemeShapeRole: Int] = [:]
        for role in WMThemeColorRole.allCases {
            if let custom = colors.customRGB(for: role) { rgb[role] = custom }
            else if let swatch = colors[role].rgb { rgb[role] = WMThemeRGB(hex: String(format: "#%06X", swatch)) }
        }
        for role in WMThemeShapeRole.allCases { radii[role] = shapes[role] }
        return WMVisualPresetCode(family: family, colors: rgb, radii: radii)
    }
}

struct WMVisualCodeRecord: Codable, Equatable {
    private var version = 1
    private(set) var active: WMStoredVisualPreset
    private(set) var previous: WMStoredVisualPreset?

    init(active: WMStoredVisualPreset) { self.active = active }
    var valid: Bool { version == 1 && active.valid && (previous?.valid ?? true) }

    mutating func edited(_ snapshot: WMStoredVisualPreset) { active = snapshot }
    mutating func confirm(_ code: WMVisualPresetCode) {
        let next = WMStoredVisualPreset(imported: code)
        guard next != active else { return }
        previous = active
        active = next
    }

    mutating func restore() {
        guard let previous else { return }
        active = previous
        self.previous = nil
    }
}

/// Entire current + undo state is persisted in one same-directory atomic replace.
/// Only the extension's caller supplies its own Application Support directory.
struct WMVisualCodeStore {
    enum Failure: Error { case invalid }
    static let maxBytes = 4_096
    private let directory: URL
    private var file: URL { directory.appendingPathComponent("visual-preset.json") }

    init(applicationSupport: URL) {
        directory = applicationSupport.appendingPathComponent("WM-VisualPreset", isDirectory: true)
    }

    func load() throws -> WMVisualCodeRecord? {
        let handle: FileHandle
        do { handle = try FileHandle(forReadingFrom: file) }
        catch let error as CocoaError where error.code == .fileNoSuchFile || error.code == .fileReadNoSuchFile { return nil }
        defer { try? handle.close() }
        var bytes = Data()
        while bytes.count <= Self.maxBytes {
            guard let chunk = try handle.read(upToCount: Self.maxBytes + 1 - bytes.count), !chunk.isEmpty else { break }
            bytes.append(chunk)
        }
        guard bytes.count <= Self.maxBytes,
              let result = try? JSONDecoder().decode(WMVisualCodeRecord.self, from: bytes),
              result.valid else { throw Failure.invalid }
        return result
    }

    func save(_ record: WMVisualCodeRecord) throws {
        guard record.valid else { throw Failure.invalid }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(record)
        guard data.count <= Self.maxBytes else { throw Failure.invalid }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        var target = directory
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try target.setResourceValues(attributes)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
        #else
        try data.write(to: file, options: .atomic)
        #endif
    }
}
