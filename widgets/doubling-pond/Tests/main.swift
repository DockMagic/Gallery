import Foundation

let empty = try Scenario.read(nil)
expect(empty == Scenario(), "Missing storage starts an empty pond")
expect(empty.period == nil && empty.estimate == nil, "No answers without a rate")
expect(empty.count(2026) == nil && empty.currentAge(2026) == nil, "No invented milestones or age")

expect(Scenario.snap(-10) == 0.5, "Clamp below the minimum")
expect(Scenario.snap(.greatestFiniteMagnitude) == 20, "Clamp above the maximum")
expect(Scenario.snap(.nan) == 0.5, "Invalid dial input falls back safely")
expect(Scenario.snap(4.58) == 4.6, "Round to a tenth of a percentage point")
expect(Scenario(rate: 0.5).estimate == 144, "Minimum rate estimate")
expect(Scenario(rate: 20).estimate == 3.6, "Maximum rate estimate")

var pond = Scenario(rate: 8, age: "29", anchor: 2026, target: "2035")
expect(pond.estimate == 9, "Rule of 72 uses percentage points")
expect(abs((pond.period ?? 0) - 9.00646834) < 0.000001, "Annual compounding uses the decimal rate")
expect(pond.count(2026) == 0, "Rounding to nine years cannot trigger an early doubling")
pond.target = "2045"
expect(pond.count(2026) == 2 && pond.verb == "double", "Two complete doublings in 19 years")
let originalPeriod = pond.period
pond.inflation = true
expect(pond.period == originalPeriod && pond.verb == "halve", "Buying power halves when prices double")
expect(pond.count(2026) == 2, "Two complete halvings in 19 years")

let restored = try Scenario.read(pond.encoded())
expect(restored == pond, "All saved settings survive a round trip")
expect(restored.currentAge(2027) == 30, "Restored age uses its original year")
let legacy = try Scenario.read(#"{"rate":5}"#)
expect(legacy == Scenario(rate: 5), "Older records use defaults for absent fields")
let rateOnly = try Scenario.read("5.28")
expect(rateOnly == Scenario(rate: 5.3), "Legacy numeric rates use dial increments")
for bad in ["broken", "{}", "1e300", #"{"rate":0}"#, #"{"rate":21}"#, #"{"anchor":9223372036854775807,"age":"3"}"#] {
    expect((try? Scenario.read(bad)) == nil, "Reject invalid saved record \(bad)")
}

pond.rate = 20
pond.target = "2026"
expect(pond.count(2026) == 0, "Current year has no completed periods")
pond.target = "2146"
expect(pond.count(2026) == 31, "Maximum horizon and rate")
for invalid in ["", "2025", "2147", "2030.5", "year", String(repeating: "9", count: 400)] {
    pond.target = invalid
    expect(pond.count(2026) == nil, "Reject invalid target year \(invalid.prefix(12))")
}
for invalid in ["-1", "121", "2.5", "abc", String(repeating: "9", count: 400)] {
    pond.age = invalid
    expect(pond.currentAge(2026) == nil, "Reject invalid age \(invalid.prefix(12))")
}
pond.age = "0"
expect(pond.currentAge(2026) == 0, "Allow age zero")
pond.age = "120"
expect(pond.currentAge(2026) == 120, "Allow the upper age limit")

// Cross local midnight by one second, independent of the host time zone.
let iso = ISO8601DateFormatter()
let dated = Scenario(rate: 8, age: "29", anchor: 2024, target: "2034")
for (stamp, nextYear) in [
    ("2024-01-31T23:59:59+07:00", 2024),
    ("2024-02-29T23:59:59+07:00", 2024),
    ("2024-04-30T23:59:59+07:00", 2024),
    ("2024-12-31T23:59:59+07:00", 2025)
] {
    guard let date = iso.date(from: stamp), let zone = TimeZone(secondsFromGMT: 7 * 3600) else {
        expect(false, "Parse calendar fixture \(stamp)")
        continue
    }
    let before = Scenario.year(date, zone: zone)
    let after = Scenario.year(date.addingTimeInterval(1), zone: zone)
    expect(before == 2024 && after == nextYear, "Local year across midnight at \(stamp)")
    expect(dated.currentAge(after) == (nextYear == 2024 ? 29 : 30), "Age changes only at New Year at \(stamp)")
    expect(dated.count(after) == (nextYear == 2024 ? 1 : 0), "Remaining full periods after \(stamp)")
}

expect(Scenario.ageLabel(26, elapsed: 0) == "Age 26", "Current age is exact")
expect(Scenario.ageLabel(26, elapsed: 11.9) == "About 38", "Round first milestone age up")
expect(Scenario.ageLabel(26, elapsed: 47.6) == "About 74", "Round later milestone age up")
expect(Scenario.ageLabel(26, elapsed: 35.3) == "About 61", "Round milestone age down")
