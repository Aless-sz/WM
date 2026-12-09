import Foundation

struct WMGlidePoint: Equatable {
    let x: Float
    let y: Float
    let elapsedMilliseconds: UInt32

    var isFinite: Bool { x.isFinite && y.isFinite }
}

/// Transient, bounded capture and result gate. Receives no proxy or document text.
struct WMGlideSession {
    struct Stroke {
        let ticket: UInt64
        let points: [WMGlidePoint]
    }

    static let maximumPoints = 128
    static let maximumKeyEntries = 40
    static let maximumOutputBytes = 386
    static let maximumDuration: UInt32 = 8_000
    private static let alphabet = Set("abcdefghijklmnñopqrstuvwxyzáéíóúü".unicodeScalars)

    private var generation: UInt64 = 0
    private var points = [WMGlidePoint]()
    private var distinctLetters = Set<UInt32>()
    private var capturing = false
    private var pending: UInt64?

    var retainedPointCount: Int { points.count }

    /// A future recognizer supplies the real field/layout traits, never its text.
    static func allowsCapture(optedIn: Bool, spanish: Bool, normalField: Bool, secure: Bool, letterLayer: Bool) -> Bool {
        optedIn && spanish && normalField && !secure && letterLayer
    }

    static func normalizedKey(_ label: String) -> UInt32? {
        let normalized = label.precomposedStringWithCanonicalMapping.lowercased()
        guard normalized.unicodeScalars.count == 1,
              let scalar = normalized.unicodeScalars.first, alphabet.contains(scalar) else { return nil }
        return scalar.value
    }

    mutating func begin(first: WMGlidePoint, key: String) -> Bool {
        cancel()
        guard first.isFinite, first.elapsedMilliseconds == 0,
              let letter = Self.normalizedKey(key) else { return false }
        capturing = true
        points.append(first)
        distinctLetters.insert(letter)
        return true
    }

    @discardableResult
    mutating func append(_ point: WMGlidePoint, key: String? = nil) -> Bool {
        guard capturing, let previous = points.last else { return false }
        guard point.isFinite, point.elapsedMilliseconds <= Self.maximumDuration,
              previous.elapsedMilliseconds <= point.elapsedMilliseconds,
              points.count < Self.maximumPoints else {
            cancel()
            return false
        }
        points.append(point)
        if let key, let valid = Self.normalizedKey(key) { distinctLetters.insert(valid) }
        return true
    }

    mutating func end() -> Stroke? {
        guard capturing, points.count >= 3, distinctLetters.count >= 3,
              let duration = points.last?.elapsedMilliseconds, duration >= 70 else {
            cancel()
            return nil
        }
        let stroke = Stroke(ticket: generation, points: points)
        points = []
        distinctLetters = []
        capturing = false
        pending = stroke.ticket
        return stroke
    }

    /// Explicit cancellation (new field, layout, orientation or visibility).
    /// Any work already sent to Rust may complete but can no longer be displayed.
    mutating func cancel() {
        generation &+= 1
        points = []
        distinctLetters = []
        capturing = false
        pending = nil
    }

    mutating func takeResult(for ticket: UInt64) -> Bool {
        guard pending == ticket else { return false }
        pending = nil
        return true
    }

    static func decodeCandidates(_ bytes: ArraySlice<UInt8>) -> [String] {
        guard !bytes.isEmpty, bytes.count <= maximumOutputBytes,
              let text = String(bytes: bytes, encoding: .utf8) else { return [] }
        let terms = text.split(separator: "\n", omittingEmptySubsequences: false)
        guard (1...3).contains(terms.count) else { return [] }
        var seen = Set<String>()
        var output = [String]()
        for raw in terms {
            let word = String(raw).precomposedStringWithCanonicalMapping
            guard !word.isEmpty, word.utf8.count <= 128,
                  word.unicodeScalars.allSatisfy({ alphabet.contains($0) }),
                  seen.insert(word).inserted else { return [] }
            output.append(word)
        }
        return output
    }
}
