import Foundation

/// A horizontal translation becomes bounded character offsets. Never reads host text.
struct WMSpaceCursor {
    private var sent = 0

    static func isHorizontal(x: Double, y: Double) -> Bool {
        x.isFinite && y.isFinite && abs(x) > abs(y)
    }

    mutating func advance(to points: Double) -> Int {
        guard points.isFinite else { return 0 }
        let target = Int(min(40, max(-40, points / 16)))
        let delta = target - sent
        sent = target
        return delta
    }
}
