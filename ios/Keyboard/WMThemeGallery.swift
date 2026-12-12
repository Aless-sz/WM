import UIKit

/// Flat colors adapted from Android ThemeSpec.kt's built-in families.
/// Seeds are exact; adaptive siblings blend in sRGB instead of Compose's color space.
extension WMThemePreset {
    var isAlwaysDark: Bool { self == .pitchBlack || self == .allBlack }

    var title: String {
        switch self {
        case .automatic: return "Original"
        case .ocean: return "Océano"
        case .snow: return "Nieve"
        case .forest: return "Bosque"
        case .sunset: return "Atardecer"
        case .berry: return "Baya"
        case .mint: return "Menta"
        case .rose: return "Rosa"
        case .sand: return "Arena"
        case .pitchBlack: return "Negro profundo"
        case .allBlack: return "Todo negro"
        }
    }

    private var seed: UInt32 {
        switch self {
        case .automatic, .pitchBlack, .allBlack: return 0x4C8DF6
        case .ocean: return 0x3B82C4
        case .snow: return 0x5B7DB1
        case .forest: return 0x3E8E5A
        case .sunset: return 0xE07B39
        case .berry: return 0xB84A8E
        case .mint: return 0x4FA98F
        case .rose: return 0xC96A85
        case .sand: return 0xA98052
        }
    }

    func palette(dark: Bool, originalAccent: UIColor = .systemBlue) -> WMThemePalette {
        if self == .automatic {
            let text = wmRGB(dark ? 0xFFFFFF : 0x000000)
            let key = wmRGB(dark ? 0x404040 : 0xFFFFFF)
            let blue = originalAccent
            return .init(board: wmRGB(dark ? 0x1F1F1F : 0xDBDBDB), key: key, text: text,
                         modifier: blue, modifierText: .white, enter: blue, enterText: .white,
                         space: key, spaceText: text, accent: blue)
        }
        if self == .pitchBlack || self == .allBlack {
            // The Android Ocean family's AMOLED variants are dark intrinsically.
            let ink = wmRGB(0xE9E9EE)
            let modifier = wmRGB(0x101216)
            return .init(board: .black, key: wmRGB(0x1A1C21), text: ink,
                         modifier: modifier, modifierText: ink,
                         enter: self == .allBlack ? modifier : wmRGB(seed),
                         enterText: self == .allBlack ? ink : .black,
                         space: modifier, spaceText: ink, accent: wmRGB(0x82AFF9),
                         toolFill: wmRGB(0x1E2025),
                         suggestionFill: amoledSuggestionsRGB.map(wmRGB),
                         popupFill: amoledPopupRGB.map(wmRGB))
        }
        let text = wmRGB(dark ? 0xE9E9EE : 0x1B1C20)
        let key = dark ? wmBlend(0x2B2D34, seed, 0.12) : .white
        let r = wmLinear(Double(seed >> 16 & 255) / 255)
        let g = wmLinear(Double(seed >> 8 & 255) / 255)
        let b = wmLinear(Double(seed & 255) / 255)
        let luminosity = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return .init(board: dark ? wmBlend(0x121318, seed, 0.08) : wmBlend(0xE8EAF0, seed, 0.06),
                     key: key, text: text,
                     modifier: dark ? wmBlend(0x1E2026, seed, 0.12) : wmBlend(0xD7DAE2, seed, 0.10),
                     modifierText: text, enter: wmRGB(seed), enterText: luminosity >= 0.18 ? .black : .white,
                     space: key, spaceText: text,
                     accent: dark ? wmBlend(seed, 0xFFFFFF, 0.30) : wmBlend(seed, 0x000000, 0.12))
    }
}

struct WMThemePalette {
    let board: UIColor
    let key: UIColor
    let text: UIColor
    let modifier: UIColor
    let modifierText: UIColor
    let enter: UIColor
    let enterText: UIColor
    let space: UIColor
    let spaceText: UIColor
    let accent: UIColor
    let suggestionFill: UIColor?
    private let explicitPopupFill: UIColor?
    var popupFill: UIColor { explicitPopupFill ?? key }
    private let explicitToolFill: UIColor?
    var toolFill: UIColor { explicitToolFill ?? modifier }

