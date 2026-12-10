import UIKit

/// Incoming-panel motion adapted from Android's PanelMotionSlot. This operates
/// on the new panel's own layer only; it never copies the old board, accesses
/// the document, or animates anyone's constraints.
@MainActor
final class WMPanelReveal {
    static let duration: CFTimeInterval = 0.190
    private static let key = "wm.panel.reveal"
    private weak var layer: CALayer?
    private var motionObserver: NSObjectProtocol?

    init() {
        motionObserver = NotificationCenter.default.addObserver(
            forName: UIAccessibility.reduceMotionStatusDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                if UIAccessibility.isReduceMotionEnabled { self?.cancel() }
            }
        }
    }

    deinit {
        if let motionObserver { NotificationCenter.default.removeObserver(motionObserver) }
    }

    func cancel() {
        layer?.removeAnimation(forKey: Self.key)
        layer = nil
    }

    /// The origin is an actual owned control, looked up before its old panel is
    /// detached. Keep only its point for the short reveal, not its content.
    static func origin(for identifier: String, in keyboard: UIView, among root: UIView) -> CGPoint? {
        let bounds = keyboard.bounds
        guard keyboard.window != nil, !bounds.isEmpty else { return nil }
        var candidates = [root]
        var index = 0
        while index < candidates.count, index < 1_024 {
            let next = candidates[index]
            index += 1
            guard !next.isHidden, next.alpha > 0 else { continue }
            if next.accessibilityIdentifier == identifier {
                let frame = next.convert(next.bounds, to: keyboard).intersection(bounds)
                if !frame.isEmpty, !frame.isNull, !frame.isInfinite {
                    return CGPoint(x: frame.midX, y: frame.midY)
                }
            }
            // Known keyboard descendants only; avoid crawling content under an
            // unrelated collection/table or outside the extension altogether.
            if !(next is UIButton) && !(next is UICollectionView) && !(next is UITableView) {
                candidates.append(contentsOf: next.subviews)
            }
        }
        return nil
    }

    func reveal(_ panel: UIView, from origin: CGPoint?, in keyboard: UIView, enabled: Bool) {
        cancel()
        guard enabled, !UIAccessibility.isReduceMotionEnabled, let window = keyboard.window,
              panel.window === window else { return }
        let frame = panel.bounds
        guard frame.width >= 20, frame.height >= 20, frame.width.isFinite, frame.height.isFinite else { return }
        let scale: CGFloat = origin == nil ? 0.96 : 0.85
        let pivot = origin.map { panel.convert($0, from: keyboard) }
            ?? CGPoint(x: frame.midX, y: frame.minY)
        guard pivot.x.isFinite, pivot.y.isFinite else { return }
        let dx = (pivot.x - frame.midX) * (1 - scale)
        let dy = (pivot.y - frame.midY) * (1 - scale)
        let start = CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
        let grow = CABasicAnimation(keyPath: "transform")
        grow.fromValue = NSValue(caTransform3D: CATransform3DMakeAffineTransform(start))
        grow.toValue = NSValue(caTransform3D: panel.layer.transform)
        grow.duration = Self.duration

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = panel.layer.opacity
        fade.duration = Self.duration

        let group = CAAnimationGroup()
        group.animations = [grow, fade]
        group.duration = Self.duration
        group.timingFunction = CAMediaTimingFunction(controlPoints: 0.05, 0.7, 0.1, 1)
        panel.layer.add(group, forKey: Self.key)
        layer = panel.layer
    }
}
