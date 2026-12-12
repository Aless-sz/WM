import Foundation

/// Local subset of Android UnitConvert: shared affine/reciprocal formulas and fixed units.
/// No dynamic units, currencies, clipboard, history or host-document access.
enum WMLocalUnitConverter {
    enum Category: String, CaseIterable, Identifiable {
        case length, mass, temperature, area, volume, speed, time, fuel
        var id: Self { self }
        var label: String {
            switch self {
            case .length: return "Longitud"
            case .mass: return "Masa"
            case .temperature: return "Temperatura"
            case .area: return "Área"
            case .volume: return "Volumen"
            case .speed: return "Velocidad"
            case .time: return "Tiempo"
            case .fuel: return "Rendimiento de combustible"
            }
        }
        var units: [Unit] {
            switch self {
            case .length: return [.centimeter, .meter, .kilometer, .inch, .foot, .mile]
            case .mass: return [.gram, .kilogram, .ounce, .pound]
            case .temperature: return [.celsius, .fahrenheit, .kelvin]
            case .area: return [.squareMeter, .hectare, .squareKilometer, .acre]
            case .volume: return [.milliliter, .liter, .cubicMeter, .gallonUS, .gallonUK]
            case .speed: return [.meterPerSecond, .kilometerPerHour, .milePerHour, .knot]
            case .time: return [.second, .minute, .hour, .day, .week]
            case .fuel: return [.litersPer100km, .kilometersPerLiter, .mpgUS]
            }
        }
    }

    enum Unit: String, Identifiable {
        case centimeter = "cm", meter = "m", kilometer = "km", inch = "in", foot = "ft", mile = "mi"
        case gram = "g", kilogram = "kg", ounce = "oz", pound = "lb"
        case celsius = "°C", fahrenheit = "°F", kelvin = "K"
        case squareMeter = "m²", hectare = "ha", squareKilometer = "km²", acre = "ac"
        case milliliter = "mL", liter = "L", cubicMeter = "m³", gallonUS = "gal US", gallonUK = "gal UK"
        case meterPerSecond = "m/s", kilometerPerHour = "km/h", milePerHour = "mph", knot = "kn"
        case second = "s", minute = "min", hour = "h", day = "d", week = "wk"
        case litersPer100km = "L/100 km", kilometersPerLiter = "km/L", mpgUS = "mpg US"
        var id: Self { self }

        fileprivate var isReciprocal: Bool { self == .kilometersPerLiter || self == .mpgUS }

        fileprivate var mapping: (factor: Double, offset: Double) {
            switch self {
            case .centimeter: return (0.01, 0)
            case .meter, .kilogram, .kelvin, .squareMeter, .liter, .meterPerSecond, .second, .litersPer100km:
                return (1, 0)
            case .kilometer: return (1000, 0)
            case .inch: return (0.0254, 0)
            case .foot: return (0.3048, 0)
            case .mile: return (1609.344, 0)
            case .gram: return (0.001, 0)
            case .ounce: return (0.028349523125, 0)
            case .pound: return (0.45359237, 0)
            case .celsius: return (1, 273.15)
            case .fahrenheit: return (5.0 / 9.0, 273.15 - 32 * 5.0 / 9.0)
            case .hectare: return (10_000, 0)
            case .squareKilometer: return (1_000_000, 0)
            case .acre: return (4046.8564224, 0)
            case .milliliter: return (0.001, 0)
            case .cubicMeter: return (1000, 0)
            case .gallonUS: return (3.785411784, 0)
            case .gallonUK: return (4.54609, 0)
            case .kilometerPerHour: return (1.0 / 3.6, 0)
            case .milePerHour: return (0.44704, 0)
            case .knot: return (1852.0 / 3600.0, 0)
            case .minute: return (60, 0)
            case .hour: return (3600, 0)
            case .day: return (86_400, 0)
            case .week: return (604_800, 0)
            case .kilometersPerLiter: return (100, 0)
            case .mpgUS: return (235.214583, 0)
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
        if number == 0 && (from.isReciprocal || to.isReciprocal) { return nil }
        if from == to { return number }
        let base = from.isReciprocal ? from.mapping.factor / number
            : number * from.mapping.factor + from.mapping.offset
        guard base.isFinite, !to.isReciprocal || base > 0 else { return nil }
        let result = to.isReciprocal ? to.mapping.factor / base
            : (base - to.mapping.offset) / to.mapping.factor
        return result.isFinite ? result : nil
    }
}