    init(board: UIColor, key: UIColor, text: UIColor, modifier: UIColor, modifierText: UIColor,
         enter: UIColor, enterText: UIColor, space: UIColor, spaceText: UIColor,
         accent: UIColor, toolFill: UIColor? = nil, suggestionFill: UIColor? = nil, popupFill: UIColor? = nil) {
        self.board = board; self.key = key; self.text = text
        self.modifier = modifier; self.modifierText = modifierText
        self.enter = enter; self.enterText = enterText; self.space = space
        self.spaceText = spaceText; self.accent = accent; explicitToolFill = toolFill
        self.suggestionFill = suggestionFill
        explicitPopupFill = popupFill
    }
}

private func wmLinear(_ channel: Double) -> Double {
    channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
}

private func wmRGB(_ value: UInt32) -> UIColor {
    wmBlend(value, value, 0)
}

private func wmBlend(_ from: UInt32, _ to: UInt32, _ fraction: CGFloat) -> UIColor {
    func component(_ shift: Int) -> CGFloat {
        let a = CGFloat(from >> shift & 255) / 255
        let b = CGFloat(to >> shift & 255) / 255
        return a + (b - a) * fraction
    }
    return UIColor(red: component(16), green: component(8), blue: component(0), alpha: 1)
}

/// Scrollable keyboard-owned previews, with one accessible control per preset.
final class WMThemeGallery: UIScrollView {
    init(selected: WMThemePreset, dark: Bool, onSelect: @escaping (WMThemePreset) -> Void) {
        super.init(frame: .zero)
        accessibilityIdentifier = "wm.k.theme.gallery"
        alwaysBounceVertical = true
        let column = UIStackView()
        column.axis = .vertical
        column.spacing = 6
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            column.leadingAnchor.constraint(equalTo: contentLayoutGuide.leadingAnchor),
            column.trailingAnchor.constraint(equalTo: contentLayoutGuide.trailingAnchor),
            column.topAnchor.constraint(equalTo: contentLayoutGuide.topAnchor),
            column.bottomAnchor.constraint(equalTo: contentLayoutGuide.bottomAnchor),
            column.widthAnchor.constraint(equalTo: frameLayoutGuide.widthAnchor)
        ])
        let choices = WMThemePreset.allCases
        for start in stride(from: 0, to: choices.count, by: 2) {
            let row = UIStackView()
            row.spacing = 6
            row.distribution = .fillEqually
            column.addArrangedSubview(row)
            for index in start..<(start + 2) {
                guard choices.indices.contains(index) else {
                    row.addArrangedSubview(UIView())
                    continue
                }
                let choice = choices[index]
                let palette = choice.palette(dark: dark)
                let isSelected = selected == choice
                let card = UIButton(type: .system)
                card.accessibilityIdentifier = "wm.k.theme." + choice.rawValue
                card.accessibilityLabel = choice.title
                card.isSelected = isSelected
                if isSelected { card.accessibilityTraits.insert(.selected) }
                card.backgroundColor = palette.board
                card.layer.cornerRadius = 10
                card.layer.borderWidth = isSelected ? 2 : 1
                card.layer.borderColor = (isSelected ? palette.accent : palette.modifier).cgColor
                card.addAction(UIAction { _ in onSelect(choice) }, for: .touchUpInside)
                row.addArrangedSubview(card)

                let sample = UIStackView()
                sample.axis = .vertical
                sample.spacing = 5
                sample.isUserInteractionEnabled = false
                sample.accessibilityElementsHidden = true
                sample.translatesAutoresizingMaskIntoConstraints = false
                card.addSubview(sample)
                NSLayoutConstraint.activate([
                    sample.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 8),
                    sample.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -8),
                    sample.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
                    sample.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8)
                ])
                let title = UILabel()
                title.text = (isSelected ? "✓ " : "") + choice.title
                title.font = .preferredFont(forTextStyle: .footnote)
                title.adjustsFontForContentSizeCategory = true
                title.numberOfLines = 2
                title.textColor = palette.text
                sample.addArrangedSubview(title)

                let keys = UIStackView()
                keys.spacing = 4
                keys.distribution = .fillEqually
                sample.addArrangedSubview(keys)
                for (text, fill, ink) in [("⇧", palette.modifier, palette.modifierText),
                                          ("ñ", palette.key, palette.text), ("↵", palette.enter, palette.enterText)] {
                    let key = UILabel()
                    key.text = text
                    key.font = .systemFont(ofSize: 15, weight: .medium)
                    key.textAlignment = .center
                    key.textColor = ink
                    key.backgroundColor = fill
                    key.layer.cornerRadius = 5
                    key.layer.masksToBounds = true
                    key.heightAnchor.constraint(equalToConstant: 26).isActive = true
                    keys.addArrangedSubview(key)
                }
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) no disponible") }
}

