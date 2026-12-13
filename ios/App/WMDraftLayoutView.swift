import SwiftUI

private struct WMDraftFrameSet: Equatable {
    let revision: UUID
    var frames: [Int: CGRect]
}

private struct WMDraftPreviewFrames: PreferenceKey {
    static var defaultValue: WMDraftFrameSet? { nil }

    static func reduce(value: inout WMDraftFrameSet?, nextValue: () -> WMDraftFrameSet?) {
        guard let next = nextValue() else { return }
        if var combined = value, combined.revision == next.revision {
            combined.frames.merge(next.frames, uniquingKeysWith: { _, newer in newer })
            value = combined
        } else { value = next }
    }
}

struct WMDraftLayoutView: View {
    @State private var original: WMDraftLayout?
    @State private var draft: WMDraftLayout?
    @State private var symbolDraft = WMDraftSymbols()
    @State private var symbolEditorSession = UUID()
    @State private var previewFrames: WMDraftFrameSet?
    private let previewSpace = "WM-Draft-Board"
    @State private var library: WMLayoutDraftLibrary?
    @State private var activeDraftID: UUID?
    @State private var pendingRestore: Restore?
    @State private var confirmRestore = false
    @State private var recovery: Recovery?

    private enum Recovery {
        case legacy, incompatible

        var label: String {
            switch self {
            case .legacy: return "Revisar y recuperar borradores anteriores"
            case .incompatible: return "Preservar archivo e iniciar biblioteca"
            }
        }

        var detail: String {
            switch self {
            case .legacy: return "Solo se recuperan los borradores que pasen la validación del original instalado. Se conserva el archivo anterior."
            case .incompatible: return "Se conserva el archivo incompatible por separado y se abre una biblioteca vacía. No se activa ningún layout."
            }
        }
    }

    private enum Restore {
        case original, saved(WMLayoutDraftLibrary.Entry), remove(UUID), recover(Recovery)

        var details: (title: String, message: String) {
            switch self {
            case .original, .saved:
                return ("¿Cambiar el borrador que estás editando?",
                        "Los cambios sin guardar se perderán. Los borradores guardados no cambian.")
            case .remove:
                return ("¿Eliminar este borrador guardado?",
                        "No se cambia el teclado activo. Si estaba abierto, la copia en pantalla no se perderá.")
            case let .recover(selection):
                return ("¿Recuperar la biblioteca local?", selection.detail)
            }
        }
    }

