import Foundation

var total = 0
var failures = 0
func check(_ title: String, _ condition: Bool) {
    total += 1
    if !condition { failures += 1 }
    print("\(condition ? "PASS" : "FAIL"): \(title)")
}
typealias C = WMLocalUnitConverter
check("one mile uses the pinned Android factor", C.convert("1", category: .length, from: .mile, to: .meter) == 1609.344)
check("accepts Spanish or point decimal, without grouping", C.convert("2,5", category: .length, from: .meter, to: .centimeter) == 250
      && C.convert("2.5", category: .length, from: .meter, to: .centimeter) == 250)
check("mass conversion preserves configured factors", C.convert("1", category: .mass, from: .pound, to: .kilogram) == 0.45359237)
let sameTemperature = C.convert("-40", category: .temperature, from: .celsius, to: .fahrenheit)
check("negative temperature is allowed and the affine offset is preserved",
      abs((sameTemperature ?? 0) + 40) < 1e-9 && C.convert("0", category: .temperature, from: .celsius, to: .kelvin) == 273.15)
check("wrong categories and negative length are refused", C.convert("1", category: .mass, from: .pound, to: .meter) == nil
      && C.convert("-1", category: .length, from: .meter, to: .centimeter) == nil)
check("nonfinite, grouped, mixed-separator and long values are refused", ["NaN","  ", "1,2.3", "1 000", "1e3", String(repeating: "1", count: 33)].allSatisfy {
    C.convert($0, category: .length, from: .meter, to: .centimeter) == nil
})
check("area and volume use the Android sizes", C.convert("1", category: .area, from: .hectare, to: .squareMeter) == 10_000
      && C.convert("1", category: .volume, from: .gallonUK, to: .liter) == 4.54609
      && C.convert("1", category: .volume, from: .gallonUS, to: .liter) == 3.785411784)
check("pinned speed and time conversion", C.convert("36", category: .speed, from: .kilometerPerHour, to: .meterPerSecond) == 10
      && C.convert("1", category: .time, from: .week, to: .hour) == 168)
check("fuel conversion is reciprocal in both directions", C.convert("5", category: .fuel, from: .litersPer100km, to: .kilometersPerLiter) == 20
      && C.convert("20", category: .fuel, from: .kilometersPerLiter, to: .litersPer100km) == 5)
check("fuel constants and undefined zero are handled locally", C.convert("10", category: .fuel, from: .litersPer100km, to: .mpgUS) == 235.214583 / 10
      && C.convert("0", category: .fuel, from: .kilometersPerLiter, to: .kilometersPerLiter) == nil
      && C.convert("0", category: .fuel, from: .litersPer100km, to: .mpgUS) == nil)
let catalogSizes = C.Category.allCases.map { $0.units.count }
check("all 107 original fixed units are grouped in Android category order",
      catalogSizes == [12,9,3,12,13,6,8,10,8,5,6,6,5,4]
      && Set(C.Category.allCases.flatMap { $0.units }).count == 107)
check("data conversion distinguishes decimal and binary magnitudes",
      C.convert("1", category: .data, from: .megabyte, to: .byte) == 1_000_000
      && C.convert("1", category: .data, from: .mebibyte, to: .byte) == 1_048_576
      && C.convert("8", category: .data, from: .bit, to: .byte) == 1)
check("energy safeguards extreme scales without sacrificing the Android constants",
      C.convert("1", category: .energy, from: .electronvolt, to: .joule) == 1.602176634e-19
      && C.convert("1", category: .energy, from: .kilowattHour, to: .joule) == 3_600_000)
check("power and pressure retain Android’s distinct unit values",
      C.convert("1", category: .power, from: .metricHorsepower, to: .watt) == 735.49875
      && C.convert("1", category: .power, from: .horsepower, to: .watt) == 745.69987158227
      && C.convert("1", category: .pressure, from: .atmosphere, to: .pascal) == 101_325)
check("angle and frequency support ratios as well as scale",
      C.convert("1", category: .angle, from: .turn, to: .degree) == 360
      && C.convert("60", category: .frequency, from: .rpm, to: .hertz) == 1)
check("fuel gallon systems are distinct while both refuse undefined zero",
      C.convert("10", category: .fuel, from: .litersPer100km, to: .mpgUK) == 282.480936 / 10
      && C.convert("0", category: .fuel, from: .litersPer100km, to: .mpgUK) == nil)
check("all unit pairs stay finite and round-trip for a moderate positive amount",
      C.Category.allCases.allSatisfy { category in
          category.units.allSatisfy { from in
              category.units.allSatisfy { to in
                  guard let converted = C.convert("2", category: category, from: from, to: to) else { return false }
                  // Extreme ratios intentionally exceed the entry cap, or need scientific
                  // notation which the editor does not accept. Check their forward map only.
                  guard abs(converted) >= 1e-10, abs(converted) <= 1e12 else { return converted.isFinite }
                  let fixed = String(format: "%.20f", locale: Locale(identifier: "en_US_POSIX"), converted)
                  guard fixed.utf8.count <= 32 else { return converted.isFinite }
                  guard let restored = C.convert(fixed, category: category, from: to, to: from) else { return false }
                  return abs(restored - 2) < 1e-7
              }
          }
      })
print("Local unit converter: \(total - failures)/\(total) passed; \(failures) failed")
if failures > 0 { exit(1) }
