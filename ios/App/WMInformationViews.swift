import SwiftUI

struct WMPrivacyView: View {
    var body: some View {
        WMSettingsPage {
            WMSettingsHeading(title: "Privacidad", subtitle: "Qué puede leer el teclado y dónde se guardan sus ajustes.",
                              symbol: "lock.shield", accent: WMSettingsPalette.blue)
            WMSettingsGroup("Acceso del teclado") {
                WMSettingsCard(position: .only) {
                    WMSettingsRow(title: "No solicita acceso completo",
                                  subtitle: "No hay conexión a internet, micrófono, historial del portapapeles ni aprendizaje persistente en la extensión.",
                                  symbol: "lock.shield", accent: WMSettingsPalette.blue)
                }
            }
            WMSettingsGroup("Texto y sugerencias") {
                WMSettingsCard(position: .first) {
                    WMSettingsRow(title: "Escritura local",
                                  subtitle: "Las sugerencias y la autocorrección son independientes y vienen apagadas. Si las activas, el motor local solo usa contexto en campos compatibles.",
                                  symbol: "keyboard", accent: WMSettingsPalette.accent)
                }
                WMSettingsCard(position: .last) {
                    WMSettingsRow(title: "Campos seguros",
                                  subtitle: "iOS sustituye el teclado personalizado en campos seguros. Prueba esta separación con datos ficticios en el panel de escritura.",
                                  symbol: "lock", accent: WMSettingsPalette.blue)
                }
            }
            WMSettingsGroup("Ajustes") {
                WMSettingsCard(position: .only) {
                    WMSettingsRow(title: "Espacios separados",
                                  subtitle: "Los datos de prueba se limpian al cerrar el panel. Las preferencias se guardan en la extensión y esta app no las lee.",
                                  symbol: "square.stack", accent: WMSettingsPalette.green)
                }
            }
        }
        .navigationTitle("Privacidad")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct WMAboutView: View {
    private var fontNotice: String? {
        guard let url = Bundle.main.url(forResource: "WMFonts-OFL", withExtension: "txt") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    var body: some View {
        WMSettingsPage {
            WMSettingsHeading(title: "Acerca de", subtitle: "Versión, licencias y avisos de código abierto.",
                              symbol: "info.circle", accent: WMSettingsPalette.accent)
            WMSettingsGroup("WM-Aless") {
                WMSettingsCard(position: .first) {
                    WMSettingsRow(title: "Versión",
                                  subtitle: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—",
                                  symbol: "info.circle", accent: WMSettingsPalette.accent)
                }
                WMSettingsCard(position: .last) {
                    WMSettingsRow(title: "WM Keyboard", subtitle: "Port de WM Keyboard de Wasi Master (MIT).",
                                  symbol: "keyboard", accent: WMSettingsPalette.blue)
                }
            }
            WMSettingsGroup("Recursos originales") {
                WMSettingsCard(position: .first) {
                    WMSettingsRow(title: "Distribuciones", subtitle: "Español (Latinoamérica), inglés QWERTY y francés AZERTY.",
                                  symbol: "globe", accent: WMSettingsPalette.blue)
                }
                let notice = fontNotice
                WMSettingsCard(position: notice == nil ? .last : .middle) {
                    WMSettingsRow(title: "Listas de palabras", subtitle: "Listas AOSP de español, inglés y francés (Apache 2.0). Los avisos se incluyen en la extensión instalada.",
                                  symbol: "character.book.closed", accent: WMSettingsPalette.green)
                }
                if let notice {
                    WMSettingsCard(position: .last) {
                        NavigationLink {
                            WMSettingsPage {
                                Text(notice)
                                    .font(WMSettingsText.caption)
                                    .foregroundStyle(WMSettingsPalette.ink)
                                    .textSelection(.enabled)
                            }
                            .navigationTitle("Avisos tipográficos")
                            .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            WMSettingsRow(title: "Inter y Manrope", subtitle: "SIL Open Font License",
                                          symbol: "textformat", accent: WMSettingsPalette.accent, navigates: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle("Acerca de")
        .navigationBarTitleDisplayMode(.inline)
    }
}
