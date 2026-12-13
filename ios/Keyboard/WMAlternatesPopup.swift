import UIKit

/// Floating in the keyboard's own public UIKit surface; never attaches a window to
/// the host app. Source interaction: Android KeyboardScreen.kt, AlternatesPopup.
@MainActor
final class WMAlternatesPopup: NSObject {
    struct Style {
        let surface: UIColor
        let ink: UIColor
        let selected: UIColor
        let selectedInk: UIColor
        let cornerRadius: CGFloat
        let animate: Bool
    }

    private final class Hold: UILongPressGestureRecognizer {
        let glyphs: [String]
        init(glyphs: [String], timing: WMAlternateHoldTiming) {
            self.glyphs = glyphs
            super.init(target: nil, action: nil)
            minimumPressDuration = timing.seconds
            allowableMovement = WMAlternatePlacement.steeringDistance
            numberOfTouchesRequired = 1
            cancelsTouchesInView = true
            delaysTouchesBegan = false
            delaysTouchesEnded = false
        }
    }

    private final class Overlay: UIControl {
        var onEscape: (() -> Void)?
        override func accessibilityPerformEscape() -> Bool {
            onEscape?()
            return true
        }
    }

    private weak var host: UIView?
    private weak var button: UIButton?
    private weak var activeHold: Hold?
    private var placement: WMAlternatePlacement?
    private var overlay: Overlay?
    private var panel: UIView?
    private var highlight: UIView?
    private var entries = [UIButton]()
    private var glyphs = [String]()
    private var origin: CGPoint = .zero
    private var steering = false
    private var index: Int?
    private var style: Style?
    private var motionObserver: NSObjectProtocol?
    private var openedViaAccessibility = false

    private let theme: () -> Style?
    private let displayed: (String) -> String
    private let onOpen: () -> Void
    private let onInsert: (String) -> Void

