import Foundation

/// Bounded UIKit sizing presets. iOS may negotiate a smaller height.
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
    var radius: Double { self == .square ? 2 : (self == .round ? 15 : 8) }

    var next: WMKeyCorners {
        switch self {
        case .standard: return .square
        case .square: return .round
        case .round: return .standard
        }
    }
}

struct WMKeyboardDimensions {
    static let preferredToolDiameter: Double = 38
    var size: WMKeyboardSize = .standard
    var expandedSpacing = false
    var insetSides = false
    // Android-inspired separate sizing for compact iPhone landscape. Nil
    // preserves the original compact-height mapping of the general preset.
    var compactSizeOverride: WMKeyboardSize? = nil

    var compactSizeLabel: String { compactSizeOverride?.label ?? "seguir general" }

    mutating func cycleCompactSize() {
        switch compactSizeOverride {
        case nil: compactSizeOverride = .compact
        case .compact?: compactSizeOverride = .standard
        case .standard?: compactSizeOverride = .tall
        case .tall?: compactSizeOverride = nil
        }
    }

    func height(compactVertical: Bool) -> Double {
        let selected = compactVertical ? (compactSizeOverride ?? size) : size
        return selected.height(compactVertical: compactVertical)
    }

    var columnGap: Double { expandedSpacing ? 7 : 5 }
    var rowGap: Double { expandedSpacing ? 8 : 6 }

    func edgeInset(availableWidth: Double) -> Double {
        // Never narrow an already small extension; keep the row accessible.
        guard availableWidth.isFinite, availableWidth >= 350 else { return 4 }
        return insetSides ? 10 : 4
    }
}


/// Pure geometry of Android PanelSlotState.toLocal: pin each opener edge
/// to the slot, then take the resulting center. No view or snapshot retained.
enum WMPanelRevealGeometry {
    struct Start {
        let pivot: CGPoint
        let scale: CGFloat
        let maskStart: CGRect?

        var maskCorner: CGFloat {
            guard let maskStart else { return 0 }
            return min(16, min(maskStart.width, maskStart.height) / 2)
        }
    }

    struct Close {
        let from: CGRect
        let to: CGRect
    }

    /// Fold into the opener clipped to the old slot, or scale gently from
    /// the top center if the destination no longer has that opener.
    static func close(in keyboard: CGRect, outgoing: CGRect, opener: CGRect?) -> Close? {
        guard start(in: keyboard, opener: nil) != nil,
              start(in: outgoing, opener: nil) != nil else { return nil }
        let slot = outgoing.intersection(keyboard)
        guard let target = start(in: slot, opener: opener) else { return nil }
        if let clipped = target.maskStart { return Close(from: slot, to: clipped) }
        let width = slot.width * target.scale
        let height = slot.height * target.scale
        return Close(from: slot, to: CGRect(x: slot.midX - width / 2, y: slot.minY,
                                            width: width, height: height))
    }

    static func start(in bounds: CGRect, opener: CGRect?) -> Start? {
        guard bounds.width >= 20, bounds.height >= 20,
              bounds.minX.isFinite, bounds.maxX.isFinite,
              bounds.minY.isFinite, bounds.maxY.isFinite,
              bounds.midX.isFinite, bounds.midY.isFinite else { return nil }
        guard let opener, !opener.isEmpty, !opener.isNull, !opener.isInfinite,
              opener.minX.isFinite, opener.maxX.isFinite,
              opener.minY.isFinite, opener.maxY.isFinite else {
            return Start(pivot: CGPoint(x: bounds.midX, y: bounds.minY), scale: 0.96, maskStart: nil)
        }

        func clamp(_ edge: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
            max(lo, min(edge, hi))
        }
        let left = clamp(opener.minX, bounds.minX, bounds.maxX)
        let right = clamp(opener.maxX, bounds.minX, bounds.maxX)
        let top = clamp(opener.minY, bounds.minY, bounds.maxY)
        let bottom = clamp(opener.maxY, bounds.minY, bounds.maxY)
        return Start(pivot: CGPoint(x: left + (right - left) / 2, y: top + (bottom - top) / 2),
                     scale: 0.85,
                     maskStart: CGRect(x: left, y: top, width: right - left, height: bottom - top))
    }
}

/// Local presets for the hint lane; neither the typed value nor the
/// alternates menu changes. No arbitrary offsets can move it off a key.
struct WMKeyHintStyle {
    enum Position: String, CaseIterable {
        case topEnd, bottomEnd, topStart, bottomStart, topCenter, bottomCenter

        var label: String {
            switch self {
            case .topEnd: return "arriba a la derecha"
            case .bottomEnd: return "abajo a la derecha"
            case .topStart: return "arriba a la izquierda"
            case .bottomStart: return "abajo a la izquierda"
            case .topCenter: return "arriba al centro"
            case .bottomCenter: return "abajo al centro"
            }
        }

        var next: Self {
            let index = Self.allCases.firstIndex(of: self) ?? 0
            return Self.allCases[(index + 1) % Self.allCases.count]
        }
    }

    enum Size: String, CaseIterable {
        case standard, large, small
        var points: CGFloat {
            switch self {
            case .standard: return 8.5
            case .large: return 10
            case .small: return 7
            }
        }

        var label: String {
            switch self {
            case .standard: return "estándar"
            case .large: return "grande"
            case .small: return "pequeña"
            }
        }

        var next: Self {
            let index = Self.allCases.firstIndex(of: self) ?? 0
            return Self.allCases[(index + 1) % Self.allCases.count]
        }
    }

    var position: Position = .topEnd
    var size: Size = .standard

    static func restore(position: String?, size: String?) -> Self {
        Self(position: position.flatMap(Position.init(rawValue:)) ?? .topEnd,
             size: size.flatMap(Size.init(rawValue:)) ?? .standard)
    }

    func frame(keySize: CGSize, hintSize: CGSize, primary: CGRect) -> CGRect? {
        let w = keySize.width, h = keySize.height
        let hw = hintSize.width.rounded(.up), hh = hintSize.height.rounded(.up)
        guard w.isFinite, h.isFinite, hw.isFinite, hh.isFinite,
              primary.minX.isFinite, primary.maxX.isFinite,
              primary.minY.isFinite, primary.maxY.isFinite,
              w > 0, h > 0, hw > 0, hh > 0, hw <= w - 8, hh <= h - 2 else { return nil }
        let x: CGFloat
        switch position {
        case .topStart, .bottomStart: x = 4
        case .topEnd, .bottomEnd: x = w - 4 - hw
        case .topCenter, .bottomCenter: x = (w - hw) / 2
        }
        let y: CGFloat
        switch position {
        case .topEnd, .topStart, .topCenter: y = 1
        case .bottomEnd, .bottomStart, .bottomCenter: y = h - 1 - hh
        }
        let result = CGRect(x: x, y: y, width: hw, height: hh)
        // Prioritize the actual key label in compact rows or large-text mode.
        return !primary.isEmpty && result.intersects(primary.insetBy(dx: -1, dy: -1)) ? nil : result
    }
}
