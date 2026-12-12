import Foundation

enum WMThemeMode: String, CaseIterable {
    case system, light, dark

    static func restore(_ stored: String?, legacyDark: Bool?) -> WMThemeMode {
        if let stored, let mode = Self(rawValue: stored) { return mode }
        if let legacyDark { return legacyDark ? .dark : .light }
        return .system
    }

    func resolvesDark(systemDark: Bool) -> Bool {
        switch self {
        case .system: return systemDark
        case .light: return false
        case .dark: return true
        }
    }

    var next: WMThemeMode {
        switch self {
        case .system: return .light
        case .light: return .dark
        case .dark: return .system
        }
    }

    var label: String {
        switch self {
        case .system: return "sistema"
        case .light: return "claro"
        case .dark: return "oscuro"
        }
    }
}

/// Opaque colors for a bounded set of Android theme roles.
enum WMThemeColorRole: String, CaseIterable {
    case board, letters, modifiers, space, enter, toolbar

    var label: String {
        switch self {
        case .board: return "Fondo"
        case .letters: return "Letras"
        case .modifiers: return "Modificadores"
        case .space: return "Espacio"
        case .enter: return "Intro"
        case .toolbar: return "Herramientas"
        }
    }
}

enum WMThemeSwatch: String, CaseIterable {
    case preset, blue, green, amber, violet, graphite, lavender

    var label: String {
        switch self {
        case .preset: return "del tema"
        case .blue: return "azul"
        case .green: return "verde"
        case .amber: return "ámbar"
        case .violet: return "violeta"
        case .graphite: return "grafito"
        case .lavender: return "lavanda"
        }
    }

    var rgb: UInt32? {
        switch self {
        case .preset: return nil
        case .blue: return 0x3B82C4
        case .green: return 0x3E8E5A
        case .amber: return 0xE07B39
        case .violet: return 0x8859BF
        case .graphite: return 0x454955
        case .lavender: return 0xD2BCFA
        }
    }

    var usesDarkInk: Bool { rgb.map(WMThemeRGB.init(packed:))?.usesDarkInk ?? false }
}

struct WMThemeRGB: Equatable {
    var red: UInt8
    var green: UInt8
    var blue: UInt8

    init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    fileprivate init(packed: UInt32) {
        red = UInt8((packed >> 16) & 255)
        green = UInt8((packed >> 8) & 255)
        blue = UInt8(packed & 255)
    }

    init?(hex: String) {
        guard hex.utf8.count == 7, hex.utf8.first == 35,
              hex.utf8.dropFirst().allSatisfy({
                (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0)
              }), let packed = UInt32(hex.dropFirst(), radix: 16) else { return nil }
        self.init(packed: packed)
    }

    var hex: String { String(format: "#%02X%02X%02X", Int(red), Int(green), Int(blue)) }

    var usesDarkInk: Bool {
        func linear(_ channel: UInt8) -> Double {
            let srgb = Double(channel) / 255
            return srgb <= 0.04045 ? srgb / 12.92 : pow((srgb + 0.055) / 1.055, 2.4)
        }
        // At this threshold both black and white exceed WCAG's 4.5:1 contrast ratio.
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue) >= 0.18
    }
}


/// Editor-only color math. RGBA can be previewed, never silently serialized as RGB.
struct WMThemeEditorRGBA: Equatable {
    let rgb: WMThemeRGB
    let alpha: UInt8

    var opaqueRGB: WMThemeRGB? { alpha == 255 ? rgb : nil }

    enum HexResult: Equatable {
        case invalid
        case color(WMThemeEditorRGBA)
    }

    /// Android uses RGB/RRGGBB/AARRGGBB; alpha is explicit only in AARRGGBB.
    static func parse(_ text: String, currentAlpha: UInt8 = 255) -> HexResult {
        let bytes = Array(text.utf8.prefix(10))
        let digits = bytes.first == 35 ? Array(bytes.dropFirst()) : bytes
        guard bytes.count <= 9, [3, 6, 8].contains(digits.count) else { return .invalid }
        func nibble(_ byte: UInt8) -> UInt8? {
            switch byte {
            case 48...57: return byte - 48
            case 65...70: return byte - 55
            case 97...102: return byte - 87
            default: return nil
            }
        }
        let nibbles = digits.compactMap(nibble)
        guard nibbles.count == digits.count else { return .invalid }
        let parts = nibbles.count == 3 ? nibbles.map { $0 * 17 }
            : stride(from: 0, to: nibbles.count, by: 2).map { nibbles[$0] * 16 + nibbles[$0 + 1] }
        let start = parts.count == 4 ? 1 : 0
        let rgb = WMThemeRGB(red: parts[start], green: parts[start + 1], blue: parts[start + 2])
        return .color(Self(rgb: rgb, alpha: start == 1 ? parts[0] : currentAlpha))
    }

