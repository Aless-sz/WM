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
