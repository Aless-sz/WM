import SwiftUI

struct WMDraftLayoutView: View {
    @State private var draft: WMDraftLayout?
    @State private var selected: Int?
    @State private var nextAlternative = ""
    @State private var status: String?

    var body: some View {
        Form {
            Section {
                Text("El borrador de Español (Latinoamérica) solo vive en esta pantalla. No cambia el teclado activo y se descarta al salir.")
                if let status { Text(status).foregroundStyle(.secondary) }
            }
            if let draft {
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
                        do { try draft.validate(); status = "Estructura válida. No se ha activado." }
                        catch { status = "La estructura del borrador no es válida." }
                    }
                    Button("Descartar cambios y volver al original", role: .destructive, action: reset)
                }
            }
        }
        .navigationTitle("Editor de layout")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if draft == nil { reset() } }
        .onDisappear { draft = nil; selected = nil; nextAlternative = ""; status = nil }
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
                        }
                    }
                }
                .frame(height: CGFloat(draft.keyHeight))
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

    private func reset() {
        selected = nil
        nextAlternative = ""
        do {
            guard let url = Bundle.main.url(forResource: "es_latam", withExtension: "wmlayout.json")
            else { throw WMDraftLayout.Fault.unsupportedAsset }
            let data = try Data(contentsOf: url)
            draft = try WMDraftLayout(asset: data)
            status = nil
        } catch {
            draft = nil
            status = "No se pudo abrir el layout original."
        }
    }
}
