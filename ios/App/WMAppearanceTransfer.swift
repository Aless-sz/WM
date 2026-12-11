import CoreFoundation
import Foundation

/// Portable allowlist for appearance of the containing app only.
struct WMAppearanceTransfer: Equatable {
    static let maxBytes = 2_048
    private static let schemaKeys: Set<String> = ["version", "theme", "strongerContrast", "grayscale"]

    enum Theme: String { case system, light, dark, amoled }
    enum Failure: Error, Equatable { case tooLarge, invalid, unsupportedVersion }

    let theme: Theme
    let strongerContrast: Bool
    let grayscale: Bool

    private static func bool(_ value: Any?) -> Bool? {
        guard let value = value as? NSNumber, CFGetTypeID(value) == CFBooleanGetTypeID() else { return nil }
        return value.boolValue
    }

    static func decode(_ data: Data) throws -> Self {
        guard data.count <= maxBytes else { throw Failure.tooLarge }
        guard let fields = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              Set(fields.keys) == schemaKeys,
              let version = fields["version"] as? NSNumber,
              CFGetTypeID(version) != CFBooleanGetTypeID() else { throw Failure.invalid }
        guard version.stringValue == "1" else { throw Failure.unsupportedVersion }
        guard let name = fields["theme"] as? String, let theme = Theme(rawValue: name),
              let contrast = bool(fields["strongerContrast"]),
              let grayscale = bool(fields["grayscale"]) else { throw Failure.invalid }
        return Self(theme: theme, strongerContrast: contrast, grayscale: grayscale)
    }

    func encode() throws -> Data {
        try JSONSerialization.data(withJSONObject: [
            "version": 1,
            "theme": theme.rawValue,
            "strongerContrast": strongerContrast,
            "grayscale": grayscale
        ], options: [.prettyPrinted, .sortedKeys])
    }
}
