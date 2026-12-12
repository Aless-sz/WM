import SwiftUI

struct WMLocalUnitConverterView: View {
    @State private var category = WMLocalUnitConverter.Category.length
    @State private var from = WMLocalUnitConverter.Unit.centimeter
    @State private var to = WMLocalUnitConverter.Unit.meter
    @State private var quantity = ""

    var body: some View {
        Form {
            Section("Conversión local") {
                Picker("Categoría", selection: $category) {
                    ForEach(WMLocalUnitConverter.Category.allCases) { Text($0.label).tag($0) }
                }
                Picker("Desde", selection: $from) {
                    ForEach(category.units) { Text($0.rawValue).tag($0) }
                }
                Picker("A", selection: $to) {
                    ForEach(category.units) { Text($0.rawValue).tag($0) }
                }
                TextField("Cantidad", text: $quantity)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("wm.units.quantity")
                if let result = WMLocalUnitConverter.convert(quantity, category: category, from: from, to: to) {
                    Text(result.formatted(.number.precision(.significantDigits(1...10))) + " " + to.rawValue)
                        .accessibilityIdentifier("wm.units.result")
                } else if !quantity.isEmpty {
                    Text("Cantidad inválida").foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Convertir unidades")
        .onChange(of: category) { value in
            from = value.units[0]
            to = value.units[1]
        }
        .onDisappear { quantity = "" }
    }
}
