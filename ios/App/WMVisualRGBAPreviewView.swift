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
    @State private var darkPalette = false
    @State private var showPressed = false
    @State private var frostReference = false
    @State private var showThemeInk = true

    var body: some View {
        Form {
            Section {
                Text("Vista previa solamente: no cambia la app ni el teclado. Compara el mismo tema sobre blanco y negro. El tablero se compone primero y las otras superficies, sobre él.")
                Button("Ver un ejemplo local") {
                    let sample = WMVisualPresetCodeV2(family: .allBlack,
                        colors: [.board: .init(red: 12, green: 24, blue: 40, alpha: 192),
                                 .letters: .init(red: 84, green: 132, blue: 242, alpha: 128),
                                 .suggestions: .init(red: 26, green: 30, blue: 43, alpha: 255),
                                 .alternates: .init(red: 176, green: 152, blue: 242, alpha: 160)], radii: [.key: 12, .modifier: 4, .action: 16, .popup: 0])
                    if let sample {
                        bodyCode = String(sample.code.dropFirst(WMVisualPresetCodeV2.prefix.count))
                        preset = sample
                        invalid = false
                        showPressed = false
                        frostReference = false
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

            if let preset, let surfaces = resolved(preset), let board = surfaces[.board] {
                Section("Ocho superficies · " + preset.family.title) {
                    Picker("Estado de muestra", selection: $showPressed) {
                        Text("Reposo").tag(false)
                        Text("Pulsación").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("wm.visual-v2-preview.state")
                    if !preset.family.isAlwaysDark {
                        Toggle("Paleta base del tema oscura", isOn: $darkPalette)
                            .accessibilityIdentifier("wm.visual-v2-preview.dark-palette")
                    }
                    Toggle("Diagnóstico con la tinta del tema", isOn: $showThemeInk)
                        .accessibilityIdentifier("wm.visual-v2-preview.theme-ink")
                    if showPressed {
                        Toggle("Capa translúcida Frost de Android", isOn: $frostReference)
                            .accessibilityIdentifier("wm.visual-v2-preview.frost")
                    }
                    ForEach(Role.allCases, id: \.rawValue) { role in
                        if let states = surfaces[role] {
                            let stateName = role == .board ? "Fondo fijo"
                                : (!showPressed ? "Reposo" : (role == .alternates ? "Celda seleccionada" : "Pulsación"))
                            comparison(role, pair: states, board: board, state: stateName,
                                       colorOverride: preset.colors[role],
                                       shape: WMVisualRGBAComposition.faceShape(role, preset: preset))
                        }
                    }
                    Text("El primer contraste usa la tinta más legible de la muestra. En pulsación también se mide qué pasa si se conserva la tinta de reposo (referencia: 4,5:1 para texto normal). La tinta del tema es una referencia fija por superficie; v2 no incluye tinta propia. No certifica el teclado real. Frost es temporal y no se guarda.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Vista previa RGBA")
        .onDisappear {
            bodyCode = ""
            darkPalette = false
            showThemeInk = true
            resetPreview()
        }
    }

    private func resetPreview() {
        preset = nil
        invalid = false
        showPressed = false
        frostReference = false
    }

    private func resolved(_ preset: WMVisualPresetCodeV2) -> [Role: WMVisualRGBAComposition.BackdropPair]? {
        let dark = darkPalette || preset.family.isAlwaysDark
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
        let ink = rgb(palette.text)
        let inks: [Role: WMThemeRGB] = [
            .board: ink, .letters: ink, .modifiers: rgb(palette.modifierText),
            .space: rgb(palette.spaceText), .enter: rgb(palette.enterText),
            .toolbar: ink, .suggestions: ink, .alternates: ink
        ]
        return WMVisualRGBAComposition.compareBackdrops(preset, defaults: defaults, referenceInks: inks,
            keyPressOverlay: frostReference ? WMVisualRGBAComposition.frostPress : nil)
    }

    private func comparison(_ role: Role, pair: WMVisualRGBAComposition.BackdropPair,
                            board: WMVisualRGBAComposition.BackdropPair, state: String,
                            colorOverride: WMVisualPresetCodeV2.RGBA?,
                            shape: WMVisualRGBAComposition.FaceShape?) -> some View {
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
        let source = colorOverride.map {
            "Opacidad del color: " + (Double($0.alpha) / 255).formatted(.percent.precision(.fractionLength(1)))
        } ?? "Color heredado del tema"
        let effect = pair.differs(pressed: showPressed) ? "Cambia según el fondo" : "Mismo color sobre ambos fondos"
        return VStack(alignment: .leading, spacing: 7) {
            Text(name).font(.subheadline.weight(.semibold))
            Text(state).font(.caption.weight(.semibold))
            Text(source + " · " + effect).font(.caption).foregroundStyle(.secondary)
            if let shape {
                let radius = Int(shape.radius)
                let origin = shape.hasOverride ? "del código" : "de referencia"
                Text(shape.hidesFace
                     ? "Radio 0 pt: círculo oculto. El contraste informado corresponde al color de la cara oculta."
                     : "Radio: \(radius) pt, \(origin)")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("wm.visual-v2-preview.radius.\(role.rawValue)")
            }
            // Stacked rather than truncating two dense cards in a 393 pt
            // form, including at accessibility Dynamic Type sizes.
            swatch(role, pair: pair, board: board, shape: shape, darkMatte: false)
            swatch(role, pair: pair, board: board, shape: shape, darkMatte: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wm.visual-v2-preview.role.\(role.rawValue)")
    }

    private func motif(_ role: Role) -> String {
        switch role {
        case .board: return ""
        case .letters: return "ñ"
        case .modifiers: return "⇧"
        case .space: return "espacio"
        case .enter: return "↵"
        case .toolbar: return "···"
        case .suggestions: return "gracias"
        case .alternates: return "á"
        }
    }

    private func swatch(_ role: Role, pair: WMVisualRGBAComposition.BackdropPair,
                        board: WMVisualRGBAComposition.BackdropPair,
                        shape: WMVisualRGBAComposition.FaceShape?, darkMatte: Bool) -> some View {
        let surface = pair.sample(darkMatte: darkMatte, pressed: showPressed)
        let backing = board.sample(darkMatte: darkMatte, pressed: false)
        let visibleFace = shape?.hidesFace == true ? backing : surface
        let backgroundName = darkMatte ? "Sobre negro" : "Sobre blanco"
        let ratio = surface.ratio.formatted(.number.precision(.fractionLength(2)))
        let retained = showPressed ? pair.retainedInkRatio(darkMatte: darkMatte) : nil
        let declared = showThemeInk ? pair.referenceInkRatio(darkMatte: darkMatte, pressed: showPressed) : nil
        return VStack(alignment: .leading, spacing: 3) {
            if role != .board {
                Text(motif(role)).font(role == .letters || role == .alternates ? .title2 : .callout)
                    .foregroundStyle(color(visibleFace.ink))
                    .padding(.horizontal, 9)
                    .frame(minWidth: 38, minHeight: 38)
                    .background(color(visibleFace.fill), in: RoundedRectangle(cornerRadius: CGFloat(shape?.radius ?? 8)))
                    .padding(4)
                    .frame(maxWidth: .infinity)
                    .background(color(backing.fill))
                    .accessibilityHidden(true)
            }
            Text(backgroundName).font(.caption.weight(.semibold))
            Text(surface.fill.hex + " · Contraste " + ratio + ":1").font(.caption)
            if let declared {
                Text("Tinta del tema: " + formattedContrast(declared)).font(.caption)
            }
            if let retained {
                Text("Con tinta de reposo de la muestra: " + formattedContrast(retained)).font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .foregroundStyle(color(surface.ink))
        .background(color(surface.fill), in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }

    private func formattedContrast(_ value: Double) -> String {
        let ratio = value.formatted(.number.precision(.fractionLength(2)))
        let status = WMVisualRGBAComposition.meetsNormalTextReference(value) ? "alcanza 4,5" : "no alcanza 4,5"
        return ratio + ":1 · " + status
    }

    private func color(_ rgb: WMThemeRGB) -> Color {
        Color(.sRGB, red: Double(rgb.red) / 255, green: Double(rgb.green) / 255, blue: Double(rgb.blue) / 255)
    }
}

