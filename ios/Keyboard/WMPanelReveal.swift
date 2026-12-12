import UIKit

/// Panel motion adapted from Android's PanelMotionSlot. Entry animates the
/// new panel; exit decorates only a newly allocated, blank color layer.
/// Never snapshot, retain outgoing views, read document data or change constraints.
@MainActor
final class WMPanelReveal {
    static let duration: CFTimeInterval = 0.190
    private static let key = "wm.panel.reveal"
    private weak var layer: CALayer?
    private weak var revealMask: CALayer?
    private weak var closingDecoration: CALayer?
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
        closingDecoration?.removeFromSuperlayer()
        closingDecoration = nil
        layer?.removeAnimation(forKey: Self.key)
        if let layer, let revealMask, layer.mask === revealMask {
            revealMask.removeAnimation(forKey: Self.key)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.mask = nil
            CATransaction.commit()
        }
        revealMask = nil
        layer = nil
    }

    /// The origin is an actual owned control, looked up before its old panel is
    /// detached. Keep only its rectangle for the short reveal, not its content.
    static func origin(for identifier: String, in keyboard: UIView, among root: UIView) -> CGRect? {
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
                    return frame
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

    func reveal(_ panel: UIView, from origin: CGRect?, in keyboard: UIView, enabled: Bool) {
        cancel()
        guard enabled, !UIAccessibility.isReduceMotionEnabled, let window = keyboard.window,
              panel.window === window else { return }
        let frame = panel.bounds
        let localOpener = origin.map { panel.convert($0, from: keyboard) }
        guard let geometry = WMPanelRevealGeometry.start(in: frame, opener: localOpener) else { return }
        let scale = geometry.scale
        let dx = (geometry.pivot.x - frame.midX) * (1 - scale)
        let dy = (geometry.pivot.y - frame.midY) * (1 - scale)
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
        // Android reveals through the clamped opener rectangle. A temporary
        // mask clips only incoming pixels, without changing size or hit areas.
        // Never replace a mask that the panel already owns.
        if let clip = geometry.maskStart, panel.layer.mask == nil {
            addMask(to: panel.layer, from: clip, to: frame, corner: geometry.maskCorner,
                    timing: group.timingFunction)
        }
        panel.layer.add(group, forKey: Self.key)
        layer = panel.layer
    }

    /// Return only geometry, before the outgoing panel is detached.
    static func bounds(of panel: UIView?, in keyboard: UIView) -> CGRect? {
        guard let panel, let window = keyboard.window, panel.window === window,
              !panel.isHidden, panel.alpha > 0 else { return nil }
        return panel.convert(panel.bounds, to: keyboard)
    }

    func close(from outgoing: CGRect, to opener: CGRect?, in keyboard: UIView, enabled: Bool) {
        cancel()
        guard enabled, !UIAccessibility.isReduceMotionEnabled, keyboard.window != nil,
              let geometry = WMPanelRevealGeometry.close(in: keyboard.bounds, outgoing: outgoing,
                                                         opener: opener) else { return }
        // Deliberately a plain CALayer (no UIView, accessibility element,
        // input blocking, text, raster source or link to an outgoing layer).
        let surface = CALayer()
        surface.backgroundColor = UIColor.gray.cgColor
        surface.opacity = 0
        surface.frame = geometry.to
        let duration: CFTimeInterval = 0.140
        func animate(_ path: String, from: Any, to: Any) -> CABasicAnimation {
            let a = CABasicAnimation(keyPath: path)
            a.fromValue = from
            a.toValue = to
            a.duration = duration
            return a
        }
        func center(_ r: CGRect) -> NSValue { NSValue(cgPoint: CGPoint(x: r.midX, y: r.midY)) }
        let group = CAAnimationGroup()
        group.animations = [
            animate("bounds", from: NSValue(cgRect: CGRect(origin: .zero, size: geometry.from.size)),
                    to: NSValue(cgRect: surface.bounds)),
            animate("position", from: center(geometry.from), to: center(geometry.to)),
            animate("opacity", from: 0.24, to: 0)
        ]
        group.duration = duration
        group.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0, 0.8, 0.15)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak surface] in
            Task { @MainActor in surface?.removeFromSuperlayer() }
        }
        keyboard.layer.addSublayer(surface)
        surface.add(group, forKey: Self.key)
        CATransaction.commit()
        closingDecoration = surface
    }

    private func addMask(to owner: CALayer, from clip: CGRect, to frame: CGRect, corner: CGFloat,
                         timing: CAMediaTimingFunction?) {
        let mask = CALayer()
        mask.backgroundColor = UIColor.black.cgColor
        mask.bounds = CGRect(origin: .zero, size: frame.size)
        mask.position = CGPoint(x: frame.midX, y: frame.midY)

        func animate(_ property: String, from: Any, to: Any) -> CABasicAnimation {
            let animation = CABasicAnimation(keyPath: property)
            animation.fromValue = from
            animation.toValue = to
            animation.duration = Self.duration
            return animation
        }

        let group = CAAnimationGroup()
        group.animations = [
            animate("bounds", from: NSValue(cgRect: CGRect(origin: .zero, size: clip.size)),
                    to: NSValue(cgRect: mask.bounds)),
            animate("position", from: NSValue(cgPoint: CGPoint(x: clip.midX, y: clip.midY)),
                    to: NSValue(cgPoint: mask.position)),
            animate("cornerRadius", from: corner, to: CGFloat.zero)
        ]
        group.timingFunction = timing
        group.duration = Self.duration

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak owner, weak mask] in
            // A prior completion cannot remove a newer or a panel-owned mask.
            Task { @MainActor in
                guard let owner, let mask, owner.mask === mask else { return }
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                owner.mask = nil
                CATransaction.commit()
            }
        }
        owner.mask = mask
        mask.add(group, forKey: Self.key)
        CATransaction.commit()
        revealMask = mask
    }
}
