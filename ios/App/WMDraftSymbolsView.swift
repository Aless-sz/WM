import SwiftUI

struct WMDraftSymbolsView: View {
    @Binding private var model: WMDraftSymbols
    @State private var layer = WMDraftSymbols.Layer.symbols
    @State private var selected: WMDraftSymbols.Address?
    @State private var input = ""
    @State private var error = false

    init(model: Binding<WMDraftSymbols>) { _model = model }

    var body: some View {
        let revision = model.revision
        Section("Capas del layout") {
            Text("El orden y las columnas se conservan al guardar el borrador. La vista previa nunca se aplica al teclado.")
                .foregroundStyle(.secondary)
            Picker("Capa", selection: $layer) {
                ForEach(WMDraftSymbols.Layer.allCases) { item in Text(item.title).tag(item) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("wm.layout-draft.layers")
            .onChange(of: layer) { _ in clearSelection() }
            grid
            if let selected, let key = model.key(at: selected) {
                Text("Alternativos de «\(key.title)»")
                Picker("Columnas de esta tecla", selection: columnBinding(at: selected, expecting: revision)) {
                    Text("Predeterminado (4)").tag(0)
                    ForEach(WMDraftSymbols.previewColumns, id: \.self) { Text("\($0)").tag($0) }
                }
                .accessibilityIdentifier("wm.layout-draft.layer.preview.columns")
                .accessibilityHint("Afecta solo a la vista previa del borrador.")
                if !key.holds.isEmpty { popupPreview(at: selected) }
                ForEach(Array(key.holds.enumerated()), id: \.offset) { index, value in
                    HStack {
                        Text(value)
                        Spacer()
                        moveButton("Subir", icon: "arrow.up", value: value, index: index,
                                   address: selected, direction: .up, expecting: revision)
                        moveButton("Bajar", icon: "arrow.down", value: value, index: index,
                                   address: selected, direction: .down, expecting: revision)
                        Button("Quitar") {
                            var next = key.holds
                            next.remove(at: index)
                            update(next, at: selected, expecting: revision)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Quitar \(value)")
                    }
                }
                TextField("Un carácter alternativo", text: $input)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Añadir alternativo") {
                    if update(key.holds + [input], at: selected, expecting: revision) { input = "" }
                }
                .disabled(input.isEmpty || key.holds.count >= WMDraftSymbols.maximumAlternates)
                if error { Text("No se pudo editar esta tecla. Comprueba su selección y los valores.").foregroundStyle(.secondary) }
            }
            let originalLayer = layer
            Button("Restaurar esta capa") {
                guard layer == originalLayer, model.revision == revision else { return }
                model.reset(originalLayer)
                clearSelection()
            }
        }
    }

    private var grid: some View {
        let rows = model.rows(for: layer)
        return VStack(spacing: 4) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(rows[row].indices, id: \.self) { column in
                        let address = WMDraftSymbols.Address(layer: layer, row: row, column: column)
                        let title = rows[row][column].title
                        Button {
                            selected = address
                            input = ""
                            error = false
                        } label: {
                            Text(title)
                                .font(.system(size: 16))
                                .lineLimit(1)
                                .minimumScaleFactor(0.5)
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(selected == address ? Color.accentColor.opacity(0.28) : Color.secondary.opacity(0.18))
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                                .overlay(alignment: .topTrailing) {
                                    if let hint = rows[row][column].holds.first {
                                        Text(hint)
                                            .font(.system(size: 8.5))
                                            .lineLimit(1)
                                            .padding(.horizontal, 2)
                                            .allowsHitTesting(false)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("wm.layout-draft.layer.key.\(layer.rawValue).\(row).\(column)")
                        .accessibilityAddTraits(selected == address ? [.isSelected] : [])
                        .accessibilityHint("Abre la edición de alternativos de esta tecla.")
                    }
                }
            }
        }
    }

    private func popupPreview(at address: WMDraftSymbols.Address) -> some View {
        let rows = model.alternatePreview(at: address) ?? []
        return VStack(alignment: .leading, spacing: 3) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: 3) {
                    ForEach(rows[row].indices, id: \.self) { col in
                        Text(rows[row][col])
                            .font(.system(size: 15))
                            .frame(minWidth: 25, minHeight: 28)
                            .background(Color.secondary.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vista previa de alternativos")
        .accessibilityValue(rows.map { $0.joined(separator: " ") }.joined(separator: ", "))
    }

    private func moveButton(_ title: String, icon: String, value: String, index: Int,
                            address: WMDraftSymbols.Address, direction: WMDraftSymbols.Move,
                            expecting revision: UUID) -> some View {
        Button {
            guard selected == address else { return }
            do {
                try model.moveAlternate(at: address, index: index, direction: direction, expecting: revision)
                error = false
            } catch {
                self.error = true
            }
        } label: {
            Image(systemName: icon).frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(title) \(value)")
        .disabled(!model.canMoveAlternate(at: address, index: index, direction: direction))
    }

    private func columnBinding(at address: WMDraftSymbols.Address, expecting revision: UUID) -> Binding<Int> {
        Binding(get: { model.configuredPopupColumns(at: address) ?? 0 }, set: { value in
            guard selected == address else { return }
            do {
                try model.setPopupColumns(value, at: address, expecting: revision)
                error = false
            } catch {
                self.error = true
            }
        })
    }

    private func clearSelection() {
        selected = nil
        input = ""
        error = false
    }

    @discardableResult
    private func update(_ values: [String], at address: WMDraftSymbols.Address, expecting revision: UUID) -> Bool {
        guard selected == address else { return false }
        do {
            try model.setAlternates(values, at: address, expecting: revision)
            error = false
            return true
        } catch {
            self.error = true
            return false
        }
    }
}
