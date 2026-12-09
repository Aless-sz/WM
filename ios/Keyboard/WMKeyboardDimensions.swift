/// Bounded UIKit sizing input. These presets don't reproduce Android's
/// per-orientation sliders; iOS can negotiate a smaller height if needed.
enum WMKeyboardSize: String, CaseIterable {
    case compact, standard, tall

    var label: String {
        switch self {
        case .compact: return "compacta"
        case .standard: return "estándar"
        case .tall: return "alta"
        }
    }

    func height(compactVertical: Bool) -> Double {
        switch (self, compactVertical) {
        case (.compact, false): return 246
        case (.standard, false): return 270
        case (.tall, false): return 300
        case (.compact, true): return 184
        case (.standard, true): return 210
        case (.tall, true): return 232
        }
    }

    var next: WMKeyboardSize {
        switch self {
        case .compact: return .standard
        case .standard: return .tall
        case .tall: return .compact
        }
    }
}

enum WMKeyCorners: String {
    case standard, square, round
    var label: String {
        switch self {
        case .standard: return "redondeado"
        case .square: return "recto"
        case .round: return "muy redondeado"
        }
    }
    var radius: Double { self == .square ? 2 : (self == .round ? 15 : 10) }

    var next: WMKeyCorners {
        switch self {
        case .standard: return .square
        case .square: return .round
        case .round: return .standard
        }
    }
}

struct WMKeyboardDimensions {
    var size: WMKeyboardSize = .standard
    var expandedSpacing = false
    var insetSides = false

    var columnGap: Double { expandedSpacing ? 6 : 4 }
    var rowGap: Double { expandedSpacing ? 7 : 5 }

    func edgeInset(availableWidth: Double) -> Double {
        // Never narrow an already small extension; keep the row accessible.
        guard availableWidth.isFinite, availableWidth >= 350 else { return 4 }
        return insetSides ? 10 : 4
    }
}
