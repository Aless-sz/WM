import SwiftUI

@main
struct WMAlessApp: App {
    @AppStorage(WMSettingsDisplayMode.storageKey) private var settingsDisplayMode = WMSettingsDisplayMode.system

    @AppStorage(WMSettingsVision.contrastKey) private var strongerContrast = false
    @AppStorage(WMSettingsVision.grayscaleKey) private var grayscale = false

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                WMSettingsHome()
            }
            .environment(\.wmSettingsDisplayMode, settingsDisplayMode)
            .environment(\.wmSettingsHighContrast, strongerContrast)
            .saturation(grayscale ? 0 : 1)
            .preferredColorScheme(settingsDisplayMode.colorScheme)
        }
    }
}

struct WMKeyboardTestView: View {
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
