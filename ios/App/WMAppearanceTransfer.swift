import Foundation

/// Portable allowlist for appearance of the containing app only.
struct WMAppearanceTransfer: Equatable {
    static let maxBytes = 2_048
    private static let schemaKeys: Set<String> = ["version", "theme", "strongerContrast", "grayscale"]
    // Flat UTF-8 JSON object only. An escape consumes exactly one character
    // here; JSONDecoder below validates and resolves escapes in each string.
    private static let quoted = #""(?:[^"\\\x00-\x1F]|\\[^\x00-\x1F])*""#
    private static let member = try! NSRegularExpression(
        pattern: #"[ \t\r\n]*("# + quoted + #")[ \t\r\n]*:[ \t\r\n]*("#
            + quoted + #"|true|false|-?(?:0|[1-9][0-9]*))[ \t\r\n]*([,}])"#)
    private static let opening = try! NSRegularExpression(pattern: #"\A[ \t\r\n]*\{"#)

    enum Theme: String { case system, light, dark, amoled }
    enum Failure: Error, Equatable { case tooLarge, invalid, unsupportedVersion }

    let theme: Theme
    let strongerContrast: Bool
    let grayscale: Bool

    private static func string(_ slice: String) -> String? {
        try? JSONDecoder().decode(String.self, from: Data(slice.utf8))
    }

    static func decode(_ data: Data) throws -> Self {
        guard data.count <= maxBytes else { throw Failure.tooLarge }
        guard let text = String(data: data, encoding: .utf8) else { throw Failure.invalid }
        let source = text as NSString
        let whole = NSRange(location: 0, length: source.length)
        guard let first = opening.firstMatch(in: text, range: whole) else { throw Failure.invalid }

        var offset = NSMaxRange(first.range)
        var fields: [String: String] = [:]
        while fields.count < schemaKeys.count {
            let remaining = NSRange(location: offset, length: source.length - offset)
            guard let next = member.firstMatch(in: text, options: [.anchored], range: remaining),
                  let key = string(source.substring(with: next.range(at: 1))),
                  schemaKeys.contains(key), fields[key] == nil
            else { throw Failure.invalid }
            fields[key] = source.substring(with: next.range(at: 2))
            offset = NSMaxRange(next.range)
            let closed = source.substring(with: next.range(at: 3)) == "}"
            guard closed == (fields.count == schemaKeys.count) else { throw Failure.invalid }
        }

        guard source.substring(from: offset).utf8.allSatisfy({ [9, 10, 13, 32].contains($0) }),
              let version = fields["version"], let firstDigit = version.utf8.first,
              (48...57).contains(firstDigit) || firstDigit == 45,
              let themeToken = fields["theme"], let name = string(themeToken),
              let theme = Theme(rawValue: name),
              let contrast = fields["strongerContrast"], contrast == "true" || contrast == "false",
              let grayscale = fields["grayscale"], grayscale == "true" || grayscale == "false"
        else { throw Failure.invalid }
        guard version == "1" else { throw Failure.unsupportedVersion }
        return Self(theme: theme, strongerContrast: contrast == "true", grayscale: grayscale == "true")
    }

    static func read(from handle: FileHandle) throws -> Self {
        var data = Data()
        while data.count <= maxBytes {
            let remaining = maxBytes + 1 - data.count
            guard let chunk = try handle.read(upToCount: remaining), !chunk.isEmpty else { break }
            data.append(chunk)
        }
        return try decode(data)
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
