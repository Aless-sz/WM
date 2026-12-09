import SwiftUI

struct WMPrivacyView: View {
    var body: some View {
        Form {
            Section("Acceso del teclado") {
                Label("No solicita acceso completo", systemImage: "lock.shield")
                Text("No hay conexión a internet, micrófono, historial del portapapeles ni aprendizaje persistente en la extensión.")
            }
            Section("Texto y sugerencias") {
                Text("Las sugerencias y la autocorrección son independientes y vienen apagadas. Si las activas, el motor local solo usa contexto de escritura en campos compatibles.")
                Text("iOS sustituye el teclado personalizado en campos seguros. Prueba esta separación con datos ficticios en el panel de escritura.")
            }
            Section("Ajustes") {
                Text("Los datos de prueba se limpian al cerrar el panel. Las preferencias del teclado se guardan en su propio espacio y no se leen desde esta aplicación.")
            }
        }
        .navigationTitle("Privacidad")
    }
}

struct WMAboutView: View {
    var body: some View {
        Form {
            Section("WM-Aless") {
                LabeledContent("Versión", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—")
                Text("Port de WM Keyboard de Wasi Master (MIT).")
            }
            Section("Recursos originales") {
                Text("Distribución Español (Latinoamérica) de WM Keyboard.")
                Text("Lista AOSP de español con licencia Apache 2.0; los avisos se incluyen en la extensión instalada.")
            }
        }
        .navigationTitle("Acerca de")
    }
}
