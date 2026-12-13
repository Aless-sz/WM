import Foundation

/// Opaque preview only. The board sits on a known solid matte; the remaining
/// surfaces sit on that resolved board. This is not a keyboard render path.
enum WMVisualRGBAComposition {
    typealias Role = WMVisualPresetCodeV2.ColorRole

    struct Surface: Equatable {
        let fill: WMThemeRGB
        let ink: WMThemeRGB
        let ratio: Double
    }

    struct SurfaceStates: Equatable {
        let rest: Surface
        /// The board does not receive a press. All other roles have a sample.
        let pressed: Surface?
    }

    struct FaceShape: Equatable {
        let radius: Double
        let hasOverride: Bool
        let hidesFace: Bool
    }

    /// iOS reference geometry for the app's swatches only. The code has no
    /// board or suggestion radius, and carries no base keyboard shape.
    static func faceShape(_ role: Role, preset: WMVisualPresetCodeV2) -> FaceShape? {
        let shape: WMThemeShapeRole
        switch role {
        case .board, .suggestions: return nil
        case .letters: shape = .key
        case .modifiers: shape = .modifier
        case .space, .enter: shape = .action
        case .toolbar: shape = .tool
        case .alternates: shape = .popup
        }
        let overrides = WMThemeShapeOverrides(stored: Dictionary(
            uniqueKeysWithValues: preset.radii.map { ($0.key.rawValue, $0.value) }
        ))
        // The active toolbar defaults to a 38-point circle, independent of
        // key overrides; an explicit zero suppresses its background circle.
        let nominalKeyRadius: Double = 8
        let radius = shape == .tool
            ? (overrides[.tool].map { Double($0) } ?? 19)
            : overrides.radius(for: shape, baseKeyRadius: nominalKeyRadius)
        let hasOverride = overrides[shape] != nil || (shape != .tool && overrides[.key] != nil)
        return FaceShape(radius: radius, hasOverride: hasOverride, hidesFace: shape == .tool && radius == 0)
    }

    struct BackdropPair: Equatable {
        let light: SurfaceStates
        let dark: SurfaceStates
        let referenceInk: WMThemeRGB?

        func sample(darkMatte: Bool, pressed: Bool) -> Surface {
            let states = darkMatte ? dark : light
            return pressed ? states.pressed ?? states.rest : states.rest
        }

        // A separate diagnostic: what if the renderer keeps its idle label
        // when the face is pressed, instead of switching to preview ink?
        func retainedInkRatio(darkMatte: Bool) -> Double? {
            let states = darkMatte ? dark : light
            return states.pressed.map { WMVisualRGBAComposition.contrast(states.rest.ink, $0.fill) }
        }

        // The native theme ink remains fixed when comparing the two mattes.
        // This is distinct from the automatically readable preview ink.
        func referenceInkRatio(darkMatte: Bool, pressed: Bool) -> Double? {
            referenceInk.map { WMVisualRGBAComposition.contrast($0, sample(darkMatte: darkMatte, pressed: pressed).fill) }
        }

        func differs(pressed: Bool) -> Bool {
            sample(darkMatte: false, pressed: pressed).fill != sample(darkMatte: true, pressed: pressed).fill
        }
    }

    /// Hold the reference theme constant across both mattes. Changing both the
    /// palette and the matte would mix transparency with a theme change.
    static func compareBackdrops(_ preset: WMVisualPresetCodeV2, defaults: [Role: WMThemeRGB],
                                 referenceInks: [Role: WMThemeRGB]? = nil,
                                 keyPressOverlay: WMVisualPresetCodeV2.RGBA? = nil) -> [Role: BackdropPair]? {
        guard let light = resolveStates(preset, defaults: defaults, matte: white,
                                        referenceInks: referenceInks, keyPressOverlay: keyPressOverlay),
              let dark = resolveStates(preset, defaults: defaults, matte: black,
                                       referenceInks: referenceInks, keyPressOverlay: keyPressOverlay)
        else { return nil }
        var pairs: [Role: BackdropPair] = [:]
        for role in Role.allCases {
            guard let a = light[role], let b = dark[role] else { return nil }
            pairs[role] = BackdropPair(light: a, dark: b, referenceInk: referenceInks?[role])
        }
        return pairs
    }

    static func meetsNormalTextReference(_ ratio: Double) -> Bool {
        ratio.isFinite && ratio >= 4.5
    }

    // ThemeSpec.kt:1994, Android Frost wallpaper. Opt-in reference sample only;
    // neither the opacity nor the pressed artwork is encoded by WM2.
    static let frostPress = WMVisualPresetCodeV2.RGBA(red: 255, green: 255, blue: 255, alpha: 0x73)

