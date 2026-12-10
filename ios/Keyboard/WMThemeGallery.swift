import UIKit

/// Flat colors adapted from Android ThemeSpec.kt's built-in families.
/// Seeds are exact; adaptive siblings blend in sRGB instead of Compose's color space.
enum WMThemePreset: String, CaseIterable {
    case automatic, ocean, snow, forest, sunset, berry, mint, rose, sand, pitchBlack, allBlack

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
                         toolFill: wmRGB(0x1E2025))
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
    private let explicitToolFill: UIColor?
    var toolFill: UIColor { explicitToolFill ?? modifier }

    init(board: UIColor, key: UIColor, text: UIColor, modifier: UIColor, modifierText: UIColor,
         enter: UIColor, enterText: UIColor, space: UIColor, spaceText: UIColor,
         accent: UIColor, toolFill: UIColor? = nil) {
        self.board = board; self.key = key; self.text = text
        self.modifier = modifier; self.modifierText = modifierText
        self.enter = enter; self.enterText = enterText; self.space = space
        self.spaceText = spaceText; self.accent = accent; explicitToolFill = toolFill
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
        sample.backgroundColor = overrides[.board].colors?.fill ?? board
        sample.layer.cornerRadius = 8
        sample.isAccessibilityElement = true
        sample.accessibilityLabel = "Vista previa de colores y formas"
        sample.accessibilityIdentifier = "wm.k.editor.preview"
        let contrast: (fill: UIColor, ink: UIColor) = dark ? (.black, .white) : (.white, .black)
        let regular: (fill: UIColor, ink: UIColor) = strongerContrast ? contrast : (overrides[.letters].colors ?? (key, text))
        let modifierStyle: (fill: UIColor, ink: UIColor) = overrides[.modifiers].colors ?? (modifier, modifierText)
        let spaceStyle: (fill: UIColor, ink: UIColor) = strongerContrast ? contrast : (overrides[.space].colors ?? (space, spaceText))
        let enterStyle: (fill: UIColor, ink: UIColor) = overrides[.enter].colors ?? (enter, enterText)
        let tools = overrides[.toolbar].colors ?? (toolFill, text)
        let samples: [(String, (fill: UIColor, ink: UIColor), WMThemeShapeRole)] = [
            ("⇧", modifierStyle, .modifier), ("A", regular, .key), ("⎵", spaceStyle, .action),
            ("↵", enterStyle, .action), ("⚙", tools, .tool), ("á", (key, text), .popup)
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
        sample.backgroundColor = overrides[.board].colors?.fill ?? board
        sample.layer.cornerRadius = 8
        sample.isAccessibilityElement = true
        sample.accessibilityLabel = "Vista previa al pulsar letras, modificadores e Intro"
        sample.accessibilityIdentifier = "wm.k.editor.preview.pressed"
        let regular: (fill: UIColor, ink: UIColor) = strongerContrast
            ? (dark ? .black : .white, dark ? .white : .black)
            : (pressed[.key].colors ?? overrides[.letters].colors ?? (key, text))
        let modifierStyle = pressed[.modifier].colors ?? overrides[.modifiers].colors ?? (modifier, modifierText)
        let enterStyle = pressed[.enter].colors ?? overrides[.enter].colors ?? (enter, enterText)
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