    init(host: UIView, theme: @escaping () -> Style?, displayed: @escaping (String) -> String,
         onOpen: @escaping () -> Void, onInsert: @escaping (String) -> Void) {
        self.host = host
        self.theme = theme
        self.displayed = displayed
        self.onOpen = onOpen
        self.onInsert = onInsert
        super.init()
        motionObserver = NotificationCenter.default.addObserver(
            forName: UIAccessibility.reduceMotionStatusDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                if UIAccessibility.isReduceMotionEnabled { self?.settleMotion() }
            }
        }
    }

    deinit {
        if let motionObserver { NotificationCenter.default.removeObserver(motionObserver) }
    }

    /// A system motion change may land during the grow or steering animation.
    /// Keep the modal and the selected index; do not commit or refocus anything.
    private func settleMotion() {
        guard let panel, let placement else { return }
        panel.layer.removeAllAnimations()
        highlight?.layer.removeAllAnimations()
        for entry in entries { entry.titleLabel?.layer.removeAllAnimations() }
        UIView.performWithoutAnimation {
            panel.transform = .identity
            let fixed = index.flatMap { selected -> (index: Int, aim: CGPoint)? in
                guard placement.entries.indices.contains(selected) else { return nil }
                let frame = placement.entries[selected]
                return (selected, CGPoint(x: frame.midX, y: frame.midY))
            }
            update(fixed, animated: false)
        }
    }

    func register(_ button: UIButton, glyphs values: [String], timing: WMAlternateHoldTiming) {
        var seen = Set<String>()
        let choices = Array(values.filter { !$0.isEmpty && $0.utf8.count <= 32 && seen.insert($0).inserted }
            .prefix(WMAlternatePlacement.maximumEntries))
        guard !choices.isEmpty else { return }
        let hold = Hold(glyphs: choices, timing: timing)
        hold.addTarget(self, action: #selector(held(_:)))
        button.addGestureRecognizer(hold)
        // VoiceOver and Switch Control can explicitly open a tap-based chooser.
        button.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "Mostrar caracteres alternativos") { [weak self, weak button] _ in
                guard let self, let button else { return false }
                return self.present(button, choices: choices, hold: nil, origin: nil)
            }
        ]
    }

    func dismiss() {
        overlay?.removeFromSuperview()
        overlay = nil
        panel = nil
        highlight = nil
        entries.removeAll()
        glyphs.removeAll()
        button = nil
        activeHold = nil
        placement = nil
        style = nil
        index = nil
        steering = false
        openedViaAccessibility = false
    }

    private func restoreAccessibilityFocus(to key: UIButton?) {
        // A canceled host interaction (rotation, field change, pressure, or
        // panel teardown) calls dismiss() directly and must not steal focus.
        guard overlay == nil, let host, let window = host.window, let key,
              key.window === window, key.isDescendant(of: host), !key.isHidden,
              key.isAccessibilityElement else { return }
        UIAccessibility.post(notification: .layoutChanged, argument: key)
    }

    private func cancelFromOverlay() {
        let previousKey = openedViaAccessibility ? button : nil
        dismiss()
        restoreAccessibilityFocus(to: previousKey)
    }

    @objc private func held(_ sender: UILongPressGestureRecognizer) {
        guard let hold = sender as? Hold, let key = hold.view as? UIButton, let host else { return }
        switch hold.state {
        case .began:
            _ = present(key, choices: hold.glyphs, hold: hold, origin: hold.location(in: host))
        case .changed:
            guard activeHold === hold else { return }
            move(hold.location(in: host))
        case .ended:
            guard activeHold === hold else { return }
            move(hold.location(in: host))
            if let index { choose(index) } else { dismiss() }
        case .cancelled, .failed:
            if activeHold === hold { dismiss() }
        default: break
        }
    }

    private func present(_ key: UIButton, choices: [String], hold: Hold?, origin point: CGPoint?) -> Bool {
        guard let host, let window = host.window, key.window === window,
              key.isDescendant(of: host), let theme = theme() else { return false }
        dismiss()
        onOpen()
        host.layoutIfNeeded()
        guard let layout = WMAlternatePlacement(bounds: host.bounds,
                                                anchor: key.convert(key.bounds, to: host),
                                                count: choices.count) else { return false }
        glyphs = choices
        button = key
        placement = layout
        style = theme
        origin = point ?? CGPoint(x: layout.anchor.midX, y: layout.anchor.midY)
        activeHold = hold
        openedViaAccessibility = hold == nil

        let shield = Overlay(frame: host.bounds)
        shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        shield.accessibilityViewIsModal = true
        shield.isAccessibilityElement = false
        shield.onEscape = { [weak self, weak shield] in
            guard let self, let shield, self.overlay === shield else { return }
            self.cancelFromOverlay()
        }
        shield.addAction(UIAction { [weak self, weak shield] _ in
            guard let self, let shield, self.overlay === shield else { return }
            self.cancelFromOverlay()
        }, for: .touchUpInside)
        host.addSubview(shield)

        let bubble = UIView(frame: layout.panel)
        bubble.backgroundColor = theme.surface
        bubble.layer.cornerRadius = theme.cornerRadius
        bubble.layer.shadowColor = UIColor.black.cgColor
        bubble.layer.shadowOpacity = 0.3
        bubble.layer.shadowOffset = CGSize(width: 0, height: 3)
        bubble.layer.shadowRadius = 7
        bubble.accessibilityIdentifier = "wm.k.alternates"
        shield.addSubview(bubble)

        let selection = UIView()
        selection.isUserInteractionEnabled = false
        selection.backgroundColor = theme.selected
        selection.layer.cornerRadius = min(8, theme.cornerRadius)
        selection.isHidden = true
        bubble.addSubview(selection)

        overlay = shield
        panel = bubble
        highlight = selection
        for (i, glyph) in choices.enumerated() {
            let item = UIButton(type: .system)
            item.frame = local(layout.entries[i], layout: layout)
            let output = displayed(glyph)
            item.setTitle(output, for: .normal)
            item.setTitleColor(theme.ink, for: .normal)
            item.titleLabel?.font = .systemFont(ofSize: WMAlternatePlacement.nominalGlyphPointSize)
            item.titleLabel?.adjustsFontSizeToFitWidth = true
            item.titleLabel?.minimumScaleFactor = 0.55
            item.accessibilityLabel = output
            item.accessibilityIdentifier = "wm.k.alternate." + glyph
            item.addAction(UIAction { [weak self, weak shield] _ in
                guard let self, let shield, self.overlay === shield else { return }
                self.choose(i)
            }, for: .touchUpInside)
            bubble.addSubview(item)
            entries.append(item)
        }
        if hold != nil { update((0, CGPoint(x: layout.entries[0].midX, y: layout.entries[0].midY)), animated: false) }
        if theme.animate && !UIAccessibility.isReduceMotionEnabled {
            let pivot = CGPoint(x: layout.anchor.midX - layout.panel.midX, y: layout.anchor.midY - layout.panel.midY)
            bubble.transform = CGAffineTransform(translationX: pivot.x * 0.4, y: pivot.y * 0.4).scaledBy(x: 0.6, y: 0.6)
            UIView.animate(withDuration: 0.14, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
                bubble.transform = .identity
            }
        }
        if hold == nil { UIAccessibility.post(notification: .layoutChanged, argument: entries.first) }
        return true
    }

    private func local(_ rect: CGRect, layout: WMAlternatePlacement) -> CGRect {
        rect.offsetBy(dx: -layout.panel.minX, dy: -layout.panel.minY)
    }

    private func move(_ pointer: CGPoint) {
        guard let placement else { return }
        let target = placement.selection(at: pointer, origin: origin, steering: &steering)
        update(target, animated: style?.animate == true && !UIAccessibility.isReduceMotionEnabled)
    }

    private func update(_ target: (index: Int, aim: CGPoint)?, animated: Bool) {
        guard let layout = placement, let highlight, let style else { return }
        let previous = index
        index = target?.index
        let apply = {
            if let target {
                let frame = layout.entries[target.index]
                var rect = self.local(frame.insetBy(dx: 1, dy: 1), layout: layout)
                if animated {
                    let x = min(frame.width * 0.12, max(-frame.width * 0.12, (target.aim.x - frame.midX) * 0.25))
                    let y = min(frame.height * 0.12, max(-frame.height * 0.12, (target.aim.y - frame.midY) * 0.25))
                    rect = rect.offsetBy(dx: x, dy: y)
                }
                highlight.frame = rect
            }
            highlight.isHidden = target == nil
            for (i, item) in self.entries.enumerated() {
                let selected = i == target?.index
                item.setTitleColor(selected ? style.selectedInk : style.ink, for: .normal)
                if selected { item.accessibilityTraits.insert(.selected) }
                else { item.accessibilityTraits.remove(.selected) }
                item.titleLabel?.transform = selected && animated ? CGAffineTransform(scaleX: 1.35, y: 1.35) : .identity
            }
        }
        if animated, previous != nil, target != nil {
            UIView.animate(withDuration: 0.08, delay: 0,
                           options: [.beginFromCurrentState, .allowUserInteraction, .curveEaseOut], animations: apply)
        } else { apply() }
    }

    private func choose(_ index: Int) {
        guard let host, let window = host.window, let button, button.window === window,
              button.isDescendant(of: host), glyphs.indices.contains(index) else {
            dismiss()
            return
        }
        let output = glyphs[index]
        let previousKey = openedViaAccessibility ? button : nil
        dismiss()
        onInsert(output)
        // Selecting a capitalized or alternate-layer key may redraw the board.
        // Never send an accessibility event targeting the discarded key.
        restoreAccessibilityFocus(to: previousKey)
    }
}
