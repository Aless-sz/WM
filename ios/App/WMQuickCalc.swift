import Foundation

/// Offline subset of WM's calculator. No expression evaluator, history or document access.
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
        return try evaluate(a, operation, b)
    }

    static func percent(_ input: String) throws -> String {
        guard let value = number(input) else { throw CalculationError.malformed }
        return try format(value / 100)
    }

    /// Match WM's trailing percent: a share of the left value for +/−,
    /// and a literal hundredth for ×/÷. Never parse a free-form expression.
    static func calculatePercent(_ first: String, _ operation: Operation, _ second: String) throws -> String {
        guard let a = number(first), let rate = number(second) else { throw CalculationError.malformed }
        let fraction = rate / 100
        let operand: Decimal
        switch operation {
        case .add, .subtract: operand = a * fraction
        case .multiply, .divide: operand = fraction
        }
        return try evaluate(a, operation, operand)
    }

    private static func evaluate(_ a: Decimal, _ operation: Operation, _ b: Decimal) throws -> String {
        let result: Decimal
        switch operation {
        case .add: result = a + b
        case .subtract: result = a - b
        case .multiply: result = a * b
        case .divide:
            guard b != 0 else { throw CalculationError.divisionByZero }
            result = a / b
        }
        return try format(result)
    }

    private static func format(_ result: Decimal) throws -> String {
        guard !result.isNaN else { throw CalculationError.malformed }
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
