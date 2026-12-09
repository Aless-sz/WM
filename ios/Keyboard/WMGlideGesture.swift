import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Recognizes a single drag across letter keys. It fails pending touches
/// without delaying a tap or long press; cancellation never commits text.
final class WMGlideGesture: UIGestureRecognizer {
    struct Letter {
        let label: String
        let frame: CGRect
        let alternates: [String]
    }
    struct Board {
        let letters: [Letter]
        let width: CGFloat
        let bounds: CGRect
    }
    struct Request {
        let points: [WMGlidePoint]
        let centers: [WMNativeGlide.Key]
        let width: Float
    }

    var boardAtStart: (() -> Board?)?
    private var touch: UITouch?
    private var board: Board?
    private var start: CGPoint = .zero
    private var started: TimeInterval = 0
    private var lastTime: UInt32 = 0
    private var lastKey: String?
    private var visited = Set<UInt32>()
    private var session = WMGlideSession()
    private var result: Request?

    func takeRequest() -> Request? {
        defer { result = nil }
        return result
    }

    override func reset() {
        super.reset()
        touch = nil
        board = nil
        lastKey = nil
        lastTime = 0
        visited.removeAll()
        session.cancel()
        result = nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard touch == nil, touches.count == 1, let finger = touches.first,
              let board = boardAtStart?(), let view else {
            cancelStroke()
            return
        }
        let point = finger.location(in: view)
        guard let letter = hit(point, on: board), let scalar = WMGlideSession.normalizedKey(letter),
              session.begin(first: sample(point, at: 0), key: letter) else {
            cancelStroke()
            return
        }
        touch = finger
        self.board = board
        start = point
        started = finger.timestamp
        lastKey = letter
        visited.insert(scalar)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger = touch, touches.contains(finger), let view, let board else { return }
        let point = finger.location(in: view)
        guard capture(point, from: finger, on: board, final: false) else { return }
        if state == .possible, visited.count >= 3, hypot(point.x - start.x, point.y - start.y) >= board.width {
            state = .began
        } else if state == .began || state == .changed {
            state = .changed
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let finger = touch, touches.contains(finger), let board, let view,
              (state == .began || state == .changed),
              capture(finger.location(in: view), from: finger, on: board, final: true),
              let stroke = session.end() else {
            cancelStroke()
            return
        }
        // Base keys win over aliases. The Spanish ñ is a base key.
        var seen = Set<UInt32>()
        var centers = [WMNativeGlide.Key]()
        func add(_ label: String, at frame: CGRect) {
            guard let code = WMGlideSession.normalizedKey(label), seen.insert(code).inserted else { return }
            centers.append(.init(x: Float(frame.midX), y: Float(frame.midY), label: label))
        }
        for item in board.letters { add(item.label, at: item.frame) }
        for item in board.letters { for alias in item.alternates { add(alias, at: item.frame) } }
        result = Request(points: stroke.points, centers: centers, width: Float(board.width))
        state = .ended
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { cancelStroke() }

    private func sample(_ point: CGPoint, at time: UInt32) -> WMGlidePoint {
        .init(x: Float(point.x), y: Float(point.y), elapsedMilliseconds: time)
    }

    private func hit(_ point: CGPoint, on board: Board) -> String? {
        board.letters.first { letter in
            let inset = min(letter.frame.width, letter.frame.height) * 0.10
            return letter.frame.insetBy(dx: inset, dy: inset).contains(point)
        }?.label
    }

    private func capture(_ point: CGPoint, from finger: UITouch, on board: Board, final: Bool) -> Bool {
        let elapsed = (finger.timestamp - started) * 1000
        guard elapsed.isFinite, elapsed >= 0, elapsed <= Double(WMGlideSession.maximumDuration),
              board.bounds.insetBy(dx: -board.width * 0.35, dy: -board.width * 0.35).contains(point) else {
            cancelStroke()
            return false
        }
        let time = UInt32(elapsed.rounded(.down))
        let key = hit(point, on: board)
        if !final, key == lastKey, time < lastTime + 24 { return true }
        guard session.append(sample(point, at: time), key: key) else {
            cancelStroke()
            return false
        }
        lastKey = key
        lastTime = time
        if let key, let code = WMGlideSession.normalizedKey(key) { visited.insert(code) }
        return true
    }

    private func cancelStroke() {
        session.cancel()
        result = nil
        switch state {
        case .possible: state = .failed
        case .began, .changed: state = .cancelled
        default: break
        }
    }
}
