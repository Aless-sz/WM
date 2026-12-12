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
print("Local unit converter: \(total - failures)/\(total) passed; \(failures) failed")
if failures > 0 { exit(1) }
