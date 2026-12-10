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

/// Safe subset of Android's role-based theme editing: opaque, bundled swatches only.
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

    var usesDarkInk: Bool {
        guard let rgb else { return false }
        func linear(_ shift: Int) -> Double {
            let srgb = Double(rgb >> shift & 255) / 255
            return srgb <= 0.04045 ? srgb / 12.92 : pow((srgb + 0.055) / 1.055, 2.4)
        }
        // At the intersection both black and white exceed WCAG's 4.5:1
        // contrast ratio against an opaque sRGB background.
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0) >= 0.18
    }
}

struct WMThemeOverrides {
    private var choices: [WMThemeColorRole: WMThemeSwatch] = [:]

    init(stored: [String: String] = [:]) {
        for role in WMThemeColorRole.allCases {
            if let value = stored[role.rawValue], let swatch = WMThemeSwatch(rawValue: value), swatch != .preset {
                choices[role] = swatch
            }
        }
    }

    var stored: [String: String] {
        Dictionary(uniqueKeysWithValues: choices.map { ($0.key.rawValue, $0.value.rawValue) })
    }

    subscript(_ role: WMThemeColorRole) -> WMThemeSwatch { choices[role] ?? .preset }

    mutating func cycle(_ role: WMThemeColorRole) {
        let available = WMThemeSwatch.allCases
        guard let index = available.firstIndex(of: self[role]) else { return }
        let next = available[(index + 1) % available.count]
        choices[role] = next == .preset ? nil : next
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
