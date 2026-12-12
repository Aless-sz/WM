import SwiftUI
import UIKit

/// No editor field, pasteboard, storage, host text or apply action. Entry is
/// exclusively through buttons in the containing app's isolated screen.
struct WMVisualRGBAPreviewView: View {
    private typealias Role = WMVisualPresetCodeV2.ColorRole
    private static let glyphs = Array("23456789ABCDEFGHJKLMNPQRSTUVWXYZ")
    @State private var bodyCode = ""
    @State private var preset: WMVisualPresetCodeV2?
    @State private var invalid = false
    @State private var darkMatte = false

    var body: some View {
        Form {
            Section {
                Text("Vista previa solamente: no cambia la app ni el teclado. El tablero se dibuja sobre un fondo sólido y los otros siete roles, sobre el tablero.")
                Toggle("Fondo de referencia oscuro", isOn: $darkMatte)
                Button("Ver un ejemplo local") {
                    let sample = WMVisualPresetCodeV2(family: .allBlack,
                        colors: [.board: .init(red: 12, green: 24, blue: 40, alpha: 192),
                                 .letters: .init(red: 84, green: 132, blue: 242, alpha: 128),
                                 .suggestions: .init(red: 26, green: 30, blue: 43, alpha: 255),
                                 .alternates: .init(red: 176, green: 152, blue: 242, alpha: 160)], radii: [:])
                    if let sample {
                        bodyCode = String(sample.code.dropFirst(WMVisualPresetCodeV2.prefix.count))
                        preset = sample
                        invalid = false
                    }
                }
                .accessibilityIdentifier("wm.visual-v2-preview.example")
            }
            Section("Código RGBA v2") {
                Text(WMVisualPresetCodeV2.prefix + bodyCode)
                    .font(.caption.monospaced())
                    .accessibilityIdentifier("wm.visual-v2-preview.code")
                Text("\(bodyCode.utf8.count)/64 caracteres")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                ForEach(0..<4) { row in
                    HStack(spacing: 0) {
                        ForEach(Self.glyphs[(row * 8)..<(row * 8 + 8)], id: \.self) { glyph in
                            Button(String(glyph)) {
                                if bodyCode.utf8.count < 64 {
                                    bodyCode.append(glyph)
                                    resetPreview()
                                }
                            }
                            .buttonStyle(.borderless)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .disabled(bodyCode.utf8.count == 64)
                            .accessibilityIdentifier("wm.visual-v2-preview.key.\(glyph)")
                        }
                    }
                }
                Button("Borrar el último") {
                    if !bodyCode.isEmpty { bodyCode.removeLast(); resetPreview() }
                }
                .disabled(bodyCode.isEmpty)
                Button("Limpiar código") { bodyCode = ""; resetPreview() }
                    .disabled(bodyCode.isEmpty)
                Button("Ver contraste") {
                    preset = WMVisualPresetCodeV2(code: WMVisualPresetCodeV2.prefix + bodyCode)
                    invalid = preset == nil
                }
                .disabled(bodyCode.utf8.count != 64)
                .accessibilityIdentifier("wm.visual-v2-preview.show")
                if invalid { Text("Código RGBA v2 no válido.").foregroundStyle(.secondary) }
            }

            if let preset, let surfaces = resolved(preset) {
                Section("Ocho superficies · " + preset.family.title) {
                    ForEach(Role.allCases, id: \.rawValue) { role in
                        if let surface = surfaces[role] { swatch(role, surface) }
                    }
                    Text("Contraste WCAG de referencia para texto sólido sobre el color compuesto. No certifica la interfaz final del teclado.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Vista previa RGBA")
        .onDisappear { bodyCode = ""; resetPreview() }
    }

    private func resetPreview() { preset = nil; invalid = false }

    private func resolved(_ preset: WMVisualPresetCodeV2) -> [Role: WMVisualRGBAComposition.Surface]? {
        let dark = darkMatte || preset.family.isAlwaysDark
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let palette = preset.family.palette(dark: dark)
        func rgb(_ value: UIColor) -> WMThemeRGB {
            WMThemeRGB(color: value.resolvedColor(with: traits))
        }
        let defaults: [Role: WMThemeRGB] = [
            .board: rgb(palette.board), .letters: rgb(palette.key),
            .modifiers: rgb(palette.modifier), .space: rgb(palette.space),
            .enter: rgb(palette.enter), .toolbar: rgb(palette.toolFill),
            .suggestions: rgb(palette.suggestionFill ?? palette.key), .alternates: rgb(palette.popupFill)
        ]
        return WMVisualRGBAComposition.resolve(preset, defaults: defaults,
            matte: darkMatte ? WMVisualRGBAComposition.black : WMVisualRGBAComposition.white)
    }

    private func swatch(_ role: Role, _ surface: WMVisualRGBAComposition.Surface) -> some View {
        let name: String
        switch role {
        case .board: name = "Tablero"
        case .letters: name = "Letras"
        case .modifiers: name = "Modificadores"
        case .space: name = "Espacio"
        case .enter: name = "Intro"
        case .toolbar: name = "Herramientas"
        case .suggestions: name = "Sugerencias"
        case .alternates: name = "Alternativos"
        }
        let ratio = surface.ratio.formatted(.number.precision(.fractionLength(2)))
        return HStack {
            Text(name)
            Spacer()
            Text(surface.fill.hex + " · " + ratio + ":1")
        }
        .font(.subheadline)
        .padding(8)
        .foregroundStyle(color(surface.ink))
        .background(color(surface.fill), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("wm.visual-v2-preview.role.\(role.rawValue)")
    }

    private func color(_ rgb: WMThemeRGB) -> Color {
        Color(.sRGB, red: Double(rgb.red) / 255, green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
    }
}
