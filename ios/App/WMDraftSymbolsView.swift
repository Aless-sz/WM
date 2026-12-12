import SwiftUI

struct WMDraftSymbolsView: View {
    @State private var model = WMDraftSymbols()
    @State private var layer = WMDraftSymbols.Layer.symbols
    @State private var selected: WMDraftSymbols.Address?
    @State private var input = ""
    @State private var error = false

    var body: some View {
        Section("Capas del layout") {
            Text("Previsualiza y prueba alternativos. Estas capas no se guardan con los borradores de letras ni se activan.")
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
                ForEach(Array(key.holds.enumerated()), id: \.offset) { index, value in
                    HStack {
                        Text(value)
                        Spacer()
                        Button("Quitar") {
                            var next = key.holds
                            next.remove(at: index)
                            update(next, at: selected)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Quitar \(value)")
                    }
                }
                TextField("Un carácter alternativo", text: $input)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Añadir alternativo") {
                    if update(key.holds + [input], at: selected) { input = "" }
                }
                .disabled(input.isEmpty || key.holds.count >= WMDraftSymbols.maximumAlternates)
                if error { Text("Alternativo inválido o repetido.").foregroundStyle(.secondary) }
            }
            Button("Restaurar esta capa") {
                model.reset(layer)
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
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("wm.layout-draft.layer.key.\(layer.rawValue).\(row).\(column)")
                        .accessibilityAddTraits(selected == address ? [.isSelected] : [])
                    }
                }
            }
        }
    }

    private func clearSelection() {
        selected = nil
        input = ""
        error = false
    }

    @discardableResult
    private func update(_ values: [String], at address: WMDraftSymbols.Address) -> Bool {
        do {
            try model.setAlternates(values, at: address, expecting: model.revision)
            error = false
            return true
        } catch {
            self.error = true
            return false
        }
    }
}
