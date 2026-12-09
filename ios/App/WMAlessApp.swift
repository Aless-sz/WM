import SwiftUI

@main
struct WMAlessApp: App {
    @State private var sample = ""
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                Form {
                    Section("Activar teclado") {
                        Text("Ajustes → General → Teclado → Teclados → Añadir nuevo teclado → WM-Aless.")
                        Text("Usa el globo para cambiar de teclado.")
                    }
                    Section("Privacidad") {
                        Label("Sin acceso completo", systemImage: "lock.shield")
                        Text("Este prototipo no incluye red ni aprendizaje persistente.")
                    }
                    Section("Prueba") {
                        TextField("Escribe aquí", text: $sample, axis: .vertical).lineLimit(3...6)
                    }
                    Section("Acerca de") {
                        Text("Prototipo iOS 0.1. Motor de sugerencias pendiente.")
                        Text("Basado en WM Keyboard de Wasi Master (MIT).")
                    }
                }.navigationTitle("WM-Aless")
            }
        }
    }
}
