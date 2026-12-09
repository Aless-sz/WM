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
