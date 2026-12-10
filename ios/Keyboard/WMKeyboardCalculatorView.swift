import UIKit

/// Offline four-operation tool with percentages. Operands come only from this keypad and
/// remain in memory until the panel goes away (no clipboard/document reads).
final class WMKeyboardCalculatorView: UIStackView {
    private var first = ""
    private var second = ""
    private var operation: WMQuickCalc.Operation?
    private var result: String?
    private var problem: String?
    private let display = UILabel()
    private let send = UIButton(type: .system)
    private let insertResult: (String) -> Void

    init(ink: UIColor, fill: UIColor, accent: UIColor, cornerRadius: CGFloat,
         insertResult: @escaping (String) -> Void) {
        self.insertResult = insertResult
        super.init(frame: .zero)
        axis = .vertical
        spacing = 4
        display.accessibilityIdentifier = "wm.k.calc.display"
        display.accessibilityTraits.insert(.updatesFrequently)
        display.font = .monospacedDigitSystemFont(ofSize: 19, weight: .medium)
        display.textColor = ink
        display.textAlignment = .right
        display.adjustsFontSizeToFitWidth = true
        display.minimumScaleFactor = 0.6
        display.heightAnchor.constraint(greaterThanOrEqualToConstant: 28).isActive = true
        addArrangedSubview(display)
        let keypad = [["7", "8", "9", "÷", "C"], ["4", "5", "6", "×", "⌫"],
                      ["1", "2", "3", "−", "="], ["0", ",", "±", "+", "%"]]
        let ids = ["÷": "divide", "×": "multiply", "−": "subtract", "+": "add", ",": "decimal",
                   "±": "sign", "⌫": "delete", "=": "equals", "C": "clear", "%": "percent"]
        let names = ["÷": "Dividir", "×": "Multiplicar", "−": "Restar", "+": "Sumar",
                     ",": "Separador decimal", "±": "Cambiar signo", "⌫": "Borrar dígito",
                     "=": "Calcular", "C": "Limpiar cálculo", "%": "Porcentaje"]
        for labels in keypad {
            let row = UIStackView()
            row.spacing = 4
            row.distribution = .fillEqually
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 33).isActive = true
            for glyph in labels {
                let key = UIButton(type: .system)
                key.setTitle(glyph, for: .normal)
                key.setTitleColor(ink, for: .normal)
                key.backgroundColor = fill
                key.layer.cornerRadius = cornerRadius
                key.accessibilityIdentifier = "wm.k.calc." + (ids[glyph] ?? glyph)
                key.accessibilityLabel = names[glyph] ?? glyph
                key.addAction(UIAction { [weak self] _ in self?.press(glyph) }, for: .touchUpInside)
                row.addArrangedSubview(key)
            }
            addArrangedSubview(row)
        }
        send.setTitle("Insertar resultado", for: .normal)
        send.setTitleColor(ink, for: .normal)
        send.backgroundColor = accent.withAlphaComponent(0.30)
        send.layer.cornerRadius = cornerRadius
        send.accessibilityIdentifier = "wm.k.calc.insert"
        send.heightAnchor.constraint(greaterThanOrEqualToConstant: 34).isActive = true
        send.addAction(UIAction { [weak self] _ in
            guard let self, let result = self.result else { return }
            self.insertResult(result)
        }, for: .touchUpInside)
        addArrangedSubview(send)
        refresh()
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) no disponible") }

    override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow == nil { reset() }
        super.willMove(toWindow: newWindow)
    }

    private func reset() {
        first = ""
        second = ""
        operation = nil
        result = nil
        problem = nil
        refresh()
    }

    private func press(_ glyph: String) {
        defer { refresh() }
        if glyph == "C" { reset(); return }
        if let next = WMQuickCalc.Operation(rawValue: glyph) {
            if let result {
                first = result
                second = ""
            }
            guard !first.isEmpty, first != "-" else { return }
            operation = next
            result = nil
            problem = nil
            return
        }
        if glyph == "%" || glyph == "=" {
            // A displayed answer may be inserted or used for a new operation;
            // pressing = after % must not replace it with a non-percent result.
            guard result == nil else { return }
            if let operation {
                finish {
                    if glyph == "%" { return try WMQuickCalc.calculatePercent(first, operation, second) }
                    return try WMQuickCalc.calculate(first, operation, second)
                }
            } else if glyph == "%" {
                finish { try WMQuickCalc.percent(first) }
            }
            return
        }
        if result != nil { reset() }
        problem = nil
        var operand = operation == nil ? first : second
        switch glyph {
        case "⌫": if !operand.isEmpty { operand.removeLast() }
        case "±": operand = operand.hasPrefix("-") ? String(operand.dropFirst()) : "-" + operand
        case ",":
            guard !operand.contains(".") else { return }
            if operand.isEmpty || operand == "-" { operand += "0" }
            operand += "."
        default:
            guard operand.filter(\.isNumber).count < 18 else { return }
            operand += glyph
        }
        if operation == nil { first = operand } else { second = operand }
    }

    private func finish(_ calculate: () throws -> String) {
        do {
            result = try calculate()
            problem = nil
        } catch WMQuickCalc.CalculationError.divisionByZero {
            result = nil
            problem = "No se puede dividir por cero"
        } catch {
            result = nil
            problem = "Operación no válida"
        }
    }

    private func refresh() {
        let expression = [first, operation?.rawValue ?? "", second].filter { !$0.isEmpty }.joined(separator: " ")
        display.text = problem ?? result ?? (expression.isEmpty ? "0" : expression)
        send.isEnabled = result != nil
        send.alpha = result == nil ? 0.52 : 1
    }
}