extension WMThemeSwatch {
    var colors: (fill: UIColor, ink: UIColor)? {
        guard let rgb else { return nil }
        return (wmRGB(rgb), usesDarkInk ? .black : .white)
    }
}

extension WMThemePalette {
    func editorPreview(overrides: WMThemeOverrides, shapes: WMThemeShapeOverrides, baseKeyRadius: Double,
                       dark: Bool, strongerContrast: Bool) -> UIView {
        let sample = UIStackView()
        sample.spacing = 4
        sample.distribution = .fillEqually
        sample.isLayoutMarginsRelativeArrangement = true
        sample.layoutMargins = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        sample.backgroundColor = overrides.colors(for: .board)?.fill ?? board
        sample.layer.cornerRadius = 8
        sample.isAccessibilityElement = true
        sample.accessibilityLabel = "Vista previa de colores y formas"
        sample.accessibilityIdentifier = "wm.k.editor.preview"
        let contrast: (fill: UIColor, ink: UIColor) = dark ? (.black, .white) : (.white, .black)
        let regular: (fill: UIColor, ink: UIColor) = strongerContrast ? contrast : (overrides.colors(for: .letters) ?? (key, text))
        let modifierStyle: (fill: UIColor, ink: UIColor) = overrides.colors(for: .modifiers) ?? (modifier, modifierText)
        let spaceStyle: (fill: UIColor, ink: UIColor) = strongerContrast ? contrast : (overrides.colors(for: .space) ?? (space, spaceText))
        let enterStyle: (fill: UIColor, ink: UIColor) = overrides.colors(for: .enter) ?? (enter, enterText)
        let tools = overrides.colors(for: .toolbar) ?? (toolFill, text)
        let samples: [(String, (fill: UIColor, ink: UIColor), WMThemeShapeRole)] = [
            ("⇧", modifierStyle, .modifier), ("A", regular, .key), ("⎵", spaceStyle, .action),
            ("↵", enterStyle, .action), ("⚙", tools, .tool), ("á", (popupFill, text), .popup)
        ]
        for (title, colors, role) in samples {
            let radius = shapes.radius(for: role, baseKeyRadius: baseKeyRadius)
            let label = UILabel()
            label.text = title
            label.textAlignment = .center
            label.backgroundColor = role == .tool && radius == 0 ? .clear : colors.fill
            label.textColor = role == .tool && radius == 0 ? text : colors.ink
            label.layer.cornerRadius = CGFloat(min(radius, 14))
            label.layer.masksToBounds = true
            label.heightAnchor.constraint(equalToConstant: 28).isActive = true
            sample.addArrangedSubview(label)
        }
        return sample
    }
}

/// Tiny resizable UIColor images let UIControl handle highlight lifetime without
/// adding another touch recognizer or changing long-press/glide cancellation.
@MainActor
enum WMThemePressedArtwork {
    private static var cache: [WMThemeSwatch: UIImage] = [:]

    static func fill(_ swatch: WMThemeSwatch) -> UIImage? {
        if let cached = cache[swatch] { return cached }
        guard let colors = swatch.colors else { return nil }
        let size = CGSize(width: 1, height: 1)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.setFillColor(colors.fill.cgColor)
            context.cgContext.fill(CGRect(origin: .zero, size: size))
        }.resizableImage(withCapInsets: .zero, resizingMode: .stretch)
        cache[swatch] = image
        return image
    }
}

