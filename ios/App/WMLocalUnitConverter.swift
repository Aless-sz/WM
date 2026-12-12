import Foundation

/// Local subset of Android UnitConvert: shared affine formula and fixed units.
/// No dynamic units, currencies, clipboard, history or host-document access.
enum WMLocalUnitConverter {
    enum Category: String, CaseIterable, Identifiable {
        case length, mass, temperature
        var id: Self { self }
        var label: String {
            switch self { case .length: return "Longitud"; case .mass: return "Masa"; case .temperature: return "Temperatura" }
        }
        var units: [Unit] {
            switch self {
            case .length: return [.centimeter, .meter, .kilometer, .inch, .foot, .mile]
            case .mass: return [.gram, .kilogram, .ounce, .pound]
            case .temperature: return [.celsius, .fahrenheit, .kelvin]
            }
        }
    }

    enum Unit: String, Identifiable {
        case centimeter = "cm", meter = "m", kilometer = "km", inch = "in", foot = "ft", mile = "mi"
        case gram = "g", kilogram = "kg", ounce = "oz", pound = "lb"
        case celsius = "°C", fahrenheit = "°F", kelvin = "K"
        var id: Self { self }

        fileprivate var mapping: (factor: Double, offset: Double) {
            switch self {
            case .centimeter: return (0.01, 0)
            case .meter, .kilogram, .kelvin: return (1, 0)
            case .kilometer: return (1000, 0)
            case .inch: return (0.0254, 0)
            case .foot: return (0.3048, 0)
            case .mile: return (1609.344, 0)
            case .gram: return (0.001, 0)
            case .ounce: return (0.028349523125, 0)
            case .pound: return (0.45359237, 0)
            case .celsius: return (1, 273.15)
            case .fahrenheit: return (5.0 / 9.0, 273.15 - 32 * 5.0 / 9.0)
            }
        }
    }

    static func convert(_ input: String, category: Category, from: Unit, to: Unit) -> Double? {
        guard input.utf8.count <= 32, category.units.contains(from), category.units.contains(to) else { return nil }
        let text = input.trimmingCharacters(in: .whitespaces)
        var digits = 0
        var separator = false
        for (index, byte) in text.utf8.enumerated() {
            if (48...57).contains(byte) { digits += 1 }
            else if index == 0 && (byte == 43 || byte == 45) { continue }
            else if !separator && (byte == 44 || byte == 46) { separator = true }
            else { return nil }
        }
        guard digits > 0, let number = Double(text.replacingOccurrences(of: ",", with: ".")),
              number.isFinite, abs(number) <= 1e12, category == .temperature || number >= 0 else { return nil }
        if from == to { return number }
        let base = number * from.mapping.factor + from.mapping.offset
        let result = (base - to.mapping.offset) / to.mapping.factor
        return result.isFinite ? result : nil
    }
}
