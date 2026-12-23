import Foundation

var fit = Fit()
expect(fit.target(.desk) == nil, "No example on first use")
expect(fit.target(.chair) == nil, "No empty chair number")
fit[.height] = "175"
// 175 × 24% + 2 = 44. Elbow 24.5, eye 80.5, reach 77.
expect(fit.target(.chair) == 44, "Knee estimate includes shoes once")
expect(fit.target(.desk) == 69, "68.5 rounds up")
expect(fit.target(.screen) == 125, "Eye level from floor")
expect(fit.target(.distance) == 77, "Arm estimate")
expect(fit.estimated(.desk), "Height alone is marked estimated")
fit[.knee] = "45"
fit[.elbow] = "23,5"
fit[.eye] = "74"
fit[.arm] = "70"
fit[.height] = ""
expect(fit.target(.desk) == 69, "45 + 23.5 cm without stature")
expect(!fit.estimated(.desk), "Measured desk marked correctly")
expect(fit.target(.screen) == 119, "45 + 74 cm")
expect(fit.target(.distance) == 70, "Measured arm")
fit[.chair] = "41"
fit[.desk] = "75"
fit[.distance] = "60"
fit[.screen] = "119"
expect(fit.advice(.chair) == "Raise 4 cm", "Low chair")
expect(Fit.example.advice(.desk) == "Lower 6 cm, or set the chair to 51 cm and add a 6 cm footrest", "75 minus 24 gives 51, then subtract 45 for the footrest")
var fixed = Fit(fields:["knee":"42.4","elbow":"23.4","desk":"74.6","chair":"39"])
expect(fixed.advice(.desk) == "Lower 9 cm, or set the chair to 51 cm and add a 9 cm footrest", "Round only after subtracting fractional measurements")
fixed[.chair] = "53"
expect(fixed.advice(.desk).contains("chair to 51 cm"), "Fixed-desk chair setting is independent of current chair height")
fixed[.desk] = "76"
expect(fixed.advice(.desk).contains("chair to 53 cm and add a 10 cm footrest"), "Footrest uses 52.6 minus 42.4 before rounding")
fit[.desk] = "65"
expect(fit.advice(.desk) == "Raise 4 cm", "Low desk needs no footrest alternative")
fit[.screen] = "112"
expect(fit.advice(.screen) == "Raise 7 cm • use a stand or a book", "Support for low monitor")
fit[.screen] = "126"
expect(fit.advice(.screen) == "Lower 7 cm", "High monitor needs no stand")
fit[.screen] = "119"
fit[.desk] = "75"
expect(fit.advice(.distance) == "Move farther 10 cm", "Near display")
expect(fit.advice(.screen) == "On target", "No change needed")
fit[.chair] = "50"
expect(fit.advice(.chair).contains("footrest"), "Support for high chair")
expect(Measure.height.parse("250") == 250, "Upper bound inclusive")
expect(Measure.height.parse("250.1") == nil, "Reject above range")
expect(Measure.elbow.parse("-1") == nil, "No negative lengths")
expect(Measure.knee.parse("1.000") == nil, "Ambiguous grouping rejected")
expect(Measure.desk.parse(String(repeating:"9",count:5000)) == nil, "No overflow")
expect(Measure.eye.parse("NaN") == nil, "Reject nonfinite")
expect(Measure.arm.parse("7e1") == nil, "No exponent")
let restored = try? Fit.read(fit.encode())
expect(restored == fit, "All fields survive save and restore")
expect((try? Fit.read(nil)) == Fit(), "Fresh storage")
let old = try? Fit.read("{\"knee\":\"42\",\"elbow\":\"22\",\"legacy\":\"kept\"}")
expect(old?.target(.desk) == 64 && old?.fields["legacy"] == "kept", "Partial prior record")
expect((try? Fit.read("{bad")) == nil, "Unreadable save does not become empty")
fit[.elbow] = ""
expect(fit.target(.desk) == nil, "Removal immediately invalidates desk")
fit[.height] = "180"
fit[.knee] = "invalid"
expect(fit.target(.desk) == nil, "Bad override never silently estimated")