extension WMThemePalette {
    func pressedEditorPreview(overrides: WMThemeOverrides, pressed: WMThemePressedOverrides,
                              shapes: WMThemeShapeOverrides, baseKeyRadius: Double,
                              dark: Bool, strongerContrast: Bool) -> UIView {
        let sample = UIStackView()
        sample.spacing = 4
        sample.distribution = .fillEqually
        sample.isLayoutMarginsRelativeArrangement = true
        sample.layoutMargins = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        sample.backgroundColor = overrides.colors(for: .board)?.fill ?? board
        sample.layer.cornerRadius = 8
        sample.isAccessibilityElement = true
        sample.accessibilityLabel = "Vista previa al pulsar letras, modificadores e Intro"
        sample.accessibilityIdentifier = "wm.k.editor.preview.pressed"
        let regular: (fill: UIColor, ink: UIColor) = strongerContrast
            ? (dark ? .black : .white, dark ? .white : .black)
            : (pressed[.key].colors ?? overrides.colors(for: .letters) ?? (key, text))
        let modifierStyle = pressed[.modifier].colors ?? overrides.colors(for: .modifiers) ?? (modifier, modifierText)
        let enterStyle = pressed[.enter].colors ?? overrides.colors(for: .enter) ?? (enter, enterText)
        let samples: [(String, (fill: UIColor, ink: UIColor), WMThemeShapeRole)] = [
            ("A", regular, .key), ("⇧", modifierStyle, .modifier), ("↵", enterStyle, .action)
        ]
        for (title, colors, role) in samples {
            let label = UILabel()
            label.text = title
            label.textAlignment = .center
            label.backgroundColor = colors.fill
            label.textColor = colors.ink
            label.layer.cornerRadius = CGFloat(min(shapes.radius(for: role, baseKeyRadius: baseKeyRadius), 14))
            label.layer.masksToBounds = true
            label.heightAnchor.constraint(equalToConstant: 28).isActive = true
            sample.addArrangedSubview(label)
        }
        return sample
    }
}

extension WMThemeRGB {
    init(color: UIColor) {
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 1
        _ = color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ component: CGFloat) -> UInt8 {
            guard component.isFinite else { return 0 }
            return UInt8((min(max(component, 0), 1) * 255).rounded())
        }
        self.init(red: byte(r), green: byte(g), blue: byte(b))
    }

    var colors: (fill: UIColor, ink: UIColor) {
        (UIColor(red: CGFloat(red) / 255, green: CGFloat(green) / 255,
                 blue: CGFloat(blue) / 255, alpha: 1),
         usesDarkInk ? .black : .white)
    }
}

extension WMThemeOverrides {
    func colors(for role: WMThemeColorRole) -> (fill: UIColor, ink: UIColor)? {
        customRGB(for: role)?.colors ?? self[role].colors
    }
}


