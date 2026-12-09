import Foundation

/// Offline subset of WM's calculator. No evaluator, history or document access.
enum WMQuickCalc {
    enum Operation: String, CaseIterable, Identifiable {
        case add = "+", subtract = "−", multiply = "×", divide = "÷"
        var id: String { rawValue }
    }
    enum CalculationError: Error, Equatable {
        case malformed, divisionByZero
    }

    static func calculate(_ first: String, _ operation: Operation, _ second: String) throws -> String {
        guard let a = number(first), let b = number(second) else { throw CalculationError.malformed }
        let result: Decimal
        switch operation {
        case .add: result = a + b
        case .subtract: result = a - b
        case .multiply: result = a * b
        case .divide:
            guard b != 0 else { throw CalculationError.divisionByZero }
            result = a / b
        }
        return NSDecimalNumber(decimal: result).stringValue
    }

    private static func number(_ raw: String) -> Decimal? {
        guard raw.utf8.count <= 24 else { return nil }
        let source = raw.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        let body = source.hasPrefix("-") ? source.dropFirst() : source[...]
        let scalars = body.utf8
        guard scalars.allSatisfy({ (48...57).contains($0) || $0 == 46 }),
              scalars.filter({ $0 == 46 }).count <= 1,
              (1...18).contains(scalars.filter({ (48...57).contains($0) }).count) else { return nil }
        return Decimal(string: source, locale: Locale(identifier: "en_US_POSIX"))
    }
}
