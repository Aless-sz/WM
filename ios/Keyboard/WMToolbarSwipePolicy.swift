/// Fixed, local-only actions for a downward gesture originating on the toolbar.
/// Never configurable to edit text, invoke a provider, or inspect the host.
enum WMToolbarSwipeAction: String, CaseIterable {
    case hide, toolbox, off

    static func restore(_ stored: String?, legacyHide: Bool) -> Self {
        stored.flatMap(Self.init(rawValue:)) ?? (legacyHide ? .hide : .off)
    }

    var title: String {
        switch self {
        case .hide: return "Ocultar"
        case .toolbox: return "Herramientas"
        case .off: return "Nada"
        }
    }

    var next: Self {
        switch self {
        case .hide: return .toolbox
        case .toolbox: return .off
        case .off: return .hide
        }
    }

    func accepts(ordinarySurface: Bool) -> Bool { ordinarySurface && self != .off }
}

/// The first movement past slop wins intent. A lateral or upward intent
/// cannot become a downward gesture when the finger changes direction.
struct WMToolbarSwipePolicy {
    enum Intent { case waiting, downward, rejected, fired }

    static let slop = 8.0
    static let triggerDistance = 48.0
    private(set) var intent = Intent.waiting

    mutating func move(dx: Double, dy: Double) -> Intent {
        guard intent == .waiting || intent == .downward else { return intent }
        guard dx.isFinite, dy.isFinite else { return cancel() }
        if intent == .waiting {
            if dy > Self.slop && dy >= abs(dx) { intent = .downward }
            else if abs(dx) > Self.slop || -dy > Self.slop { return cancel() }
        }
        if intent == .downward && dy > Self.triggerDistance { intent = .fired }
        return intent
    }

    @discardableResult
    mutating func cancel() -> Intent {
        intent = .rejected
        return intent
    }
}
