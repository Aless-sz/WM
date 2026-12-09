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
