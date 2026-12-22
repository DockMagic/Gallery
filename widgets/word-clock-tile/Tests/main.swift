expect(Reading.rows.count == 11 && Reading.rows.allSatisfy { $0.count == 11 }, "Clock reading")
let phrases = ["","FIVEPAST","TENPAST","QUARTERPAST","TWENTYPAST","TWENTYFIVEPAST","HALFPAST","TWENTYFIVETO","TWENTYTO","QUARTERTO","TENTO","FIVETO"]
for t in 0..<1440 {
 let rounded = Int((Double(t)/5).rounded()) * 5
 let m = rounded % 60
 let h = (rounded/60 + (m > 30 ? 1 : 0)) % 12
 let expected = "ITIS" + phrases[m/5] + Reading.hourWords[h] + (m == 0 ? "O’CLOCK" : "")
 let r = Reading(Date(timeIntervalSince1970: Double(t*60)),zone:.gmt)
 expect(r.active == Set(r.active).sorted() && String(r.active.map { Reading.letters[$0] }) == expected,"minute \(t)")
 expect(Int(r.hours) == t/60 && Int(r.minutes) == t%60, "Clock reading")
}
let midnight = Date(timeIntervalSince1970: 1709164800)
let leap = Reading(midnight,zone:.gmt)
expect(leap.dateLine == "February 29, 2024" && leap.weekday == "THURSDAY" && leap.time == "12:00 AM", "Clock reading")
let west = Reading(midnight,zone:TimeZone(secondsFromGMT:-3600)!)
expect(west.dateLine == "February 28, 2024" && west.time == "11:00 PM", "Clock reading")
expect(Reading(midnight.addingTimeInterval(43200),zone:.gmt).time == "12:00 PM", "Clock reading")
print("Passed all 1440 minutes, grid geometry, leap day, midnight, noon and time zone checks")
expectEqual(Reading(Date(timeIntervalSince1970: 1735689600), zone: .gmt).dateLine, "January 1, 2025")
