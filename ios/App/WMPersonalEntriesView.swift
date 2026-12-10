import SwiftUI

struct WMPersonalEntriesView: View {
    @State private var catalog: WMPersonalEntries?
    @State private var loaded = false
    @State private var unreadable = false
    @State private var kind = WMPersonalEntries.Kind.word
    @State private var key = ""
    @State private var phrase = ""
    @State private var tryKey = ""
    @State private var problem: String?
    @State private var eraseConfirmation = false

    private func localStore() throws -> WMPersonalEntryStore {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        else { throw CocoaError(.fileNoSuchFile) }
        return WMPersonalEntryStore(applicationSupport: support)
    }

    var body: some View {
        Form {
            Section {
                Text("Solo guarda entradas que agregues aquí. No guardes contraseñas ni otros secretos. El teclado no aprende de lo que escribes. Esta primera versión no comparte las entradas con la extensión ni sustituye texto en otras apps.")
            }
            if loaded && catalog == nil && !unreadable {
                Section {
                    Button("Aceptar y guardar solo en este dispositivo") {
                        perform { catalog = try localStore().enable() }
                    }
                    .accessibilityIdentifier("wm.personal.enable")
                }
            }
            if let catalog {
                Section("Agregar entrada") {
                    Picker("Tipo", selection: $kind) {
                        Text("Palabra").tag(WMPersonalEntries.Kind.word)
                        Text("Atajo").tag(WMPersonalEntries.Kind.shortcut)
                    }
                    TextField(kind == .word ? "Palabra" : "Atajo (letras A–Z, números y _)", text: $key)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .accessibilityIdentifier("wm.personal.key")
                    if kind == .shortcut {
                        TextField("Texto del atajo", text: $phrase)
                            .autocorrectionDisabled()
                            .accessibilityIdentifier("wm.personal.phrase")
                    }
                    Button("Guardar entrada") {
                        var revised = catalog
                        perform {
                            try revised.add(kind, key: key, phrase: kind == .shortcut ? phrase : nil)
                            try localStore().save(revised)
                            self.catalog = revised
                            key = ""
                            phrase = ""
                        }
                    }
                    .disabled(key.isEmpty || (kind == .shortcut && phrase.isEmpty))
                    .accessibilityIdentifier("wm.personal.save")
                }
                Section("Entradas guardadas") {
                    if catalog.entries.isEmpty { Text("Todavía no hay entradas.") }
                    ForEach(catalog.entries) { entry in
                        VStack(alignment: .leading) {
                            Text(entry.key)
                            if entry.kind == .shortcut { Text("Atajo").font(.footnote) }
                        }
                    }
                    .onDelete { offsets in
                        var revised = catalog
                        for offset in offsets where catalog.entries.indices.contains(offset) {
                            revised.delete(id: catalog.entries[offset].id)
                        }
                        perform {
                            try localStore().save(revised)
                            self.catalog = revised
                        }
                    }
                }
                Section("Probar un atajo aquí") {
                    TextField("Atajo exacto", text: $tryKey)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .accessibilityIdentifier("wm.personal.preview-key")
                    if let preview = catalog.preview(for: tryKey) {
                        Text(preview).accessibilityIdentifier("wm.personal.preview")
                    }
                }
            }
            if catalog != nil || unreadable {
                Section {
                    Button("Desactivar y borrar entradas", role: .destructive) { eraseConfirmation = true }
                        .accessibilityIdentifier("wm.personal.erase")
                }
            }
            if let problem { Section { Text(problem) } }
        }
        .navigationTitle("Diccionario y atajos")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard !loaded else { return }
            do { catalog = try localStore().load() }
            catch {
                unreadable = true
                problem = "No se pudieron leer las entradas. Puedes borrarlas y empezar de nuevo."
            }
            loaded = true
        }
        .onDisappear { key = ""; phrase = ""; tryKey = "" }
        .confirmationDialog("¿Borrar todas las entradas guardadas?", isPresented: $eraseConfirmation,
                            titleVisibility: .visible) {
            Button("Desactivar y borrar", role: .destructive) {
                perform {
                    try localStore().disableAndErase()
                    catalog = nil
                    unreadable = false
                    key = ""
                    phrase = ""
                    tryKey = ""
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
            problem = nil
        } catch let failure as WMPersonalEntries.Failure {
            switch failure {
            case .invalid: problem = "Revisa el formato o el tamaño de la entrada."
            case .duplicate: problem = "Ya existe una entrada con esa clave."
            case .full: problem = "Llegaste al límite de 64 entradas."
            default: problem = "No se pudo cambiar el diccionario local."
            }
        } catch {
            problem = "No se pudo cambiar el diccionario local."
        }
    }
}