    var hex: String {
        alpha == 255 ? rgb.hex : String(format: "#%02X", Int(alpha)) + String(rgb.hex.dropFirst())
    }
}

struct WMThemeEditorHSV {
    var hue: Double
    var saturation: Double
    var value: Double

    init(rgb: WMThemeRGB) {
        let r = Double(rgb.red) / 255, g = Double(rgb.green) / 255, b = Double(rgb.blue) / 255
        let hi = max(r, g, b), lo = min(r, g, b), d = hi - lo
        value = hi
        saturation = hi == 0 ? 0 : d / hi
        if d == 0 { hue = 0 }
        else if hi == r { hue = (g - b) / d / 6 }
        else if hi == g { hue = ((b - r) / d + 2) / 6 }
        else { hue = ((r - g) / d + 4) / 6 }
        if hue < 0 { hue += 1 }
    }

    mutating func chooseWheel(x: Double, y: Double) {
        guard x.isFinite, y.isFinite else { return }
        let distance = hypot(x, y)
        saturation = min(1, distance)
        if distance > 0.0001 {
            let turn = atan2(y, x) / (2 * .pi)
            hue = turn < 0 ? turn + 1 : turn
        }
    }

    var rgb: WMThemeRGB {
        let c = value * saturation, h = hue * 6
        let x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1)), m = value - c
        let (r, g, b): (Double, Double, Double)
        switch h {
        case ..<1: (r, g, b) = (c, x, 0)
        case ..<2: (r, g, b) = (x, c, 0)
        case ..<3: (r, g, b) = (0, c, x)
        case ..<4: (r, g, b) = (0, x, c)
        case ..<5: (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        func byte(_ n: Double) -> UInt8 { UInt8(clamping: Int(((n + m) * 255).rounded())) }
        return WMThemeRGB(red: byte(r), green: byte(g), blue: byte(b))
    }
}

extension WMThemeRGB {
    /// Opaque custom-color presets, in the Android picker's visible order:
    /// ThemeSpec.SeedSwatches followed by ColorPicker.NeutralSwatches.
    static let androidEditorPresets: [WMThemeRGB] = [
        0x4C8DF6, 0x3B82C4, 0x00897B, 0x3E8E5A, 0x7CB342,
        0xF9A825, 0xE07B39, 0xCE4257, 0xB84A8E, 0x8E5AC8,
        0x5C6BC0, 0x7A8699, 0x6D4C41, 0x546E7A, 0x37393F,
        0xFFFFFF, 0xDDDDE2, 0x9A9AA2, 0x505057, 0x202024, 0x000000
    ].map { WMThemeRGB(packed: $0) }
}

struct WMThemeOverrides {
    private var choices: [WMThemeColorRole: WMThemeSwatch] = [:]
    private var custom: [WMThemeColorRole: WMThemeRGB] = [:]

    init(stored: [String: String] = [:]) {
        for role in WMThemeColorRole.allCases {
            guard let value = stored[role.rawValue] else { continue }
            if let rgb = WMThemeRGB(hex: value) { custom[role] = rgb }
            else if let swatch = WMThemeSwatch(rawValue: value), swatch != .preset { choices[role] = swatch }
        }
    }

    var stored: [String: String] {
        var result = Dictionary(uniqueKeysWithValues: choices.map { ($0.key.rawValue, $0.value.rawValue) })
        for (role, rgb) in custom { result[role.rawValue] = rgb.hex }
        return result
    }

    subscript(_ role: WMThemeColorRole) -> WMThemeSwatch { choices[role] ?? .preset }

    func customRGB(for role: WMThemeColorRole) -> WMThemeRGB? { custom[role] }
    func label(for role: WMThemeColorRole) -> String { custom[role]?.hex ?? self[role].label }

    mutating func setCustomRGB(_ rgb: WMThemeRGB, for role: WMThemeColorRole) {
        choices[role] = nil
        custom[role] = rgb
    }

    mutating func reset(_ role: WMThemeColorRole) {
        choices[role] = nil
        custom[role] = nil
    }

    mutating func cycle(_ role: WMThemeColorRole) {
        let available = WMThemeSwatch.allCases
        guard let index = available.firstIndex(of: self[role]) else { return }
        let next = available[(index + 1) % available.count]
        choices[role] = next == .preset ? nil : next
        custom[role] = nil
    }
}

/// Android ThemeSpec's independent key, modifier, action, popup and tool corner overrides.
enum WMThemeShapeRole: String, CaseIterable {
    case key, modifier, action, tool, popup

