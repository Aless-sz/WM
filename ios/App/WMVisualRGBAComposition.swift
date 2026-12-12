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
}