private final class WMThemeColorWheel: UIControl {
    private static let artwork = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 120)).image { context in
        var hsv = WMThemeEditorHSV(rgb: WMThemeRGB(red: 255, green: 0, blue: 0))
        for y in stride(from: 0, to: 120, by: 2) {
            for x in stride(from: 0, to: 120, by: 2) {
                let dx = Double(x - 59) / 60, dy = Double(y - 59) / 60
                guard hypot(dx, dy) <= 1 else { continue }
                hsv.chooseWheel(x: dx, y: dy)
                context.cgContext.setFillColor(hsv.rgb.colors.fill.cgColor)
                context.cgContext.fill(CGRect(x: x, y: y, width: 2, height: 2))
            }
        }
    }

    var onMove: ((Double, Double) -> Void)?
    var marker: (hue: Double, saturation: Double) = (0, 0) { didSet { setNeedsDisplay() } }

    private var wheelRect: CGRect {
        let edge = min(bounds.width, bounds.height) - 10
        guard edge > 0 else { return .zero }
        return CGRect(x: bounds.midX - edge / 2, y: bounds.midY - edge / 2, width: edge, height: edge)
    }

    override func draw(_ rect: CGRect) {
        let wheel = wheelRect
        guard wheel.width > 0 else { return }
        Self.artwork.draw(in: wheel)
        let angle = marker.hue * 2 * .pi
        let r = CGFloat(marker.saturation) * wheel.width / 2
        let point = CGPoint(x: wheel.midX + CGFloat(cos(angle)) * r,
                            y: wheel.midY + CGFloat(sin(angle)) * r)
        let cursor = UIBezierPath(ovalIn: CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10))
        UIColor.white.setStroke()
        cursor.lineWidth = 4
        cursor.stroke()
        UIColor.black.setStroke()
        cursor.lineWidth = 2
        cursor.stroke()
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        let p = touch.location(in: self), wheel = wheelRect
        guard wheel.width > 0,
              hypot(p.x - wheel.midX, p.y - wheel.midY) <= wheel.width / 2 else { return false }
        emit(p)
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        emit(touch.location(in: self))
        return true
    }

    private func emit(_ point: CGPoint) {
        let wheel = wheelRect
        guard wheel.width > 0 else { return }
        let r = wheel.width / 2
        onMove?(Double((point.x - wheel.midX) / r), Double((point.y - wheel.midY) / r))
    }
}

private final class WMThemeAlphaSample: UIView {
    var fill: UIColor = .clear { didSet { setNeedsDisplay() } }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let step = 8
        for y in stride(from: 0, to: Int(bounds.height.rounded(.up)), by: step) {
            for x in stride(from: 0, to: Int(bounds.width.rounded(.up)), by: step) {
                context.setFillColor(((x / step + y / step).isMultiple(of: 2) ? UIColor.white
                    : UIColor(white: 0.69, alpha: 1)).cgColor)
                context.fill(CGRect(x: x, y: y, width: step, height: step))
            }
        }
        context.setFillColor(fill.cgColor)
        context.fill(bounds)
    }
}

/// Keeps synchronous .valueChanged notifications from begin/endTracking inside
/// the same draft. Non-touch adjustments (including VoiceOver) remain discrete.
private final class WMThemeRGBChannelSlider: UISlider {
    var canBegin: (() -> Bool)?
    var finished: ((Bool) -> Void)?
    private(set) var trackingRGB = false

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        guard canBegin?() == true else { return false }
        trackingRGB = true
        let started = super.beginTracking(touch, with: event)
        if !started { finish(commit: false) }
        return started
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        super.endTracking(touch, with: event)
        finish(commit: touch != nil && window != nil)
    }

    override func cancelTracking(with event: UIEvent?) {
        super.cancelTracking(with: event)
        finish(commit: false)
    }

    private func finish(commit: Bool) {
        guard trackingRGB else { return }
        trackingRGB = false
        finished?(commit)
    }
}

/// Exact channel controls stay inside the keyboard's settings scroll and never open
/// an external picker. Each contrast sample updates during a drag, not just on release.
final class WMThemeRGBEditor: UIStackView {
    private var role: WMThemeColorRole = .letters
    private let valueForRole: (WMThemeColorRole) -> WMThemeRGB
    private let setValue: (WMThemeColorRole, WMThemeRGB?) -> Void
    private let sample = UILabel()
    private let picker = UIButton(type: .system)
    private let channels = (0..<3).map { _ in WMThemeRGBChannelSlider() }
    private weak var channelDrag: WMThemeRGBChannelSlider?
    private var presetButtons: [UIButton] = []
    private let draftTools = UIStackView()
    private let wheel = WMThemeColorWheel()
    private let brightness = UISlider()
    private let opacity = UISlider()
    private let alphaSample = WMThemeAlphaSample()
    private let hexReadout = UILabel()
    private let commitColor = UIButton(type: .system)
    private var hsv = WMThemeEditorHSV(rgb: .init(red: 0, green: 0, blue: 0))
    private var draftAlpha: UInt8 = 255
    private var hexDraft = ""