    var label: String {
        switch self {
        case .key: return "Letras y símbolos"
        case .modifier: return "Modificadores"
        case .action: return "Intro y espacio"
        case .tool: return "Herramientas"
        case .popup: return "Menú flotante"
        }
    }

    static func keyRole(action: String?) -> Self {
        switch action {
        case "space", "enter": return .action
        case nil: return .key
        default: return .modifier
        }
    }
}

struct WMThemeShapeOverrides {
    static let steps = [0, 4, 8, 12, 16, 18]
    private var choices: [WMThemeShapeRole: Int] = [:]

    init(stored: [String: Int] = [:]) {
        for role in WMThemeShapeRole.allCases {
            if let radius = stored[role.rawValue], Self.steps.contains(radius) {
                choices[role] = radius
            }
        }
    }

    var stored: [String: Int] {
        Dictionary(uniqueKeysWithValues: choices.map { ($0.key.rawValue, $0.value) })
    }

    subscript(_ role: WMThemeShapeRole) -> Int? { choices[role] }

    func radius(for role: WMThemeShapeRole, baseKeyRadius: Double) -> Double {
        if let exact = choices[role] { return Double(exact) }
        if role == .tool { return 18 }
        return choices[.key].map { Double($0) } ?? baseKeyRadius
    }

    mutating func cycle(_ role: WMThemeShapeRole) {
        guard let current = choices[role], let index = Self.steps.firstIndex(of: current) else {
            choices[role] = Self.steps.first
            return
        }
        choices[role] = index + 1 < Self.steps.count ? Self.steps[index + 1] : nil
    }
}

/// Opaque pressed-face and automatically contrasting ink per Android key family.
enum WMThemePressedRole: String, CaseIterable {
    case key, modifier, enter

    var label: String {
        switch self {
        case .key: return "Letras y símbolos"
        case .modifier: return "Modificadores"
        case .enter: return "Intro"
        }
    }

    static func keyRole(action: String?) -> Self {
        switch action {
        case "enter": return .enter
        case nil: return .key
        default: return .modifier
        }
    }
}

struct WMThemePressedOverrides {
    private var choices: [WMThemePressedRole: WMThemeSwatch] = [:]

    init(stored: [String: String] = [:]) {
        for role in WMThemePressedRole.allCases {
            if let label = stored[role.rawValue], let choice = WMThemeSwatch(rawValue: label), choice != .preset {
                choices[role] = choice
            }
        }
    }

    var stored: [String: String] {
        Dictionary(uniqueKeysWithValues: choices.map { ($0.key.rawValue, $0.value.rawValue) })
    }

    subscript(_ role: WMThemePressedRole) -> WMThemeSwatch { choices[role] ?? .preset }

    mutating func cycle(_ role: WMThemePressedRole) {
        let choicesInOrder = WMThemeSwatch.allCases
        guard let index = choicesInOrder.firstIndex(of: self[role]) else { return }
        let next = choicesInOrder[(index + 1) % choicesInOrder.count]
        choices[role] = next == .preset ? nil : next
    }
}

/// Flat theme families also available to the UIKit-free visual wire codec.
enum WMThemePreset: String, CaseIterable {
    case automatic, ocean, snow, forest, sunset, berry, mint, rose, sand, pitchBlack, allBlack
}

extension WMThemePreset {
    // Android ThemeSpec's Pitch black / All black independent surfaces.
    var amoledSuggestionsRGB: UInt32? {
        self == .pitchBlack || self == .allBlack ? 0x15171B : nil
    }

    var amoledPopupRGB: UInt32? {
        self == .pitchBlack || self == .allBlack ? 0x24262C : nil
    }
}

/// Wire v1 only permits an existing visual preset, six optional opaque RGBs,
/// and five optional corner radii. It has no persistence or application API.
struct WMVisualPresetCode: Equatable {
    static let characterCount = 40

    // Wire ordering is fixed; do not infer it from CaseIterable or UI ordering.
    private static let families: [WMThemePreset] = [
        .automatic, .ocean, .snow, .forest, .sunset, .berry, .mint, .rose, .sand, .pitchBlack, .allBlack
    ]
    private static let colorRoles: [WMThemeColorRole] = [.board, .letters, .modifiers, .space, .enter, .toolbar]
    private static let shapeRoles: [WMThemeShapeRole] = [.key, .modifier, .action, .tool, .popup]
    private static let radiusSteps = [0, 4, 8, 12, 16, 18]
    private static let alphabet = Array("23456789ABCDEFGHJKLMNPQRSTUVWXYZ".utf8)
    private static let version: UInt8 = 1

    let family: WMThemePreset
    let colors: [WMThemeColorRole: WMThemeRGB]
    let radii: [WMThemeShapeRole: Int]