    private var store: WMLayoutDraftStore? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first.map {
            WMLayoutDraftStore(directory: $0.appendingPathComponent("WM-LayoutDrafts", isDirectory: true))
        }
    }
    @State private var selected: Int?
    @State private var nextAlternative = ""
    @State private var status: String?

    var body: some View {
        Form {
            Section {
                Text("El borrador de Español (Latinoamérica) no cambia el teclado activo. Los cambios sin guardar se descartan al salir.")
                if let status { Text(status).foregroundStyle(.secondary) }
            }
            if let draft {
                Section("Borradores locales") {
                    Button("Guardar borrador") { save(draft, replacing: activeDraftID) }
                        .accessibilityIdentifier("wm.layout-draft.save")
                        .disabled(library == nil)
                    Button("Duplicar borrador") { save(draft, replacing: nil) }
                        .accessibilityIdentifier("wm.layout-draft.duplicate")
                        .disabled(library == nil || (library?.entries.count ?? 0) >= WMLayoutDraftLibrary.limit)
                    if let recovery, library == nil {
                        Button(recovery.label) { requestRestore(.recover(recovery)) }
                            .accessibilityIdentifier("wm.layout-draft.recovery")
                    }
                    if let library {
                        ForEach(library.entries) { item in
                            let ordinal = (library.entries.firstIndex(where: { $0.id == item.id }) ?? 0) + 1
                            HStack {
                                Button("Abrir borrador \(ordinal)") { requestRestore(.saved(item)) }
                                    .accessibilityIdentifier("wm.layout-draft.open.\(ordinal)")
                                    .accessibilityAddTraits(activeDraftID == item.id ? [.isSelected] : [])
                                Spacer()
                                Button("Eliminar", role: .destructive) { requestRestore(.remove(item.id)) }
                                    .accessibilityIdentifier("wm.layout-draft.remove.\(ordinal)")
                                    .accessibilityLabel("Eliminar borrador \(ordinal)")
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                }
                Section("Vista previa del borrador") {
                    preview(draft)
                    Stepper("Altura: \(draft.keyHeight) pt", value: Binding(
                        get: { draft.keyHeight },
                        set: { value in update { try $0.setGeometry(height: value, spacing: draft.spacing, expecting: draft.revision) } }
                    ), in: WMDraftLayout.heightRange)
                    Stepper("Separación: \(draft.spacing) pt", value: Binding(
                        get: { draft.spacing },
                        set: { value in update { try $0.setGeometry(height: draft.keyHeight, spacing: value, expecting: draft.revision) } }
                    ), in: WMDraftLayout.spacingRange)
                }
                if let selected, let key = draft.key(selected) {
                    Section("Tecla «\(key.label)»") {
                        if key.action == nil { keyEditor(key, in: draft) }
                        else { Text("Tecla de sistema. No se puede mover ni editar.") }
                    }
                }
                Section {
                    Button("Comprobar estructura") {
                        do {
                            try draft.validate()
                            _ = try WMDraftSymbols.restore(symbolDraft.archive)
                            status = "Estructura válida. No se ha activado."
                        }
                        catch { status = "La estructura del borrador no es válida." }
                    }
                    Button("Descartar cambios y volver al original", role: .destructive) { requestRestore(.original) }
                        .accessibilityIdentifier("wm.layout-draft.original")
                }
                WMDraftSymbolsView(model: $symbolDraft)
                    .id(symbolEditorSession)
            }
        }
        .navigationTitle("Editor de layout")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if draft == nil { openEditor() } }
        .onDisappear {
            draft = nil; original = nil; library = nil; activeDraftID = nil
            selected = nil; nextAlternative = ""; status = nil; pendingRestore = nil
            recovery = nil; confirmRestore = false; setSymbolDraft(WMDraftSymbols())
        }
        .confirmationDialog(pendingRestore?.details.title ?? "Confirmar",
                            isPresented: $confirmRestore) {
            Button("Continuar", role: .destructive) { restore() }
                .accessibilityIdentifier("wm.layout-draft.action.confirm")
            Button("Cancelar", role: .cancel) { pendingRestore = nil }
        } message: {
            if let pendingRestore { Text(pendingRestore.details.message) }
        }
    }

    private func preview(_ draft: WMDraftLayout) -> some View {
        VStack(spacing: CGFloat(draft.spacing)) {
            ForEach(draft.rows.indices, id: \.self) { ri in
                let row = draft.rows[ri]
                let total = row.reduce(0) { $0 + $1.widthTicks }
                GeometryReader { geometry in
                    let gaps = CGFloat((row.count - 1) * draft.spacing)
                    let available = max(0, geometry.size.width - gaps)
                    HStack(spacing: CGFloat(draft.spacing)) {
                        ForEach(row) { key in
                            Button {
                                selected = key.id
                                nextAlternative = ""
                            } label: {
                                Text(key.action == .space ? "␣" : key.label)
                                    .font(.system(.body, design: .default).weight(.medium))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.55)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(selected == key.id ? Color.accentColor.opacity(0.28) : Color.secondary.opacity(0.18))
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)
                            .frame(width: available * CGFloat(key.widthTicks) / CGFloat(total))
                            .accessibilityLabel(key.action == .space ? "Espacio" : key.label)
                            .accessibilityIdentifier("wm.layout-draft.key.\(key.id)")
                            .accessibilityAddTraits(selected == key.id ? [.isSelected] : [])
                            .background {
                                GeometryReader { geometry in
                                    Color.clear.preference(key: WMDraftPreviewFrames.self,
                                                           value: WMDraftFrameSet(revision: draft.revision, frames: [key.id: geometry.frame(in: .named(previewSpace))]))
                                }
                                .allowsHitTesting(false)
                            }
                            .simultaneousGesture(previewDrag(key, draft: draft), including: key.action == nil ? .all : .none)
                        }
                    }
                }
                .frame(height: CGFloat(draft.keyHeight))
            }
        }
        .coordinateSpace(name: previewSpace)
        .onPreferenceChange(WMDraftPreviewFrames.self) { previewFrames = $0 }
    }

    private func previewDrag(_ key: WMDraftLayout.Key, draft: WMDraftLayout) -> some Gesture {
        LongPressGesture(minimumDuration: 0.28, maximumDistance: 10)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(previewSpace)))
            .onEnded { phase in
                guard case .second(true, let drag?) = phase, key.action == nil,
                      abs(drag.translation.width) + abs(drag.translation.height) >= 8,
                      let previewFrames, previewFrames.revision == draft.revision,
                      let gap = draft.dropSlot(at: drag.location, frames: previewFrames.frames) else { return }
                if update({ try $0.move(key.id, beforeSlot: gap, expecting: draft.revision) }) {
                    selected = key.id
                    nextAlternative = ""
                }
            }
    }

    @ViewBuilder
    private func keyEditor(_ key: WMDraftLayout.Key, in draft: WMDraftLayout) -> some View {
        HStack {
            moveButton("Izquierda", key: key, direction: .left, draft: draft)
            moveButton("Derecha", key: key, direction: .right, draft: draft)
            moveButton("Subir", key: key, direction: .up, draft: draft)
            moveButton("Bajar", key: key, direction: .down, draft: draft)
        }
        .buttonStyle(.borderless)
        Stepper("Ancho relativo: \(Double(key.widthTicks) / 2, specifier: "%.1f")", value: Binding(
            get: { key.widthTicks },
            set: { width in update { try $0.setWidth(width, for: key.id, expecting: draft.revision) } }
        ), in: WMDraftLayout.movableWidth)
        ForEach(key.alternatives, id: \.self) { alternate in
            HStack {
                Text(alternate)
                Spacer()
                Button("Quitar") {
                    update { try $0.setAlternatives(key.alternatives.filter { $0 != alternate }, for: key.id, expecting: draft.revision) }
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Quitar \(alternate)")
            }
        }
        TextField("Un carácter alternativo", text: $nextAlternative)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        Button("Añadir alternativo") {
            if update({ try $0.setAlternatives(key.alternatives + [nextAlternative], for: key.id, expecting: draft.revision) }) {
                nextAlternative = ""
            }
        }
        .disabled(nextAlternative.isEmpty || key.alternatives.count >= WMDraftLayout.maxAlternatives)
    }

    private func moveButton(_ title: String, key: WMDraftLayout.Key, direction: WMDraftLayout.Move, draft: WMDraftLayout) -> some View {
        let slot = draft.slot(for: key.id, moving: direction)
        return Button(title) {
            guard let slot else { return }
            update { try $0.move(key.id, beforeSlot: slot, expecting: draft.revision) }
        }
        .disabled(slot == nil)
    }

    @discardableResult
    private func update(_ edit: (inout WMDraftLayout) throws -> Void) -> Bool {
        guard var draft else { return false }
        do {
            try edit(&draft)
            self.draft = draft
            status = nil
            return true
        } catch {
            status = "No se aplicó el cambio: revisa los límites, la tecla o la estructura."
            return false
        }
    }

    private func setSymbolDraft(_ next: WMDraftSymbols) {
        symbolDraft = next
        symbolEditorSession = UUID()
    }

    private func openEditor() {
        setSymbolDraft(WMDraftSymbols())
        selected = nil
        nextAlternative = ""
        do {
            guard let url = Bundle.main.url(forResource: "es_latam.wmlayout", withExtension: "json")
            else { throw WMDraftLayout.Fault.unsupportedAsset }
            let data = try Data(contentsOf: url)
            let initial = try WMDraftLayout(asset: data)
            original = initial
            draft = initial
            do {
                guard let store else { throw WMLayoutDraftLibrary.Issue.invalid }
                library = try store.load(original: initial)
                status = nil
            } catch {
                library = nil
                let issue = error as? WMLayoutDraftLibrary.Issue
                switch issue {
                case .legacy?: recovery = .legacy
                case .invalid?, .incompatible?: recovery = .incompatible
                default: recovery = nil
                }
                status = "No se pudieron abrir los borradores guardados. No se sobrescribieron."
            }
        } catch {
            draft = nil
            status = "No se pudo abrir el layout original."
        }
    }

    private func recover(_ recovery: Recovery) {
        guard library == nil, let original, let store else { return }
        do {
            switch recovery {
            case .legacy:
                library = try store.recoverLegacy(original: original)
                status = "Borradores recuperados solo en esta app. Se conservó el archivo anterior."
            case .incompatible:
                library = try store.recoverIncompatible(original: original)
                status = "Archivo incompatible preservado. Ya puedes guardar nuevos borradores."
            }
            self.recovery = nil
            activeDraftID = nil
        } catch WMLayoutDraftLibrary.Issue.recoveryExists {
            status = "Ya existe un archivo preservado. No se realizará otra recuperación."
        } catch {
            status = "No se pudo completar la recuperación."
        }
    }

    private func save(_ draft: WMDraftLayout, replacing id: UUID?) {
        guard var library, let original, let store else { return }
        do {
            let saved = try library.save(draft, symbols: symbolDraft, replacing: id)
            try store.store(library, original: original)
            self.library = library
            activeDraftID = saved
            status = "Borrador guardado solo en esta app."
        } catch {
            status = "No se pudo guardar el borrador. Los guardados no cambiaron."
        }
    }

    private func remove(_ id: UUID) {
        guard var library, let original, let store else { return }
        do {
            try library.remove(id)
            try store.store(library, original: original)
            self.library = library
            if activeDraftID == id { activeDraftID = nil }
            status = "Borrador eliminado de esta app."
        } catch {
            status = "No se pudo eliminar el borrador guardado."
        }
    }

    private func requestRestore(_ selection: Restore) {
        pendingRestore = selection
        confirmRestore = true
    }

    private func restore() {
        guard let original, let pendingRestore else { return }
        defer { self.pendingRestore = nil }
        do {
            switch pendingRestore {
            case .original:
                draft = try original.restoring(original.archive)
                setSymbolDraft(WMDraftSymbols())
                activeDraftID = nil
            case .saved(let entry):
                guard let symbols = entry.symbols else { throw WMLayoutDraftLibrary.Issue.invalid }
                // Validate both before publishing either part to the editor.
                let nextDraft = try original.restoring(entry.snapshot)
                let nextSymbols = try WMDraftSymbols.restore(symbols)
                draft = nextDraft
                setSymbolDraft(nextSymbols)
                activeDraftID = entry.id
            case .remove(let id):
                remove(id)
                return
            case .recover(let recovery):
                recover(recovery)
                return
            }
            selected = nil
            nextAlternative = ""
            status = "Vista previa restaurada. El teclado activo no cambió."
        } catch {
            status = "No se pudo restaurar este borrador."
        }
    }
}