    init(valueForRole: @escaping (WMThemeColorRole) -> WMThemeRGB,
         setValue: @escaping (WMThemeColorRole, WMThemeRGB?) -> Void) {
        self.valueForRole = valueForRole
        self.setValue = setValue
        super.init(frame: .zero)
        axis = .vertical
        spacing = 2
        accessibilityIdentifier = "wm.k.editor.rgb"

        picker.showsMenuAsPrimaryAction = true
        picker.accessibilityIdentifier = "wm.k.editor.rgb.role"
        picker.heightAnchor.constraint(greaterThanOrEqualToConstant: 42).isActive = true
        addArrangedSubview(picker)

        sample.textAlignment = .center
        sample.font = .monospacedDigitSystemFont(ofSize: 16, weight: .semibold)
        sample.heightAnchor.constraint(equalToConstant: 36).isActive = true
        sample.layer.cornerRadius = 7
        sample.clipsToBounds = true
        sample.accessibilityIdentifier = "wm.k.editor.rgb.sample"
        addArrangedSubview(sample)

        for (index, name) in ["Rojo", "Verde", "Azul"].enumerated() {
            let row = UIStackView()
            row.spacing = 8
            row.alignment = .center
            let label = UILabel()
            label.text = name
            label.font = .systemFont(ofSize: 13, weight: .medium)
            label.textColor = .label
            label.isAccessibilityElement = false
            label.widthAnchor.constraint(equalToConstant: 44).isActive = true
            row.addArrangedSubview(label)
            let slider = channels[index]
            slider.minimumValue = 0
            slider.maximumValue = 255
            slider.isContinuous = true
            slider.accessibilityLabel = name
            slider.accessibilityIdentifier = "wm.k.editor.rgb." + ["red", "green", "blue"][index]
            slider.heightAnchor.constraint(greaterThanOrEqualToConstant: 35).isActive = true
            slider.canBegin = { [weak self, weak slider] in
                guard let self, let slider, self.window != nil, self.channelDrag == nil else { return false }
                self.channelDrag = slider
                return true
            }
            slider.addAction(UIAction { [weak self, weak slider] _ in
                guard let slider else { return }
                self?.channelChanged(slider)
            }, for: .valueChanged)
            slider.finished = { [weak self, weak slider] commit in
                guard let slider else { return }
                self?.finishChannelDrag(slider, commit: commit)
            }
            row.addArrangedSubview(slider)
            addArrangedSubview(row)
        }

        let reset = UIButton(type: .system)
        reset.setTitle("Restablecer este color", for: .normal)
        reset.accessibilityIdentifier = "wm.k.editor.rgb.reset"
        reset.heightAnchor.constraint(greaterThanOrEqualToConstant: 42).isActive = true
        reset.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.channelDrag = nil
            self.setValue(self.role, nil)
            self.refreshRole()
        }, for: .touchUpInside)
        addArrangedSubview(reset)
        buildColorDraft()
        buildPresetPalette()
        refreshRole()
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) no disponible") }


    private func buildColorDraft() {
        let insertionIndex = arrangedSubviews.count + 1
        let toggle = actionButton("Rueda HSV y hexadecimal", id: "advanced") { [weak self] in
            guard let self else { return }
            if self.draftTools.superview == nil {
                self.resetDraft(self.valueForRole(self.role))
                self.insertArrangedSubview(self.draftTools, at: insertionIndex)
            } else {
                self.removeArrangedSubview(self.draftTools)
                self.draftTools.removeFromSuperview()
            }
        }
        addArrangedSubview(toggle)
        draftTools.axis = .vertical
        draftTools.spacing = 3

        wheel.backgroundColor = .clear
        // RGB sliders and hex keys are accessible exact-channel alternatives.
        wheel.isAccessibilityElement = false
        wheel.heightAnchor.constraint(equalToConstant: 138).isActive = true
        wheel.onMove = { [weak self] x, y in
            guard let self else { return }
            self.hsv.chooseWheel(x: x, y: y)
            self.refreshDraft(rewriteHex: true)
        }
        draftTools.addArrangedSubview(wheel)

        for (slider, title) in [(brightness, "Brillo HSV"), (opacity, "Opacidad · solo vista previa")] {
            slider.accessibilityLabel = title
            slider.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                self.hsv.value = Double(self.brightness.value)
                self.draftAlpha = UInt8(clamping: Int((self.opacity.value * 255).rounded()))
                self.refreshDraft(rewriteHex: true)
            }, for: .valueChanged)
            draftTools.addArrangedSubview(slider)
        }

        alphaSample.heightAnchor.constraint(equalToConstant: 26).isActive = true
        alphaSample.clipsToBounds = true
        alphaSample.layer.cornerRadius = 6
        draftTools.addArrangedSubview(alphaSample)

        hexReadout.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        hexReadout.textAlignment = .center
        hexReadout.accessibilityIdentifier = "wm.k.editor.rgb.hex.draft"
        draftTools.addArrangedSubview(hexReadout)
        for keys in ["0123", "4567", "89AB", "CDEF"] {
            let row = UIStackView()
            row.distribution = .fillEqually
            for char in keys {
                row.addArrangedSubview(actionButton(String(char), id: "hex." + String(char)) { [weak self] in
                    guard let self, self.hexDraft.utf8.count < 8 else { return }
                    self.hexDraft.append(char)
                    self.parseDraft()
                })
            }
            draftTools.addArrangedSubview(row)
        }
        let editing = UIStackView()
        editing.distribution = .fillEqually
        editing.addArrangedSubview(actionButton("Limpiar", id: "hex.clear") { [weak self] in
            self?.hexDraft = ""
            self?.parseDraft()
        })
        editing.addArrangedSubview(actionButton("Borrar último", id: "hex.erase") { [weak self] in
            guard let self, !self.hexDraft.isEmpty else { return }
            self.hexDraft.removeLast()
            self.parseDraft()
        })
        draftTools.addArrangedSubview(editing)

        commitColor.setTitle("Aplicar color opaco", for: .normal)
        commitColor.accessibilityIdentifier = "wm.k.editor.rgb.advanced.apply"
        commitColor.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        commitColor.addAction(UIAction { [weak self] _ in
            guard let self, case .color(let selected) = WMThemeEditorRGBA.parse(self.hexDraft, currentAlpha: self.draftAlpha),
                  let rgb = selected.opaqueRGB else { return }
            self.apply(rgb)
        }, for: .touchUpInside)
        draftTools.addArrangedSubview(commitColor)
    }

    private func actionButton(_ title: String, id: String, action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.accessibilityIdentifier = "wm.k.editor.rgb." + id
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }

    private func resetDraft(_ rgb: WMThemeRGB) {
        hsv = WMThemeEditorHSV(rgb: rgb)
        draftAlpha = 255
        refreshDraft(rewriteHex: true)
    }

    private func parseDraft() {
        if case .color(let parsed) = WMThemeEditorRGBA.parse(hexDraft, currentAlpha: draftAlpha) {
            hsv = WMThemeEditorHSV(rgb: parsed.rgb)
            draftAlpha = parsed.alpha
        }
        refreshDraft(rewriteHex: false)
    }

    private func refreshDraft(rewriteHex: Bool) {
        let color = WMThemeEditorRGBA(rgb: hsv.rgb, alpha: draftAlpha)
        if rewriteHex { hexDraft = String(color.hex.dropFirst()) }
        wheel.marker = (hsv.hue, hsv.saturation)
        brightness.value = Float(hsv.value)
        opacity.value = Float(draftAlpha) / 255
        brightness.accessibilityValue = "\(Int((hsv.value * 100).rounded())) %"
        opacity.accessibilityValue = "\(Int((Double(draftAlpha) * 100 / 255).rounded())) %"
        alphaSample.fill = color.rgb.colors.fill.withAlphaComponent(CGFloat(color.alpha) / 255)
        let parsed = WMThemeEditorRGBA.parse(hexDraft, currentAlpha: draftAlpha)
        let notice: String
        if case .color(let selected) = parsed {
            commitColor.isEnabled = selected.opaqueRGB != nil
            notice = commitColor.isEnabled ? "" : " · transparencia no guardada"
        } else {
            notice = " · introduce 3, 6 u 8 dígitos"
            commitColor.isEnabled = false
        }
        hexReadout.text = "#" + hexDraft + notice
    }

    private func buildPresetPalette() {
        let label = UILabel()
        label.text = "Colores predefinidos"
        label.font = .preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityTraits.insert(.header)
        addArrangedSubview(label)

        let palette = WMThemeRGB.androidEditorPresets
        let columns = 5
        for start in stride(from: 0, to: palette.count, by: columns) {
            let row = UIStackView()
            row.distribution = .fillEqually
            row.spacing = 4
            addArrangedSubview(row)
            for index in start..<(start + columns) {
                guard palette.indices.contains(index) else {
                    row.addArrangedSubview(UIView())
                    continue
                }

                let rgb = palette[index]
                let button = UIButton(type: .system)
                let colors = rgb.colors
                button.backgroundColor = colors.fill
                button.setTitleColor(colors.ink, for: .normal)
                button.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
                button.layer.cornerRadius = 8
                button.layer.borderWidth = 1
                button.layer.borderColor = colors.ink.withAlphaComponent(0.5).cgColor
                button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
                button.accessibilityLabel = "Color " + rgb.hex
                button.accessibilityIdentifier = "wm.k.editor.rgb.preset." + String(rgb.hex.dropFirst())
                button.addAction(UIAction { [weak self] _ in self?.apply(rgb) }, for: .touchUpInside)
                row.addArrangedSubview(button)
                presetButtons.append(button)
            }
        }
    }

    private func refreshRole() {
        channelDrag = nil
        picker.setTitle("Color RGB · " + role.label, for: .normal)
        picker.menu = UIMenu(title: "Superficie", children: WMThemeColorRole.allCases.map { choice in
            UIAction(title: choice.label, state: choice == role ? .on : .off) { [weak self] _ in
                self?.role = choice
                self?.refreshRole()
            }
        })
        let rgb = valueForRole(role)
        show(rgb)
        resetDraft(rgb)
    }

    private var channelRGB: WMThemeRGB {
        let bytes = channels.map { UInt8(clamping: Int($0.value.rounded())) }
        return WMThemeRGB(red: bytes[0], green: bytes[1], blue: bytes[2])
    }

    private func channelChanged(_ slider: WMThemeRGBChannelSlider) {
        guard window != nil else { return }
        if slider.trackingRGB {
            guard channelDrag === slider else { return }
            show(channelRGB, except: slider)
        } else if channelDrag == nil {
            // VoiceOver and other non-touch changes don't run touch tracking.
            commitChannels()
        }
    }

    private func finishChannelDrag(_ slider: WMThemeRGBChannelSlider, commit: Bool) {
        guard channelDrag === slider else { return }
        channelDrag = nil
        if commit, window != nil {
            commitChannels()
        } else {
            show(valueForRole(role))
        }
    }

    private func commitChannels() {
        let candidate = channelRGB
        let current = valueForRole(role)
        guard candidate != current else {
            // Don't replace an inherited role when a drag returned to its start.
            show(current)
            return
        }
        apply(candidate)
    }

    private func apply(_ rgb: WMThemeRGB) {
        channelDrag = nil
        setValue(role, rgb)
        // An atomic write may fail; repaint from the authoritative appearance.
        let current = valueForRole(role)
        show(current)
        resetDraft(current)
    }

    private func show(_ rgb: WMThemeRGB, except activeSlider: WMThemeRGBChannelSlider? = nil) {
        let colors = rgb.colors
        sample.text = rgb.hex
        sample.accessibilityLabel = role.label + " " + rgb.hex
        sample.backgroundColor = colors.fill
        sample.textColor = colors.ink
        for (button, preset) in zip(presetButtons, WMThemeRGB.androidEditorPresets) {
            let selected = rgb == preset
            button.setTitle(selected ? "✓" : nil, for: .normal)
            if selected { button.accessibilityTraits.insert(.selected) }
            else { button.accessibilityTraits.remove(.selected) }
        }
        for (slider, component) in zip(channels, [rgb.red, rgb.green, rgb.blue]) {
            if slider !== activeSlider { slider.value = Float(component) }
            slider.accessibilityValue = "\(component) de 255"
        }
    }
}
