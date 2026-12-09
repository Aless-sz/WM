import SwiftUI

struct WMUnicodeInspectorView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var text = ""

    var body: some View {
        Form {
            Section("Texto introducido") {
                TextField("Escribe caracteres de prueba", text: $text)
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("wm.unicode.input")
                Text("Muestra hasta 24 caracteres visibles y sus puntos de código. No consulta el portapapeles.")
                    .font(.footnote)
            }
            Section("Puntos de código") {
                if let entries = WMUnicodeInspector.describe(text) {
                    if entries.isEmpty { Text("Aún no hay caracteres que mostrar.").foregroundStyle(.secondary) }
                    ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                        LabeledContent(entry.glyph.debugDescription, value: entry.names.joined(separator: " "))
                            .textSelection(.enabled)
                    }
                } else {
                    Text("Reduce el texto a 512 bytes como máximo.")
                }
            }
        }
        .navigationTitle("Inspector Unicode")
        .onDisappear { text = "" }
        .onChange(of: scenePhase) { phase in if phase == .background { text = "" } }
    }
}
