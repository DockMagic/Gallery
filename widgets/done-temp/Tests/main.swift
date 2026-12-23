import Foundation

var s = Settings()
expect(s.pin == nil && s.result == .empty, "first launch")
for (food,c,f) in [(Food.poultry,74,165),(.ground,71,160),(.cuts,63,145),(.fish,63,145),(.eggs,71,160),(.leftovers,74,165)] {
    s.choose(food)
    expect(s.raw.isEmpty, "new food clears reading")
    for useF in [false,true] {
        s.changeUnit(useF)
        expect(s.raw.isEmpty, "unit reset")
        let target = useF ? f : c
        expectEqual(s.target,String(target)+(useF ? "°F" : "°C"))
        s.reading = String(target-1)+",99"
        expect(s.result == .low,"no premature rounding")
        s.reading = String(target)
        expect(s.result == (food == .cuts ? .rest : .reached),"exact minimum")
        s.reading = "  +\(target).10 "
        expect(s.result == (food == .cuts ? .rest : .reached),"above minimum")
    }
}
for bad in ["NaN","inf","1e9","160F","1,000","165.123","--1","573","-59",String(repeating:"9",count:100000)] {
    s.reading = bad
    expect(s.result == .invalid,"reject invalid reading")
}
s.changeUnit(false)
s.reading = "300"
expect(s.result == .reached,"upper limit")
s.reading = "-50"
expect(s.result == .low,"lower limit")
s.reading = "300.01"
expect(s.result == .invalid,"out of range")
s.reading = "74.0"
let date = ISO8601DateFormatter()
if let start = date.date(from:"2024-02-29T23:59:59Z") {
    let saved = try? s.encoded()
    for now in [start,start.addingTimeInterval(2)] {
        expect((try? Settings.restore(saved)) == s,"settings independent of midnight and leap day \(now)")
    }
} else { expect(false,"date fixture") }
expect((try? Settings.restore("fish"))?.pin == .fish,"legacy pin")
expect((try? Settings.restore(#"{"food":"eggs"}"#))?.target == "71°C","missing fields")
expect((try? Settings.restore("bad")) == nil,"corruption")
expect((try? Settings.restore(#"{"version":99}"#)) == nil,"future format")
s.choose(nil)
expect(s.target.isEmpty && s.raw.isEmpty,"unpin")

var dial = Settings(food:"poultry")
expect(dial.readingAngle == nil, "no needle before input")
expect(dial.targetAngle == 24, "poultry target on Celsius scale")
dial.reading = "68,5"
expect(dial.readingAngle == -9 && dial.targetAngle == 24, "independent needles")
dial.reading = "74"
expect(dial.readingAngle == dial.targetAngle && dial.result == .reached, "needles meet on target")
dial.changeUnit(true)
expect(dial.readingAngle == nil && dial.targetAngle == 15, "Fahrenheit resets reading")
dial.reading = "149"
expect(dial.readingAngle == -33 && dial.result == .low, "below target in Fahrenheit")
dial.reading = "572"
expect(dial.readingAngle == 130 && dial.result == .reached, "above scale")
dial.reading = "-58"
expect(dial.readingAngle == -130 && dial.result == .low, "below scale")
dial.reading = "NaN"
expect(dial.readingAngle == nil, "invalid hides reading")
dial.choose(nil)
expect(dial.targetAngle == nil, "unpin clears zone")
