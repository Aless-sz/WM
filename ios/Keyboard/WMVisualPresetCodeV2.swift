import Foundation

/// Wire only: no renderer, persistence, import entry point or apply action.
struct WMVisualPresetCodeV2: Equatable {
    enum ColorRole: UInt8, CaseIterable {
        case board = 0, letters = 1, modifiers = 2, space = 3, enter = 4, toolbar = 5
        case suggestions = 6, alternates = 7

        fileprivate var legacy: WMThemeColorRole? {
            switch self {
            case .board: return .board
            case .letters: return .letters
            case .modifiers: return .modifiers
            case .space: return .space
            case .enter: return .enter
            case .toolbar: return .toolbar
            case .suggestions, .alternates: return nil
            }
        }
    }

    struct RGBA: Equatable {
        let red: UInt8
        let green: UInt8
        let blue: UInt8
        let alpha: UInt8
    }

    static let prefix = "WM2-"
    static let characterCount = 68
    private static let packetBytes = 40
    private static let alphabet = Array("23456789ABCDEFGHJKLMNPQRSTUVWXYZ".utf8)
    private static let families: [WMThemePreset] = [
        .automatic, .ocean, .snow, .forest, .sunset, .berry, .mint, .rose, .sand, .pitchBlack, .allBlack
    ]
    private static let shapeRoles: [WMThemeShapeRole] = [.key, .modifier, .action, .tool, .popup]
    private static let radiusSteps = [0, 4, 8, 12, 16, 18]

    let family: WMThemePreset
    let colors: [ColorRole: RGBA]
    let radii: [WMThemeShapeRole: Int]

    init?(family: WMThemePreset, colors: [ColorRole: RGBA], radii: [WMThemeShapeRole: Int]) {
        guard Self.families.contains(family),
              radii.allSatisfy({ Self.shapeRoles.contains($0.key) && Self.radiusSteps.contains($0.value) })
        else { return nil }
        self.family = family
        self.colors = colors
        self.radii = radii
    }

    init?(code: String) {
        let glyphs = Array(code.utf8.prefix(Self.characterCount + 1))
        guard glyphs.count == Self.characterCount, glyphs.starts(with: Self.prefix.utf8) else { return nil }
        var packet: [UInt8] = []
        packet.reserveCapacity(Self.packetBytes)
        var pending: UInt16 = 0
        var bits = 0
        for glyph in glyphs.dropFirst(4) {
            guard let symbol = Self.alphabet.firstIndex(of: glyph) else { return nil }
            pending = (pending << 5) | UInt16(symbol)
            bits += 5
            if bits >= 8 {
                bits -= 8
                packet.append(UInt8(pending >> bits))
                pending &= (1 << bits) - 1
            }
        }

        guard bits == 0, packet.count == Self.packetBytes, packet[0] == 2,
              Self.families.indices.contains(Int(packet[1])), packet[2] == 0,
              packet[36] & 0x80 == 0,
              Self.checksum(packet.prefix(38)) == (UInt16(packet[38]) << 8 | UInt16(packet[39]))
        else { return nil }

        var colors: [ColorRole: RGBA] = [:]
        for role in ColorRole.allCases {
            let start = 4 + 4 * Int(role.rawValue)
            if packet[3] & (1 << role.rawValue) != 0 {
                colors[role] = RGBA(red: packet[start], green: packet[start + 1],
                                    blue: packet[start + 2], alpha: packet[start + 3])
            } else if packet[start..<(start + 4)].contains(where: { $0 != 0 }) {
                return nil
            }
        }

        let shapeBits = UInt16(packet[36]) << 8 | UInt16(packet[37])
        var radii: [WMThemeShapeRole: Int] = [:]
        for (index, role) in Self.shapeRoles.enumerated() {
            let step = Int((shapeBits >> (index * 3)) & 7)
            if step != 0 {
                guard Self.radiusSteps.indices.contains(step - 1) else { return nil }
                radii[role] = Self.radiusSteps[step - 1]
            }
        }
        self.init(family: Self.families[Int(packet[1])], colors: colors, radii: radii)
    }

    var code: String {
        var packet: [UInt8] = [2, UInt8(Self.families.firstIndex(of: family)!), 0, 0]
        for role in ColorRole.allCases {
            if let rgba = colors[role] {
                packet[3] |= 1 << role.rawValue
                packet += [rgba.red, rgba.green, rgba.blue, rgba.alpha]
            } else {
                packet += [0, 0, 0, 0]
            }
        }

        var shapeBits: UInt16 = 0
        for (index, role) in Self.shapeRoles.enumerated() {
            if let radius = radii[role] {
                shapeBits |= UInt16(Self.radiusSteps.firstIndex(of: radius)! + 1) << (index * 3)
            }
        }
        packet += [UInt8(shapeBits >> 8), UInt8(truncatingIfNeeded: shapeBits)]
        let crc = Self.checksum(packet[...])
        packet += [UInt8(crc >> 8), UInt8(truncatingIfNeeded: crc)]

        var glyphs = Array(Self.prefix.utf8)
        glyphs.reserveCapacity(Self.characterCount)
        var pending: UInt16 = 0
        var bits = 0
        for byte in packet {
            pending = (pending << 8) | UInt16(byte)
            bits += 8
            while bits >= 5 {
                bits -= 5
                glyphs.append(Self.alphabet[Int((pending >> bits) & 31)])
            }
            pending &= (1 << bits) - 1
        }
        return String(decoding: glyphs, as: UTF8.self)
    }

    /// Refuse rather than flatten any alpha or drop v2-only overrides.
    var losslessV1: WMVisualPresetCode? {
        var rgb: [WMThemeColorRole: WMThemeRGB] = [:]
        for (role, color) in colors {
            guard color.alpha == 255, let legacy = role.legacy else { return nil }
            rgb[legacy] = WMThemeRGB(red: color.red, green: color.green, blue: color.blue)
        }
        return WMVisualPresetCode(family: family, colors: rgb, radii: radii)
    }

    /// CRC-16/CCITT-FALSE detects typing errors, not authenticity.
    private static func checksum(_ bytes: ArraySlice<UInt8>) -> UInt16 {
        var crc: UInt16 = 0xFFFF
        for byte in bytes {
            crc ^= UInt16(byte) << 8
            for _ in 0..<8 {
                let carry = crc & 0x8000 != 0
                crc <<= 1
                if carry { crc ^= 0x1021 }
            }
        }
        return crc
    }
}

/// Pure dispatch for future callers; a malformed v2 never falls back to v1.
/// The existing entry panel deliberately continues to call the v1 decoder only.
enum WMVisualTransferCode: Equatable {
    case v1(WMVisualPresetCode)
    case v2(WMVisualPresetCodeV2)

    init?(code: String) {
        let bytes = code.utf8.prefix(WMVisualPresetCodeV2.characterCount + 1)
        if bytes.starts(with: WMVisualPresetCodeV2.prefix.utf8) {
            guard let decoded = WMVisualPresetCodeV2(code: code) else { return nil }
            self = .v2(decoded)
        } else {
            guard bytes.count == WMVisualPresetCode.characterCount,
                  let decoded = WMVisualPresetCode(code: code) else { return nil }
            self = .v1(decoded)
        }
    }
}
