import Foundation

/// Bounded presets inside the Android WM 100–800 ms range.
/// Existing installs retain the original iOS 300 ms behavior by default.
enum WMAlternateHoldTiming: Int, CaseIterable {
    case fast = 200, standard = 300, patient = 450, deliberate = 600

    static func restore(_ raw: Int?) -> Self {
        raw.flatMap(Self.init(rawValue:)) ?? .standard
    }

    var seconds: TimeInterval { Double(rawValue) / 1_000 }
    var label: String { "\(rawValue) ms" }

    var next: Self {
        switch self {
        case .fast: return .standard
        case .standard: return .patient
        case .patient: return .deliberate
        case .deliberate: return .fast
        }
    }
}

/// Interaction metrics follow Android KeyboardScreen's AlternatesHold. Frames
/// stay in keyboard coordinates while the presentation animates independently.
struct WMAlternatePlacement {
    static let maximumEntries = 24
    static let steeringDistance: CGFloat = 12
    static let reach: CGFloat = 24
    // KeyboardScreen.kt AlternatesPopup reference: 18sp at the default scale.
    static let nominalGlyphPointSize: CGFloat = 18

    let panel: CGRect
    let entries: [CGRect]
    let anchor: CGRect

    init?(bounds: CGRect, anchor: CGRect, count: Int) {
        guard count > 0, count <= Self.maximumEntries,
              [bounds, anchor].allSatisfy({ rect in
                  rect.minX.isFinite && rect.minY.isFinite && rect.maxX.isFinite && rect.maxY.isFinite
                      && rect.width.isFinite && rect.height.isFinite
              }),
              bounds.width >= 82, bounds.height >= 60,
              !anchor.isEmpty, !anchor.isNull, bounds.intersects(anchor) else { return nil }
        let margin: CGFloat = 6
        let padding: CGFloat = 4
        let usableWidth = bounds.width - 2 * (margin + padding)
        // Clamp to the known entry bound before converting floating-point width to Int.
        let columns = max(1, Int(min(CGFloat(count), usableWidth / 38)))
        let cellWidth = min(42, usableWidth / CGFloat(columns))
        let rowCount = (count + columns - 1) / columns
        let cellHeight = min(38, (bounds.height - 2 * (margin + padding)) / CGFloat(rowCount))
        guard cellHeight >= 24 else { return nil }
        let width = cellWidth * CGFloat(columns) + padding * 2
        let height = cellHeight * CGFloat(rowCount) + padding * 2
        let minX = bounds.minX + margin
        let maxX = bounds.maxX - margin - width
        let rightward = anchor.midX - cellWidth / 2 - padding
        let leftward = anchor.midX + cellWidth / 2 + padding - width
        let mirror = rightward > maxX && (leftward >= minX || anchor.midX >= bounds.midX)
        let x = min(maxX, max(minX, mirror ? leftward : rightward))
        let upper = anchor.minY - height - 4
        let lower = anchor.maxY + 4
        let above = upper >= bounds.minY + margin || lower + height > bounds.maxY - margin
        let y = min(bounds.maxY - margin - height, max(bounds.minY + margin, above ? upper : lower))

        self.anchor = anchor
        panel = CGRect(x: x, y: y, width: width, height: height)
        entries = (0..<count).map { index in
            let lane = index % columns
            let column = mirror ? columns - 1 - lane : lane
            let depth = index / columns
            let row = above ? rowCount - 1 - depth : depth
            return CGRect(x: x + padding + CGFloat(column) * cellWidth,
                          y: y + padding + CGFloat(row) * cellHeight,
                          width: cellWidth, height: cellHeight)
        }
    }

    func selection(at pointer: CGPoint, origin: CGPoint, steering: inout Bool) -> (index: Int, aim: CGPoint)? {
        guard pointer.x.isFinite, pointer.y.isFinite, origin.x.isFinite, origin.y.isFinite else { return nil }
        if !steering {
            guard hypot(pointer.x - origin.x, pointer.y - origin.y) >= Self.steeringDistance else {
                return (0, CGPoint(x: entries[0].midX, y: entries[0].midY))
            }
            steering = true
        }
        let reachable = panel.union(anchor).insetBy(dx: -Self.reach, dy: -Self.reach)
        guard reachable.contains(pointer) else { return nil }
        let first = entries[0]
        let dx = min(first.width, max(-first.width, first.midX - origin.x))
        let shifted = CGPoint(x: pointer.x + dx, y: pointer.y + first.midY - origin.y)
        let touchLane = panel.insetBy(dx: -Self.reach, dy: -Self.reach)
        // Keep steering anchored to the hold's starting point. If the
        // translated point goes too far and the finger is already inside
        // the panel, it can instead pick that directly reached entry.
        let aim: CGPoint
        if touchLane.contains(shifted) { aim = shifted }
        else if panel.contains(pointer) { aim = pointer }
        else { return nil }
        let index = entries.indices.min { lhs, rhs in
            let a = entries[lhs], b = entries[rhs]
            return hypot(a.midX - aim.x, a.midY - aim.y) < hypot(b.midX - aim.x, b.midY - aim.y)
        }
        return index.map { ($0, aim) }
    }
}
