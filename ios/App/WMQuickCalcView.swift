import SwiftUI

struct WMQuickCalcView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var first = ""
    @State private var second = ""
    @State private var operation = WMQuickCalc.Operation.add
    @State private var result: String?

    var body: some View {
        Form {
            Section("Operación local") {
                TextField("Primer número", text: $first)
                    .keyboardType(.numbersAndPunctuation)
                    .accessibilityIdentifier("wm.calc.first")
                Picker("Operación", selection: $operation) {
                    ForEach(WMQuickCalc.Operation.allCases) { choice in
                        Text(choice.rawValue).tag(choice)
                    }
                }
                .pickerStyle(.segmented)
                TextField("Segundo número", text: $second)
                    .keyboardType(.numbersAndPunctuation)
                    .accessibilityIdentifier("wm.calc.second")
                Button("Calcular") {
                    do { result = try WMQuickCalc.calculate(first, operation, second) }
                    catch WMQuickCalc.CalculationError.divisionByZero { result = "No se puede dividir por cero." }
                    catch { result = "Escribe dos números válidos de hasta 18 dígitos." }
                }
            }
            if let result {
                Section("Resultado") {
                    Text(result)
                        .accessibilityIdentifier("wm.calc.result")
                        .textSelection(.enabled)
                }
            }
            Text("No guarda operaciones ni consulta el texto de otras apps.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .navigationTitle("Calculadora")
        .onDisappear(perform: clear)
        .onChange(of: scenePhase) { phase in if phase == .background { clear() } }
    }

    private func clear() {
        first = ""
        second = ""
        result = nil
        operation = .add
    }
}