    static let black = WMThemeRGB(red: 0, green: 0, blue: 0)
    static let white = WMThemeRGB(red: 255, green: 255, blue: 255)

    /// Source-over on a solid encoded-sRGB backdrop, rounded once to 8 bits.
    static func composite(_ source: WMVisualPresetCodeV2.RGBA, over background: WMThemeRGB) -> WMThemeRGB {
        let alpha = Int(source.alpha)
        func byte(_ source: UInt8, _ backdrop: UInt8) -> UInt8 {
            UInt8((Int(source) * alpha + Int(backdrop) * (255 - alpha) + 127) / 255)
        }
        return .init(red: byte(source.red, background.red),
                     green: byte(source.green, background.green),
                     blue: byte(source.blue, background.blue))
    }

    static func luminance(_ rgb: WMThemeRGB) -> Double {
        func linear(_ byte: UInt8) -> Double {
            let s = Double(byte) / 255
            return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(rgb.red) + 0.7152 * linear(rgb.green) + 0.0722 * linear(rgb.blue)
    }

    static func contrast(_ first: WMThemeRGB, _ second: WMThemeRGB) -> Double {
        let a = luminance(first), b = luminance(second)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    static func readable(_ fill: WMThemeRGB) -> Surface {
        let light = contrast(white, fill)
        let dark = contrast(black, fill)
        return dark >= light ? .init(fill: fill, ink: black, ratio: dark)
                             : .init(fill: fill, ink: white, ratio: light)
    }

    /// An absent override inherits the role default; alpha 0 instead exposes
    /// the backing layer. An incomplete reference palette is rejected.
    static func resolve(_ preset: WMVisualPresetCodeV2, defaults: [Role: WMThemeRGB],
                        matte: WMThemeRGB) -> [Role: Surface]? {
        guard Role.allCases.allSatisfy({ defaults[$0] != nil }),
              let baseBoard = defaults[.board] else { return nil }
        let board = preset.colors[.board].map { composite($0, over: matte) } ?? baseBoard
        var result: [Role: Surface] = [.board: readable(board)]
        for role in Role.allCases where role != .board {
            guard let fallback = defaults[role] else { return nil }
            let fill = preset.colors[role].map { composite($0, over: board) } ?? fallback
            result[role] = readable(fill)
        }
        return result
    }

    /// Android's ThemeSpec fallback shades the letter face a quarter of the
    /// way toward its label. Keys share the result, with related tool and chip
    /// active colors following it when absent. This reference uses the
    /// resolved face and theme ink when available in encoded sRGB, not Compose
    /// interpolation, theme textures or independent pressed label overrides.
    static func resolveStates(_ preset: WMVisualPresetCodeV2, defaults: [Role: WMThemeRGB],
                              matte: WMThemeRGB, referenceInks: [Role: WMThemeRGB]? = nil,
                              keyPressOverlay: WMVisualPresetCodeV2.RGBA? = nil)
        -> [Role: SurfaceStates]? {
        guard referenceInks.map({ inks in Role.allCases.allSatisfy { inks[$0] != nil } }) ?? true,
              let rest = resolve(preset, defaults: defaults, matte: matte),
              let letters = rest[.letters] else { return nil }

        let keyPress = keyPressOverlay ?? derivedPress(letters, referenceInk: referenceInks?[.letters])
        var result: [Role: SurfaceStates] = [:]
        for role in Role.allCases {
            guard let normal = rest[role] else { return nil }
            let pressed: Surface?
            switch role {
            case .board:
                pressed = nil
            case .alternates:
                // This stands in for a selected cell on the popup. The popup
                // background itself stays fixed, like the board.
                pressed = readable(composite(derivedPress(normal, referenceInk: referenceInks?[role]), over: normal.fill))
            case .letters, .modifiers, .space, .enter, .toolbar, .suggestions:
                pressed = readable(composite(keyPress, over: normal.fill))
            }
            result[role] = SurfaceStates(rest: normal, pressed: pressed)
        }
        return result
    }

    private static func derivedPress(_ normal: Surface, referenceInk: WMThemeRGB?) -> WMVisualPresetCodeV2.RGBA {
        let ink = referenceInk ?? normal.ink
        let fill = composite(.init(red: ink.red, green: ink.green, blue: ink.blue, alpha: 64),
                             over: normal.fill)
        return .init(red: fill.red, green: fill.green, blue: fill.blue, alpha: 255)
    }
}

