import Foundation

var count = 0
var failures = 0
func check(_ name: String, _ condition: @autoclosure () -> Bool) {
    count += 1
    if condition() { print("PASS: \(name)") }
    else { failures += 1; print("FAIL: \(name)") }
}

let emptyV2 = "WM2-2A222222222222222222222222222222222222222222222222222222222237UA"
let rgbaV2 = "WM2-2A723JA32A3J222222222222222222222222222222223ZW22MZKA9KAJ3J24LCC"
let emptyV1 = "2622222222222222222222222222222222223AUX"
let existingV1 = "267442222222222222222222222229K26PJ24X64"
let opaque = WMVisualPresetCodeV2(family: .automatic, colors: [:], radii: [:])
let colored = WMVisualPresetCodeV2(family: .allBlack, colors: [
    .board: .init(red: 1, green: 2, blue: 3, alpha: 0),
    .suggestions: .init(red: 255, green: 128, blue: 4, alpha: 255),
    .alternates: .init(red: 20, green: 30, blue: 40, alpha: 128)
], radii: [.key: 0, .popup: 18])

check("empty independently encoded v2 vector", opaque != nil && opaque?.code == emptyV2 && WMVisualPresetCodeV2(code: emptyV2) == opaque)
check("RGBA independently encoded v2 vector", colored != nil && colored?.code == rgbaV2 && WMVisualPresetCodeV2(code: rgbaV2) == colored)
let decoded = WMVisualPresetCodeV2(code: rgbaV2)
check("explicit alpha zero differs from inherited role",
      decoded?.colors[.board]?.alpha == 0 && decoded?.colors[.letters] == nil)
check("new roles preserve full channels",
      decoded?.colors[.suggestions] == .init(red: 255, green: 128, blue: 4, alpha: 255)
      && decoded?.colors[.alternates] == .init(red: 20, green: 30, blue: 40, alpha: 128))
check("disallow unknown radii on construction",
      WMVisualPresetCodeV2(family: .automatic, colors: [:], radii: [.popup: 19]) == nil)
check("unchanged v1 fixtures and exact dispatch",
      WMVisualPresetCode(code: existingV1)?.code == existingV1
      && WMVisualPresetCode(code: emptyV1)?.code == emptyV1
      && WMVisualTransferCode(code: existingV1) == WMVisualPresetCode(code: existingV1).map { .v1($0) }
      && WMVisualTransferCode(code: rgbaV2) == colored.map { .v2($0) }
      && WMVisualPresetCode(code: rgbaV2) == nil && WMVisualPresetCodeV2(code: existingV1) == nil)
check("downgrade is lossless or refused",
      opaque?.losslessV1?.code == emptyV1 && colored?.losslessV1 == nil
      && WMVisualPresetCodeV2(family: .automatic, colors: [.letters: .init(red: 10, green: 20, blue: 30, alpha: 254)], radii: [:])?.losslessV1 == nil
      && WMVisualPresetCodeV2(family: .automatic, colors: [.alternates: .init(red: 0, green: 0, blue: 0, alpha: 255)], radii: [:])?.losslessV1 == nil
      && WMVisualPresetCodeV2(family: .automatic, colors: [.letters: .init(red: 10, green: 20, blue: 30, alpha: 255)], radii: [.key: 12])?.losslessV1?.colors[.letters]?.hex == "#0A141E")

let badPackets = [
    "WM2-26723JA32A3J222222222222222222222222222222223ZW22MZKA9KAJ3J24X88", // version with valid CRC
    "WM2-2A7J3JA32A3J222222222222222222222222222222223ZW22MZKA9KAJ3J25HA3", // family
    "WM2-2A725JA32A3J222222222222222222222222222222223ZW22MZKA9KAJ3J24S2D", // reserved mask
    "WM2-2A723JA32A3J22A222222222222222222222222222223ZW22MZKA9KAJ3J24J4P", // hidden color bytes
    "WM2-2A723JA32A3J222222222222222222222222222222223ZW22MZKA9KAJ5J24NQL", // reserved shape bit
    "WM2-2A723JA32A3J222222222222222222222222222222223ZW22MZKA9KAJ3J2GCEE", // unassigned radius
]
check("reject noncanonical packets despite valid checksums",
      badPackets.allSatisfy { WMVisualTransferCode(code: $0) == nil })
check("reject mixed formats, lengths, case, non-ASCII and separators",
      ["WM2-" + existingV1, String(rgbaV2.dropFirst(4)), String(rgbaV2.dropLast()), rgbaV2 + "2",
       rgbaV2 + "\n", rgbaV2.lowercased(), "Ｗ" + rgbaV2.dropFirst(), "WM2-" + String(repeating: "2", count: 8_192)]
        .allSatisfy { WMVisualTransferCode(code: $0) == nil })
let letters = Array("23456789ABCDEFGHJKLMNPQRSTUVWXYZ")
let packetChars = Array(rgbaV2)
check("reject all single-symbol payload corruptions",
      packetChars.indices.dropFirst(4).allSatisfy { i in
          letters.allSatisfy { replacement in
              guard replacement != packetChars[i] else { return true }
              var updated = packetChars
              updated[i] = replacement
              return WMVisualTransferCode(code: String(updated)) == nil
          }
      })

let fullColors = Dictionary(uniqueKeysWithValues: WMVisualPresetCodeV2.ColorRole.allCases.map {
    ($0, WMVisualPresetCodeV2.RGBA(red: $0.rawValue, green: 20, blue: 30, alpha: $0.rawValue * 36))
})
check("all families, roles and allowed radius steps round-trip",
      WMThemePreset.allCases.allSatisfy { family in
          WMThemeShapeOverrides.steps.allSatisfy { radius in
              let shape = Dictionary(uniqueKeysWithValues: WMThemeShapeRole.allCases.map { ($0, radius) })
              guard let code = WMVisualPresetCodeV2(family: family, colors: fullColors, radii: shape)
              else { return false }
              return WMVisualPresetCodeV2(code: code.code) == code
          }
      })
print("Visual v2: \(count - failures)/\(count) passed; \(failures) failed")
if failures != 0 { exit(1) }
