import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Downward toolbar-only pan. Nothing is consumed while intent is undecided.
/// A confirmed start cancels the underlying tap, but only crossing the full
/// threshold commits an action; a partial lift, competing touch or cancel never does.
final class WMToolbarSwipeGesture: UIGestureRecognizer {
    private weak var finger: UITouch?
    private var origin: CGPoint = .zero
    private var policy = WMToolbarSwipePolicy()

    override func reset() {
        super.reset()
        finger = nil
        origin = .zero
        policy = WMToolbarSwipePolicy()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard finger == nil, touches.count == 1, let touch = touches.first, let view else {
            failStroke()
            return
        }
        finger = touch
        origin = touch.location(in: view)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger, touches.contains(finger), let view else { return }
        let current = finger.location(in: view)
        switch policy.move(dx: Double(current.x - origin.x), dy: Double(current.y - origin.y)) {
        case .waiting: break
        case .rejected: failStroke()
        case .downward:
            if state == .possible { state = .began }
            else if state == .began || state == .changed { state = .changed }
        case .fired:
            // A sample can cross both thresholds at once. Send one completed action.
            if state == .possible || state == .began || state == .changed { state = .ended }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { failStroke() }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { failStroke() }

    private func failStroke() {
        policy.cancel()
        if state == .began || state == .changed { state = .cancelled }
        else if state == .possible { state = .failed }
    }
}
