import SwiftUI
import UIKit

// Navigation order adapted from Android RootEntries.kt and MainActivity.kt, WM
// revision 8fec630. Rows backed by unavailable Android extensions stay hidden.
// The iOS app and keyboard settings are deliberately not a shared container.
struct WMSettingsHome: View {
    @State private var search = ""

    var body: some View {
        WMSettingsPage {
            if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                WMSettingsGroup("Activación") {
                    WMSettingsGroupRow(position: .first) {
                        NavigationLink {
                            WMSettingsActivationView()
                        } label: {
                            WMSettingsRow(title: "Configurar WM-Aless", subtitle: "Pasos para activar y seleccionar el teclado.",
                                          symbol: "keyboard.badge.ellipsis", accent: WMSettingsPalette.accent, navigates: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("wm.open-activation")
                    }
                    WMSettingsGroupRow(position: .last) {
                        WMTestLink()
                    }
                }
                ForEach(WMSettingsSection.allCases) { section in
                    group(section.title, entries: section.entries)
                }
            } else if matches.isEmpty {
                WMSettingsGroup("Resultados") {
                    WMSettingsCard(position: .only) {
                        WMSettingsRow(title: "No se encontraron ajustes", subtitle: "Prueba con «tema», «idiomas» o «autocorrección».",
                                      symbol: "magnifyingglass", accent: .purple)
                    }
                }
            } else {
                group("Resultados", entries: matches)
            }
        }
        .navigationTitle("WM-Aless")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Buscar ajustes")
    }

    private var matches: [WMSettingsRoute] {
        let needle = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return WMSettingsSection.allCases.flatMap(\.entries).filter {
            [ $0.title, $0.subtitle, $0.keywords ].contains {
                $0.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    private func group(_ title: String, entries: [WMSettingsRoute]) -> some View {
        WMSettingsGroup(title) {
            ForEach(Array(entries.enumerated()), id: \.element) { index, route in
                WMSettingsGroupRow(position: .at(index, in: entries.count)) {
                    NavigationLink {
                        route.destination
                    } label: {
                        WMSettingsRow(title: route.title, subtitle: route.subtitle, symbol: route.symbol,
                                      accent: route.accent, navigates: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(route.accessibilityID)
                }
            }
        }
    }
}

private enum WMSettingsSection: String, CaseIterable, Identifiable {
    case typing, keyboard, features, accessibility, data, about

    var id: Self { self }
    var title: String {
        switch self {
        case .typing: return "Escritura"
        case .keyboard: return "Teclado"
        case .features: return "Funciones"
        case .accessibility: return "Accesibilidad"
        case .data: return "Datos"
        case .about: return "Acerca de"
        }
    }
    var entries: [WMSettingsRoute] {
        switch self {
        case .typing: return [.languages, .typing, .keypress, .personalEntries]
        case .keyboard: return [.appearance, .layout, .rows]
        case .features: return [.emoji, .tools]
        case .accessibility: return [.accessibility]
        case .data: return [.privacy]
        case .about: return [.about]
        }
    }
}

private enum WMSettingsRoute: String, Hashable {
    case languages, typing, keypress, personalEntries, appearance, layout, rows, emoji, tools, accessibility, privacy, about

    var title: String {
        switch self {
        case .languages: return "Idiomas"
        case .typing: return "Escritura"
        case .keypress: return "Pulsación de tecla"
        case .personalEntries: return "Diccionario y atajos"
        case .appearance: return "Apariencia"
        case .layout: return "Diseño y tamaño"
        case .rows: return "Filas y barras"
        case .emoji: return "Emoji"
        case .tools: return "Herramientas"
        case .accessibility: return "Accesibilidad"
        case .privacy: return "Privacidad"
        case .about: return "Acerca de"
        }
    }
    var subtitle: String {
        switch self {
        case .languages: return "Español, inglés y francés"
        case .typing: return "Autocorrección, sugerencias y gestos"
        case .keypress: return "Alternativas al mantener pulsado y animación"
        case .personalEntries: return "Guardado local voluntario, solo en esta app"
        case .appearance: return "Tema de la app y editor del teclado"
        case .layout: return "Borradores en la app y dimensiones del teclado"
        case .rows: return "Fila numérica y personalización de las dos barras"
        case .emoji: return "Categorías del teclado original"
        case .tools: return "Utilidades de la app y organización del teclado"
        case .accessibility: return "Contraste, escala de grises y VoiceOver"
        case .privacy: return "Acceso del teclado y escritura local"
        case .about: return "Versión, licencias y avisos"
        }
    }
    var keywords: String {
        switch self {
        case .languages: return "diccionario qwerty azerty español ingles frances"
        case .typing: return "deslizamiento glide corrección espacio cursor"
        case .keypress: return "teclas caracteres secundarios pulsar"
        case .personalEntries: return "personal palabras expansión fragmento atajos"
        case .appearance: return "tema oscuro claro colores paleta borde forma códigos visuales RGBA AMOLED"
        case .layout: return "dimensiones alto ancho compacto diseños distribución borradores"
        case .rows: return "números símbolos flechas fila toolbar segunda barra"
        case .emoji: return "emoticonos iconos smiley"
        case .tools: return "cálculo unicode símbolos caracteres carpeta orden convertidor"
        case .accessibility: return "contraste movimiento legibilidad"
        case .privacy: return "sin conexión permisos datos"
        case .about: return "versión licencia WM"
        }
    }
    var symbol: String {
        switch self {
        case .languages: return "globe"
        case .typing: return "keyboard"
        case .keypress: return "hand.tap"
        case .personalEntries: return "character.book.closed"
        case .appearance: return "paintpalette"
        case .layout: return "aspectratio"
        case .rows: return "rectangle.grid.1x2"
        case .emoji: return "face.smiling"
        case .tools: return "square.grid.2x2"
        case .accessibility: return "accessibility"
        case .privacy: return "lock.shield"
        case .about: return "info.circle"
        }
    }
    var accent: Color {
        switch self {
        case .languages, .layout, .privacy: return WMSettingsPalette.blue
        case .keypress, .emoji: return WMSettingsPalette.amber
        case .tools, .accessibility: return WMSettingsPalette.green
        default: return WMSettingsPalette.accent
        }
    }
    var accessibilityID: String { "wm.open-" + rawValue }

    @ViewBuilder var destination: some View {
        switch self {
        case .accessibility: WMSettingsAccessibilityView()
        case .privacy: WMPrivacyView()
        case .about: WMAboutView()
        case .tools: WMSettingsToolsView()
        case .personalEntries: WMPersonalEntriesView()
        default: WMExtensionSettingGuide(route: self)
        }
    }

    // Open the real extension instead of pretending the app can write preferences.
    var instructions: [(String, String)] {
        switch self {
        case .languages:
            return [("Idiomas", "En la barra del teclado, abre Ajustes → Idiomas. Elige Español (Latinoamérica), Français (AZERTY) o English (QWERTY)."),
                    ("Diccionarios locales", "Cuando el diccionario está incluido, aparece disponible junto al idioma y no necesita internet.")]
        case .typing:
            return [("Escritura y gestos", "En el teclado, abre Ajustes → Escritura y gestos. «Sugerencias locales» y «Corregir al pulsar espacio» son independientes cuando están disponibles."),
                    ("Gestos del teclado", "En esa sección, «Deslizar espacio» mueve el cursor y «Ocultar desde espacio» cambia el gesto de ocultar. «Deslizar barra hacia abajo» se configura aparte."),
                    ("Deslizamiento experimental", "Disponible en español cuando la compilación incluye el motor local. Solo inserta al tocar una candidata.")]
        case .keypress:
            return [("Caracteres secundarios", "Mantén pulsada una tecla con alternativas. Para cambiar el tiempo, abre Ajustes → Escritura y gestos → Pulsación para alternativos."),
                    ("Animación y pistas", "Abre Ajustes → Editor de tema para «Animación», «Pistas de caracteres», «Posición de pista» o «Tamaño de pista».")]
        case .appearance:
            return [("Temas", "En Ajustes del teclado, abre «Galería de temas» para elegir una paleta."),
                    ("Editor de tema", "Personaliza los colores por rol, el contraste, la forma y el borde desde el teclado."),
                    ("Códigos visuales del teclado", "Abre Ajustes → Editor de tema → Códigos visuales. Este panel no comparte la transferencia visual ni aplica la vista previa RGBA de la app.")]
        case .layout:
            return [("Dimensiones", "En Ajustes del teclado, abre Dimensiones para ajustar altura general, altura en vista baja, margen lateral y separación entre teclas."),
                    ("Distribuciones activas", "Selecciona un idioma en Ajustes → Idiomas. Los borradores que guardes en la app no aparecen en el teclado.")]
        case .rows:
            return [("Fila numérica", "Activa la fila de números en Ajustes del teclado."),
                    ("Barra principal", "Abre Ajustes → Personalizar barra para mostrar, ocultar o reordenar los controles disponibles."),
                    ("Segunda barra", "En ese mismo panel, activa «Segunda barra» y decide qué herramientas mostrar. En texto normal, las herramientas fijadas vuelven al panel al abrir Herramientas.")]
        case .emoji:
            return [("Panel de emojis", "Abre la cara sonriente en la barra del teclado y elige una categoría.")]
        default: return []
        }
    }
}

private struct WMExtensionSettingGuide: View {
    let route: WMSettingsRoute

    var body: some View {
        WMSettingsPage {
            WMSettingsHeading(title: route.title, subtitle: route.subtitle, symbol: route.symbol, accent: route.accent)
            if route == .appearance {
                WMSettingsGroup("En esta app") {
                    WMSettingsGroupRow(position: .first) {
                        NavigationLink {
                            WMSettingsDisplayModeView()
                        } label: {
                            WMSettingsRow(title: "Tema de la app", subtitle: "Sistema, claro, oscuro o AMOLED; no cambia el teclado",
                                          symbol: "circle.lefthalf.filled", accent: route.accent, navigates: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("wm.open-app-theme")
                    }
                    WMSettingsGroupRow(position: .middle) {
                        NavigationLink { WMAppearanceTransferView() } label: {
                            WMSettingsRow(title: "Transferir apariencia", subtitle: "Importar o exportar solo la apariencia de la app",
                                          symbol: "square.and.arrow.up", accent: route.accent, navigates: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("wm.open-appearance-transfer")
                    }
                    WMSettingsGroupRow(position: .last) {
                        NavigationLink { WMVisualRGBAPreviewView() } label: {
                            WMSettingsRow(title: "Vista previa RGBA", subtitle: "Comparar ocho superficies; no aplica temas al teclado",
                                          symbol: "paintpalette", accent: route.accent, navigates: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("wm.open-rgba-preview")
                    }
                }
            }
            if route == .layout {
                WMSettingsGroup("En esta app") {
                    WMSettingsGroupRow(position: .only) {
                        NavigationLink { WMDraftLayoutView() } label: {
                            WMSettingsRow(title: "Editor de layout", subtitle: "Guardar y reabrir borradores aquí, sin activar un layout en el teclado",
                                          symbol: "keyboard", accent: route.accent, navigates: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("wm.open-layout-draft")
                    }
                }
            }
            WMSettingsGroup("En el teclado") {
                ForEach(Array(route.instructions.enumerated()), id: \.offset) { i, entry in
                    WMSettingsCard(position: .at(i, in: route.instructions.count + 1)) {
                        WMSettingsRow(title: entry.0, subtitle: entry.1, symbol: nil, accent: route.accent)
                    }
                }
                WMSettingsGroupRow(position: .last) { WMTestLink() }
            }
        }
        .navigationTitle(route.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct WMSettingsToolsView: View {
    var body: some View {
        WMSettingsPage {
            WMSettingsHeading(title: "Herramientas", subtitle: "Las utilidades de la app y las herramientas del teclado funcionan por separado.",
                              symbol: "square.grid.2x2", accent: WMSettingsPalette.green)
            WMSettingsGroup("En esta app") {
                WMSettingsGroupRow(position: .first) {
                    NavigationLink { WMQuickCalcView() } label: {
                        WMSettingsRow(title: "Calculadora", subtitle: "Operaciones sin conexión",
                                      symbol: "plus.forwardslash.minus", accent: WMSettingsPalette.green, navigates: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("wm.open-calculator")
                }
                WMSettingsGroupRow(position: .middle) {
                    NavigationLink { WMLocalUnitConverterView() } label: {
                        WMSettingsRow(title: "Convertir unidades", subtitle: "\(WMLocalUnitConverter.Category.allCases.count) categorías sin conexión",
                                      symbol: "ruler", accent: WMSettingsPalette.green, navigates: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("wm.open-unit-converter")
                }
                WMSettingsGroupRow(position: .last) {
                    NavigationLink { WMUnicodeInspectorView() } label: {
                        WMSettingsRow(title: "Inspector Unicode", subtitle: "Grafemas y puntos de código",
                                      symbol: "character", accent: WMSettingsPalette.blue, navigates: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("wm.open-unicode")
                }
            }
            WMSettingsGroup("En el teclado") {
                WMSettingsCard(position: .first) {
                    WMSettingsRow(title: "Herramientas del teclado",
                                  subtitle: "Toca Herramientas en la barra circular. Usa «Orden del panel» para reordenar y «Editar carpeta» para agrupar herramientas compatibles.",
                                  symbol: "folder", accent: WMSettingsPalette.green)
                        .accessibilityIdentifier("wm.guide.toolbox")
                }
                WMSettingsGroupRow(position: .last) { WMTestLink() }
            }
        }
        .navigationTitle("Herramientas")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct WMTestLink: View {
    var body: some View {
        NavigationLink {
            WMKeyboardTestView()
        } label: {
            WMSettingsRow(title: "Probar escritura", subtitle: "Abre el teclado y usa texto ficticio.",
                          symbol: "keyboard", accent: WMSettingsPalette.accent, navigates: true)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("wm.open-keyboard-test")
    }
}

// Android SettingsColors.kt: light and dark non-dynamic surface roles.
enum WMSettingsPalette {
    static let page = adaptive(0xf9f9ff, 0x14121a)
    static let card = adaptive(0xeeedf7, 0x201f26)
    static let ink = adaptive(0x1c1b22, 0xe3e1ec)
    static let muted = adaptive(0x474556, 0xc7c4d9)
    static let accent = adaptive(0x5751b7, 0xcbbeff)
    static let blue = adaptive(0x2d4a82, 0xb4c7ff)
    static let amber = adaptive(0x775746, 0xffc1a2)
    static let green = adaptive(0x256049, 0x9adcc0)
    static let strongInk = adaptive(0x000000, 0xffffff)
    static let strongOutline = adaptive(0x40384f, 0xd8d0ee)

    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}

// Android SettingsTypography.kt. Face and weight fall back locally when
// bundled fonts are unavailable; no download. Each role respects Dynamic Type.
enum WMSettingsText {
    // The pinned 700-weight Android TTF retains its original ExtraLight
    // PostScript name after subsetting; the bundled outlines are static.
    static let headline = type("Manrope-ExtraLight", size: 33, relative: .largeTitle,
                               fallback: .largeTitle.weight(.bold))
    static let group = type("Manrope-ExtraLight", size: 15, relative: .subheadline,
                            fallback: .subheadline.weight(.bold))
    static let row = type("Inter-Regular", size: 15.5, relative: .body,
                          fallback: .body).weight(.medium)
    static let subtitle = type("Inter-Regular", size: 13.5, relative: .subheadline,
                               fallback: .subheadline)
    static let caption = type("Inter-Regular", size: 12.5, relative: .footnote,
                              fallback: .footnote)

    private static func type(_ name: String, size: CGFloat, relative: Font.TextStyle, fallback: Font) -> Font {
        UIFont(name: name, size: size) == nil ? fallback : .custom(name, size: size, relativeTo: relative)
    }
}

struct WMSettingsPage<Content: View>: View {
    @Environment(\.wmSettingsDisplayMode) private var displayMode
    let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                content
            }
            .frame(maxWidth: 620)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
        }
        .background(displayMode == .amoled ? Color.black : WMSettingsPalette.page)
        .toolbarBackground(displayMode == .amoled ? Color.black : WMSettingsPalette.page, for: .navigationBar)
        .tint(WMSettingsPalette.accent)
    }
}

struct WMSettingsHeading: View {
    let title: String
    let subtitle: String
    let symbol: String
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Ajustes").font(WMSettingsText.caption).foregroundStyle(WMSettingsPalette.muted)
            HStack(alignment: .center, spacing: 12) {
                WMSettingsIcon(symbol: symbol, accent: accent)
                Text(title).font(WMSettingsText.headline).tracking(-0.6).accessibilityAddTraits(.isHeader)
            }
            Text(subtitle).font(WMSettingsText.subtitle).foregroundStyle(WMSettingsPalette.muted)
        }
        .foregroundStyle(WMSettingsPalette.ink)
        .padding(.horizontal, 6)
        .padding(.top, 8)
    }
}

struct WMSettingsGroup<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(WMSettingsText.group)
                .tracking(0.1)
                .foregroundStyle(WMSettingsPalette.accent)
                .padding(.leading, 16)
                .padding(.top, 4)
                .padding(.bottom, 5)
                .accessibilityAddTraits(.isHeader)
            content
        }
    }
}

enum WMSettingsCardPosition: Equatable {
    case only, first, middle, last

    static func at(_ index: Int, in count: Int) -> Self {
        if count <= 1 { return .only }
        if index == 0 { return .first }
        return index == count - 1 ? .last : .middle
    }
}

private struct WMSettingsCardShape: Shape {
    let position: WMSettingsCardPosition

    func path(in rect: CGRect) -> Path {
        // Android MainActivity.kt GroupCard: 24 at extremities and 6 inside.
        let top: CGFloat = position == .only || position == .first ? 24 : 6
        let bottom: CGFloat = position == .only || position == .last ? 24 : 6
        let x = rect.minX, y = rect.minY, r = rect.maxX, b = rect.maxY
        return Path { path in
            path.move(to: CGPoint(x: x + top, y: y))
            path.addLine(to: CGPoint(x: r - top, y: y))
            path.addQuadCurve(to: CGPoint(x: r, y: y + top), control: CGPoint(x: r, y: y))
            path.addLine(to: CGPoint(x: r, y: b - bottom))
            path.addQuadCurve(to: CGPoint(x: r - bottom, y: b), control: CGPoint(x: r, y: b))
            path.addLine(to: CGPoint(x: x + bottom, y: b))
            path.addQuadCurve(to: CGPoint(x: x, y: b - bottom), control: CGPoint(x: x, y: b))
            path.addLine(to: CGPoint(x: x, y: y + top))
            path.addQuadCurve(to: CGPoint(x: x + top, y: y), control: CGPoint(x: x, y: y))
            path.closeSubpath()
        }
    }
}

struct WMSettingsCard<Content: View>: View {
    @Environment(\.wmSettingsDisplayMode) private var displayMode
    @Environment(\.wmSettingsHighContrast) private var appHighContrast
    @Environment(\.colorSchemeContrast) private var systemContrast
    let position: WMSettingsCardPosition
    let content: Content

    init(position: WMSettingsCardPosition, @ViewBuilder content: () -> Content) {
        self.position = position
        self.content = content()
    }

    var body: some View {
        content
            .background(displayMode == .amoled ? Color(red: 20 / 255, green: 18 / 255, blue: 26 / 255) : WMSettingsPalette.card,
                        in: WMSettingsCardShape(position: position))
            .clipShape(WMSettingsCardShape(position: position))
            .overlay {
                if appHighContrast || systemContrast == .increased {
                    WMSettingsCardShape(position: position)
                        .stroke(WMSettingsPalette.strongOutline, lineWidth: 2)
                        .clipShape(WMSettingsCardShape(position: position))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}

private struct WMSettingsGroupRow<Content: View>: View {
    let position: WMSettingsCardPosition
    let content: Content

    init(position: WMSettingsCardPosition, @ViewBuilder content: () -> Content) {
        self.position = position
        self.content = content()
    }

    var body: some View { WMSettingsCard(position: position) { content } }
}

private struct WMSettingsIcon: View {
    let symbol: String
    let accent: Color

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(accent)
            .frame(width: 36, height: 36)
            .background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 11))
            .accessibilityHidden(true)
    }
}

struct WMSettingsRow: View {
    @Environment(\.wmSettingsHighContrast) private var appHighContrast
    @Environment(\.colorSchemeContrast) private var systemContrast
    let title: String
    let subtitle: String
    let symbol: String?
    let accent: Color
    var navigates = false

    private var strongerContrast: Bool { appHighContrast || systemContrast == .increased }

    var body: some View {
        HStack(spacing: 14) {
            if let symbol { WMSettingsIcon(symbol: symbol, accent: accent) }
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(WMSettingsText.row).foregroundStyle(strongerContrast ? WMSettingsPalette.strongInk : WMSettingsPalette.ink)
                Text(subtitle).font(WMSettingsText.subtitle).foregroundStyle(strongerContrast ? WMSettingsPalette.strongInk : WMSettingsPalette.muted)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if navigates {
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(WMSettingsPalette.muted)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 52)
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}


/// Android AppTheme has independent System, Light, Dark and AMOLED choices.
/// In WM-iOS the app mode is deliberately stored apart from the extension.
enum WMSettingsDisplayMode: String, CaseIterable, Identifiable {
    case system, light, dark, amoled

    static let storageKey = "wm.app.settingsDisplayMode"
    var id: Self { self }

    var title: String {
        switch self {
        case .system: return "Sistema"
        case .light: return "Claro"
        case .dark: return "Oscuro"
        case .amoled: return "AMOLED"
        }
    }
    var subtitle: String {
        switch self {
        case .system: return "Sigue el modo de iOS"
        case .light: return "Superficies claras"
        case .dark: return "Superficies oscuras"
        case .amoled: return "Fondo negro con tarjetas distinguibles"
        }
    }
    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        case .amoled: return "circle.fill"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark, .amoled: return .dark
        }
    }
}

private struct WMSettingsDisplayModeKey: EnvironmentKey {
    static let defaultValue = WMSettingsDisplayMode.system
}

extension EnvironmentValues {
    var wmSettingsDisplayMode: WMSettingsDisplayMode {
        get { self[WMSettingsDisplayModeKey.self] }
        set { self[WMSettingsDisplayModeKey.self] = newValue }
    }
}

private struct WMSettingsDisplayModeView: View {
    @AppStorage(WMSettingsDisplayMode.storageKey) private var selected = WMSettingsDisplayMode.system

    var body: some View {
        WMSettingsPage {
            WMSettingsHeading(title: "Tema de la app", subtitle: "Este ajuste cambia la app contenedora, no el teclado.",
                              symbol: "circle.lefthalf.filled", accent: WMSettingsPalette.accent)
            WMSettingsGroup("Modo") {
                ForEach(Array(WMSettingsDisplayMode.allCases.enumerated()), id: \.element) { index, mode in
                    WMSettingsCard(position: .at(index, in: WMSettingsDisplayMode.allCases.count)) {
                        Button {
                            selected = mode
                        } label: {
                            ZStack(alignment: .trailing) {
                                WMSettingsRow(title: mode.title, subtitle: mode.subtitle,
                                              symbol: mode.symbol, accent: WMSettingsPalette.accent)
                                    .padding(.trailing, 22)
                                if selected == mode {
                                    Image(systemName: "checkmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(WMSettingsPalette.accent)
                                        .padding(.trailing, 16)
                                        .accessibilityHidden(true)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected == mode ? .isSelected : [])
                        .accessibilityIdentifier("wm.app-theme." + mode.rawValue)
                    }
                }
            }
        }
        .navigationTitle("Tema de la app")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct WMSettingsActivationView: View {
    var body: some View {
        WMSettingsPage {
            WMSettingsHeading(title: "Configurar WM-Aless", subtitle: "Actívalo en iOS y comprueba que puedes escribir.",
                              symbol: "keyboard", accent: WMSettingsPalette.accent)
            WMSettingsGroup("Pasos") {
                WMSettingsCard(position: .first) {
                    WMSettingsRow(title: "1. Añade el teclado",
                                  subtitle: "Ve a Ajustes → General → Teclado → Teclados → Añadir nuevo teclado y elige WM-Aless.",
                                  symbol: "gearshape", accent: WMSettingsPalette.accent)
                }
                WMSettingsCard(position: .middle) {
                    WMSettingsRow(title: "2. Selecciónalo al escribir",
                                  subtitle: "En el campo de prueba, mantén pulsado el globo y elige WM-Aless. No actives «Permitir acceso total».",
                                  symbol: "globe", accent: WMSettingsPalette.blue)
                }
                WMSettingsGroupRow(position: .last) {
                    WMTestLink()
                }
            }
            WMSettingsGroup("Si no aparece") {
                WMSettingsCard(position: .only) {
                    WMSettingsRow(title: "Comprueba el campo",
                                  subtitle: "Prueba en Texto normal. iOS no permite el teclado personalizado en campos de contraseña. Ver su barra de herramientas confirma que está seleccionado.",
                                  symbol: "lock.shield", accent: WMSettingsPalette.green)
                }
            }
        }
        .navigationTitle("Configurar WM-Aless")
        .navigationBarTitleDisplayMode(.inline)
    }
}


/// App-only adaptations of Visión in Android AccessibilitySettings.
/// Keyboard contrast and sizes still belong to the real extension editor.
enum WMSettingsVision {
    static let contrastKey = "wm.app.settingsHighContrast"
    static let grayscaleKey = "wm.app.settingsGrayscale"
}

private struct WMSettingsHighContrastKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var wmSettingsHighContrast: Bool {
        get { self[WMSettingsHighContrastKey.self] }
        set { self[WMSettingsHighContrastKey.self] = newValue }
    }
}

private struct WMSettingsAccessibilityView: View {
    @AppStorage(WMSettingsVision.contrastKey) private var strongerContrast = false
    @AppStorage(WMSettingsVision.grayscaleKey) private var grayscale = false
    @Environment(\.colorSchemeContrast) private var systemContrast

    var body: some View {
        WMSettingsPage {
            WMSettingsHeading(title: "Accesibilidad", subtitle: "Distingue los ajustes por texto, forma y color.",
                              symbol: "accessibility", accent: WMSettingsPalette.green)
            WMSettingsGroup("Visión en esta app") {
                WMSettingsCard(position: .first) {
                    Toggle(isOn: $strongerContrast) {
                        WMSettingsRow(title: "Contraste reforzado",
                                      subtitle: systemContrast == .increased
                                          ? "iOS ya aplica contraste reforzado; este ajuste lo mantiene cuando desactives el del sistema."
                                          : "Marca el borde de cada tarjeta y refuerza la legibilidad del texto.",
                                      symbol: "circle.lefthalf.filled", accent: WMSettingsPalette.green)
                    }
                    .padding(.trailing, 16)
                    .accessibilityIdentifier("wm.app-a11y.contrast")
                }
                WMSettingsCard(position: .last) {
                    Toggle(isOn: $grayscale) {
                        WMSettingsRow(title: "Escala de grises", subtitle: "Quita el color de las pantallas de esta app, no del teclado.",
                                      symbol: "circle.dotted", accent: WMSettingsPalette.green)
                    }
                    .padding(.trailing, 16)
                    .accessibilityIdentifier("wm.app-a11y.grayscale")
                }
            }
            WMSettingsGroup("En el teclado") {
                WMSettingsCard(position: .first) {
                    WMSettingsRow(title: "Legibilidad de teclas",
                                  subtitle: "En Ajustes → Editor de tema activa letras grandes o contraste reforzado. Los ajustes de esta app no cambian el teclado.",
                                  symbol: "textformat.size", accent: WMSettingsPalette.accent)
                }
                WMSettingsGroupRow(position: .last) { WMTestLink() }
            }
        }
        .navigationTitle("Accesibilidad")
        .navigationBarTitleDisplayMode(.inline)
    }
}
