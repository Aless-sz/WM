import SwiftUI

@main
struct WMAlessApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                Form {
                    Section("Activar teclado") {
                        Text("Ajustes → General → Teclado → Teclados → Añadir nuevo teclado → WM-Aless.")
                        Text("Usa el globo para cambiar de teclado.")
                    }
                    Section("Prueba") {
                        NavigationLink {
                            WMKeyboardTestView()
                        } label: {
                            Label("Probar escritura", systemImage: "keyboard")
                        }
                        .accessibilityIdentifier("wm.open-keyboard-test")
                    }
                    Section("Personalización") {
                        Text("Abre Ajustes en la barra del teclado para cambiar tema, color, forma, animación y espaciado.")
                        Text("Los ajustes se guardan dentro de la extensión, sin acceso completo.")
                    }
                    Section("Herramientas locales") {
                        NavigationLink {
                            WMQuickCalcView()
                        } label: {
                            Label("Calculadora", systemImage: "plus.forwardslash.minus")
                        }
                        .accessibilityIdentifier("wm.open-calculator")
                        NavigationLink {
                            WMUnicodeInspectorView()
                        } label: {
                            Label("Inspector Unicode", systemImage: "character")
                        }
                        .accessibilityIdentifier("wm.open-unicode")
                    }
                    Section("Datos y ayuda") {
                        NavigationLink {
                            WMPrivacyView()
                        } label: {
                            Label("Privacidad", systemImage: "lock.shield")
                        }
                        .accessibilityIdentifier("wm.open-privacy")
                        NavigationLink {
                            WMAboutView()
                        } label: {
                            Label("Acerca de", systemImage: "info.circle")
                        }
                        .accessibilityIdentifier("wm.open-about")
                    }
                }
                .navigationTitle("WM-Aless")
            }
        }
    }
}

private struct WMKeyboardTestView: View {
    private enum Field: Hashable { case text, email, url, secure }

    @Environment(\.scenePhase) private var scenePhase
    @FocusState private var focused: Field?
    @State private var sample = ""
    @State private var email = ""
    @State private var url = ""
    @State private var secureSample = ""

    var body: some View {
        Form {
            Section {
                Text("Usa solo datos ficticios. Esta pantalla no guarda ni envía lo que escribes.")
                    .foregroundStyle(.secondary)
            }
            Section("Texto normal") {
                TextField("Escribe aquí", text: $sample, axis: .vertical)
                    .lineLimit(3...6)
                    .focused($focused, equals: .text)
                    .accessibilityIdentifier("wm.test.text")
                Text("Prueba la ñ, las tildes, la puntuación y el movimiento del cursor.")
                    .font(.footnote)
            }
            Section("Campos especializados") {
                TextField("Correo de prueba", text: $email, prompt: Text("prueba@example.com"))
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focused, equals: .email)
                    .accessibilityIdentifier("wm.test.email")
                TextField("Dirección web de prueba", text: $url, prompt: Text("https://example.com"))
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focused, equals: .url)
                    .accessibilityIdentifier("wm.test.url")
            }
            Section("Campo seguro") {
                SecureField("Texto ficticio, no una contraseña real", text: $secureSample)
                    .focused($focused, equals: .secure)
                    .accessibilityIdentifier("wm.test.secure")
                Text("Al tocar este campo, iOS debe mostrar su teclado y no WM-Aless.")
                    .font(.footnote)
            }
            Section {
                Button("Limpiar campos", action: clear)
                    .accessibilityIdentifier("wm.test.clear")
            }
        }
        .navigationTitle("Probar escritura")
        .scrollDismissesKeyboard(.interactively)
        .onDisappear(perform: clear)
        .onChange(of: scenePhase) { phase in
            if phase == .background { clear() }
        }
    }

    private func clear() {
        focused = nil
        sample = ""
        email = ""
        url = ""
        secureSample = ""
    }
}