    init?(family: WMThemePreset, colors: [WMThemeColorRole: WMThemeRGB],
          radii: [WMThemeShapeRole: Int]) {
        guard Self.families.contains(family),
              colors.keys.allSatisfy(Self.colorRoles.contains),
              radii.allSatisfy({ Self.shapeRoles.contains($0.key) && Self.radiusSteps.contains($0.value)
                  && WMThemeShapeOverrides.steps.contains($0.value) }) else { return nil }
        self.family = family
        self.colors = colors
        self.radii = radii
    }

    /// Construct only a preview model on decode. A later, independent UI must
    /// explicitly confirm before applying it in its own sandbox.
    init?(code: String) {
        let glyphs = Array(code.utf8.prefix(Self.characterCount + 1))
        guard glyphs.count == Self.characterCount else { return nil }

        var packet: [UInt8] = []
        packet.reserveCapacity(25)
        var pending: UInt16 = 0
        var bits = 0
        for glyph in glyphs {
            guard let symbol = Self.alphabet.firstIndex(of: glyph) else { return nil }
            pending = (pending << 5) | UInt16(symbol)
            bits += 5
            if bits >= 8 {
                bits -= 8
                packet.append(UInt8(pending >> bits))
                pending &= (1 << bits) - 1
            }
        }

        guard bits == 0, packet.count == 25,
              packet[0] == Self.version, Self.families.indices.contains(Int(packet[1])),
              packet[2] & 0xC0 == 0, packet[21] & 0x80 == 0,
              Self.checksum(packet.prefix(23)) == (UInt16(packet[23]) << 8 | UInt16(packet[24]))
        else { return nil }

        var colors: [WMThemeColorRole: WMThemeRGB] = [:]
        for (index, role) in Self.colorRoles.enumerated() {
            let start = 3 + index * 3
            if packet[2] & (1 << index) != 0 {
                colors[role] = WMThemeRGB(red: packet[start], green: packet[start + 1], blue: packet[start + 2])
            } else if packet[start...(start + 2)].contains(where: { $0 != 0 }) {
                return nil // Disallow hidden bytes for inherited color roles.
            }
        }

        let shapeBits = UInt16(packet[21]) << 8 | UInt16(packet[22])
        var radii: [WMThemeShapeRole: Int] = [:]
        for (index, role) in Self.shapeRoles.enumerated() {
            let step = Int((shapeBits >> (index * 3)) & 7)
            if step != 0 {
                guard Self.radiusSteps.indices.contains(step - 1) else { return nil }
                radii[role] = Self.radiusSteps[step - 1]
            }
        }
        self.init(family: Self.families[Int(packet[1])], colors: colors, radii: radii)
    }

    var code: String {
        // The initializer validates these indices; every emitted code is canonical.
        var packet: [UInt8] = [Self.version, UInt8(Self.families.firstIndex(of: family)!), 0]
        for (index, role) in Self.colorRoles.enumerated() {
            if let rgb = colors[role] {
                packet[2] |= 1 << index
                packet += [rgb.red, rgb.green, rgb.blue]
            } else {
                packet += [0, 0, 0]
            }
        }

        var shapeBits: UInt16 = 0
        for (index, role) in Self.shapeRoles.enumerated() {
            if let radius = radii[role] {
                let step = Self.radiusSteps.firstIndex(of: radius)! + 1
                shapeBits |= UInt16(step) << (index * 3)
            }
        }
        packet += [UInt8(shapeBits >> 8), UInt8(truncatingIfNeeded: shapeBits)]
        let crc = Self.checksum(packet[...])
        packet += [UInt8(crc >> 8), UInt8(truncatingIfNeeded: crc)]

        var glyphs: [UInt8] = []
        glyphs.reserveCapacity(Self.characterCount)
        var pending: UInt16 = 0
        var bits = 0
        for byte in packet {
            pending = (pending << 8) | UInt16(byte)
            bits += 8
            while bits >= 5 {
                bits -= 5
                glyphs.append(Self.alphabet[Int((pending >> bits) & 31)])
            }
            pending &= (1 << bits) - 1
        }
        return String(decoding: glyphs, as: UTF8.self)
    }

    /// CRC-16/CCITT-FALSE, for typing mistakes only (not authentication).
    private static func checksum(_ bytes: ArraySlice<UInt8>) -> UInt16 {
        var crc: UInt16 = 0xFFFF
        for byte in bytes {
            crc ^= UInt16(byte) << 8
            for _ in 0..<8 {
                let highBitSet = crc & 0x8000 != 0
                crc <<= 1
                if highBitSet { crc ^= 0x1021 }
            }
        }
        return crc
    }
}
