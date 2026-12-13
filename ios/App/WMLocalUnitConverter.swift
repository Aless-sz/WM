import Foundation

/// Fixed Android UnitConvert catalog and affine/reciprocal formulas, in source order.
/// No dynamic units, currencies, clipboard, history or host-document access.
enum WMLocalUnitConverter {
    enum Category: String, CaseIterable, Identifiable {
        case length, mass, temperature, area, volume, speed, time, data, energy, power, pressure, angle, frequency, fuel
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
            case .data: return "Datos"
            case .energy: return "Energía"
            case .power: return "Potencia"
            case .pressure: return "Presión"
            case .angle: return "Ángulo"
            case .frequency: return "Frecuencia"
            case .fuel: return "Rendimiento de combustible"
            }
        }
        var units: [Unit] {
            switch self {
            case .length: return [.millimeter, .centimeter, .meter, .kilometer, .inch, .foot, .yard, .mile, .nauticalMile, .micrometer, .nanometer, .lightYear]
            case .mass: return [.milligram, .gram, .kilogram, .tonne, .ounce, .pound, .stone, .tonUS, .carat]
            case .temperature: return [.celsius, .fahrenheit, .kelvin]
            case .area: return [.squareMillimeter, .squareCentimeter, .squareMeter, .hectare, .squareKilometer, .squareInch, .squareFoot, .squareYard, .acre, .squareMile, .katha, .bigha]
            case .volume: return [.milliliter, .liter, .cubicMeter, .teaspoonUS, .tablespoonUS, .fluidOunceUS, .cupUS, .pintUS, .quartUS, .gallonUS, .gallonUK, .cubicInch, .cubicFoot]
            case .speed: return [.meterPerSecond, .kilometerPerHour, .milePerHour, .knot, .footPerSecond, .mach]
            case .time: return [.millisecond, .second, .minute, .hour, .day, .week, .month, .year]
            case .data: return [.bit, .byte, .kilobyte, .megabyte, .gigabyte, .terabyte, .kibibyte, .mebibyte, .gibibyte, .tebibyte]
            case .energy: return [.joule, .kilojoule, .calorie, .kilocalorie, .wattHour, .kilowattHour, .btu, .electronvolt]
            case .power: return [.watt, .kilowatt, .megawatt, .horsepower, .metricHorsepower]
            case .pressure: return [.pascal, .kilopascal, .bar, .atmosphere, .psi, .millimeterMercury]
            case .angle: return [.degree, .radian, .gradian, .turn, .arcminute, .arcsecond]
            case .frequency: return [.hertz, .kilohertz, .megahertz, .gigahertz, .rpm]
            case .fuel: return [.litersPer100km, .kilometersPerLiter, .mpgUS, .mpgUK]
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
        case millimeter = "mm", yard = "yd", nauticalMile = "nmi", micrometer = "µm", nanometer = "nm", lightYear = "ly"
        case milligram = "mg", tonne = "t", stone = "st", tonUS = "ton", carat = "ct"
        case squareMillimeter = "mm²", squareCentimeter = "cm²", squareInch = "in²", squareFoot = "ft²"
        case squareYard = "yd²", squareMile = "mi²", katha, bigha
        case teaspoonUS = "tsp", tablespoonUS = "tbsp", fluidOunceUS = "fl oz", cupUS = "cup"
        case pintUS = "pt", quartUS = "qt", cubicInch = "in³", cubicFoot = "ft³"
        case footPerSecond = "ft/s", mach = "Mach", millisecond = "ms", month = "mo", year = "yr"
        case bit, byte = "B", kilobyte = "kB", megabyte = "MB", gigabyte = "GB", terabyte = "TB"
        case kibibyte = "KiB", mebibyte = "MiB", gibibyte = "GiB", tebibyte = "TiB"
        case joule = "J", kilojoule = "kJ", calorie = "cal", kilocalorie = "kcal"
        case wattHour = "Wh", kilowattHour = "kWh", btu = "BTU", electronvolt = "eV"
        case watt = "W", kilowatt = "kW", megawatt = "MW", horsepower = "hp", metricHorsepower = "PS"
        case pascal = "Pa", kilopascal = "kPa", bar, atmosphere = "atm", psi, millimeterMercury = "mmHg"
        case degree = "°", radian = "rad", gradian = "gon", turn, arcminute = "′", arcsecond = "″"
        case hertz = "Hz", kilohertz = "kHz", megahertz = "MHz", gigahertz = "GHz", rpm
        case mpgUK = "mpg UK"
        var id: Self { self }

        fileprivate var isReciprocal: Bool { self == .kilometersPerLiter || self == .mpgUS || self == .mpgUK }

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
            case .mpgUK: return (282.480936, 0)
            case .millimeter, .millisecond: return (0.001, 0)
            case .yard: return (0.9144, 0)
            case .nauticalMile: return (1852, 0)
            case .micrometer, .milligram, .squareMillimeter: return (1e-6, 0)
            case .nanometer: return (1e-9, 0)
            case .lightYear: return (9.4607304725808e15, 0)
            case .tonne, .kilobyte, .kilojoule, .kilowatt, .kilopascal, .kilohertz: return (1000, 0)
            case .stone: return (6.35029318, 0)
            case .tonUS: return (907.18474, 0)
            case .carat: return (0.0002, 0)
            case .squareCentimeter: return (1e-4, 0)
            case .squareInch: return (0.00064516, 0)
            case .squareFoot: return (0.09290304, 0)
            case .squareYard: return (0.83612736, 0)
            case .squareMile: return (2_589_988.110336, 0)
            case .katha: return (66.8902, 0)
            case .bigha: return (1337.803, 0)
            case .teaspoonUS: return (0.00492892159375, 0)
            case .tablespoonUS: return (0.01478676478125, 0)
            case .fluidOunceUS: return (0.0295735295625, 0)
            case .cupUS: return (0.2365882365, 0)
            case .pintUS: return (0.473176473, 0)
            case .quartUS: return (0.946352946, 0)
            case .cubicInch: return (0.016387064, 0)
            case .cubicFoot: return (28.316846592, 0)
            case .footPerSecond: return (0.3048, 0)
            case .mach: return (340.29, 0)
            case .month: return (2_629_746, 0)
            case .year: return (31_556_952, 0)
            case .bit: return (0.125, 0)
            case .byte, .joule, .watt, .pascal, .degree, .hertz: return (1, 0)
            case .megabyte, .megawatt, .megahertz: return (1e6, 0)
            case .gigabyte, .gigahertz: return (1e9, 0)
            case .terabyte: return (1e12, 0)
            case .kibibyte: return (1024, 0)
            case .mebibyte: return (1_048_576, 0)
            case .gibibyte: return (1_073_741_824, 0)
            case .tebibyte: return (1_099_511_627_776, 0)
            case .calorie: return (4.184, 0)
            case .kilocalorie: return (4184, 0)
            case .wattHour: return (3600, 0)
            case .kilowattHour: return (3_600_000, 0)
            case .btu: return (1055.05585262, 0)
            case .electronvolt: return (1.602176634e-19, 0)
            case .horsepower: return (745.69987158227, 0)
            case .metricHorsepower: return (735.49875, 0)
            case .bar: return (100_000, 0)
            case .atmosphere: return (101_325, 0)
            case .psi: return (6894.757293168, 0)
            case .millimeterMercury: return (133.322387415, 0)
            case .radian: return (180 / Double.pi, 0)
            case .gradian: return (0.9, 0)
            case .turn: return (360, 0)
            case .arcminute, .rpm: return (1.0 / 60, 0)
            case .arcsecond: return (1.0 / 3600, 0)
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
