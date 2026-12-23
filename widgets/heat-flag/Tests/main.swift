import Foundation

// Independent whole degrees from NWS Little Rock and the Wilmington NWS Heat Tools chart.
expect(Heat.index(96,50).rounded() == 108, "Little Rock worked example")
expect(Heat.index(90,70).rounded() == 106, "Wilmington chart, hot humid air")
expect(Heat.index(96,65).rounded() == 121, "NWS event guide example")
expect(Heat.index(96,70).rounded() == 126, "extreme danger example")
// OSHA Heat NPRM economic analysis, p. 582 reports 105.2 F.
expect(abs(Heat.index(95,50) - 105.2) < 0.05, "95 F at 50 percent")
// Grouping NWS coefficients by descending powers of T with integer hundred-millionths
// gives 92.97216664 before adjustment. The high RH term is (95-85)/10 * (87-82)/5.
expect(abs(Heat.index(82,95) - 93.97216664) < 0.00001, "add one degree in high humidity")
// At 0% all RH terms vanish. At 95 F the dry correction is exactly -13/4.
expect(abs(Heat.index(95,0) - 87.3160311) < 0.000001, "dry adjustment at its maximum")
expect(abs(Heat.index(75,50) - 74.775) < 0.00001, "average with air temperature below 80")
expect(abs(Heat.index(80,40) - 79.79) < 0.00001, "do not round before choosing formula")
expect(abs(Heat.index(79,100) - 83.80052814) < 0.00001, "warm humid reading can cross 80 before air does")
expect(Heat.index(112,0).isFinite, "dry upper endpoint")
expect(Heat.index(113,0).isFinite, "no square root past endpoint")
expect(Band(79) == .below, "under caution")
expect(Band(80) == .caution && Band(89) == .caution, "caution range")
expect(Band(90) == .watch && Band(102) == .watch, "extreme caution boundaries")
expect(Band(103) == .danger && Band(124) == .danger, "danger boundaries")
expect(Band(125) == .extreme, "extreme danger starts at 125")
expect(Scale.celsius.toF(35) == 95 && Scale.celsius.toF(-40) == -40, "both reference conversions")
expect(Days.count(0) == "0 readings", "empty log grammar")
expect(Days.count(1) == "1 reading", "one reading grammar")
expect(Days.count(2) == "2 readings", "plural grammar")

var utc = Calendar(identifier:.gregorian)
utc.timeZone = TimeZone(secondsFromGMT:0) ?? .current
let jan = Date(timeIntervalSince1970:1704067200)
let dec = jan.addingTimeInterval(-1)
let jan2 = jan.addingTimeInterval(86400)
let leap = jan.addingTimeInterval(59*86400)
expect(Days.label(jan,now:jan,calendar:utc) == "Today", "today")
expect(Days.label(dec,now:jan,calendar:utc) == "Yesterday", "one second before New Year is yesterday")
expect(Days.label(jan2,now:jan,calendar:utc) == "Tomorrow", "tomorrow")
expect(Days.label(dec,now:jan2,calendar:utc) == "Dec 31, 2023", "past year shown as recorded")
expect(Days.format(leap,"MMM d, yyyy",utc) == "Feb 29, 2024", "leap month end")
expect(Days.label(leap,now:leap.addingTimeInterval(86400),calendar:utc) == "Yesterday", "March 1 follows Feb 29")

var form = Draft(unit:.celsius)
expect(form.reading(at:jan) == nil, "empty fields")
form.air = "  35,0 °C  "
form.humidity = " 50 % "
expect(form.reading(at:jan)?.display == "105°F", "paste Celsius and percent, display whole Fahrenheit")
form.air = "0"
form.humidity = "0"
expect(form.reading(at:jan) != nil, "both zeros valid")
form.air = "−12.5"
form.humidity = "100"
expect(form.reading(at:jan)?.air == -12.5, "negative air, upper humidity")
for bad in ["-1", "101", "1.2.3", "4.", ".", "1e5", "infinity", "NaN", " ", String(repeating:"9",count:10000)] {
    form.humidity = bad
    expect(form.reading(at:jan) == nil, "reject invalid humidity or unfinished input")
}
form.humidity = "45"
for bad in ["-41","60.1","95°F","-","9..2","1e999","1000000000000000000000000"] {
    form.air = bad
    expect(form.problem(at:jan) != nil, "explain invalid temperature")
}
form.air = "32"
form.date = jan2
expect(form.reading(at:jan) == nil, "future observations rejected")

var logbook = Archive()
expect(logbook.rows.isEmpty && logbook.day(jan,calendar:utc).isEmpty, "new book has no samples")
let first = Reading(date:dec,air:35,unit:.celsius,humidity:50)
let second = Reading(date:jan,air:96,unit:.fahrenheit,humidity:50)
logbook.record(second)
logbook.record(first)
expect(logbook.rows.first == second, "backfill does not take over flag")
expect(logbook.day(dec,calendar:utc) == [first], "prior year isolated")
expect(logbook.day(jan,calendar:utc) == [second], "midnight belongs to new day")
var moved = first
moved.date = jan.addingTimeInterval(60)
logbook.record(moved)
expect(logbook.rows == [moved,second], "edit moves day without duplicate")
expect(logbook.day(jan,calendar:utc).count == 2, "two readings in a day")
logbook.draft = Draft(second)
let stored = try? logbook.save()
expect(stored != nil, "archive saved with pending edit")
let restored = try? Archive.load(stored)
expect(restored == logbook, "read saved bytes and compare complete state")
expect((try? Archive.load(nil)) == Archive(), "missing file is first run")
expect((try? Archive.load(Data("broken".utf8))) == nil, "corruption fails closed")
var future = logbook
future.version = 3
expect((try? Archive.load(future.save())) == nil, "unknown version preserved without loading")
let older = try? JSONEncoder().encode([second,moved])
expect((try? Archive.load(older))?.rows == logbook.rows, "unversioned list migration")
let duplicate = try? JSONEncoder().encode([second,second])
expect((try? Archive.load(duplicate)) == nil, "ambiguous identities blocked")
let csv = String(decoding:Days.csv(logbook.rows,calendar:utc),as:UTF8.self)
expect(csv.contains("2024-01-01T00:01:00Z,35.0,C,50.0,105,Danger\r\n"), "CSV includes timestamp, original unit and index")
expect(csv.components(separatedBy:"\r\n").count == 4, "header and both rows end in CRLF")
logbook.delete(moved.id)
expect(logbook.rows.first == second, "delete restores next latest")
logbook.delete(second.id)
expect(logbook.rows.isEmpty && logbook.draft.edit == nil, "final deletion clears flag and edit")
let high = Hoist(seconds:0)
let falling = Hoist(seconds:0.15)
let gathered = Hoist(seconds:0.3)
let lifting = Hoist(seconds:0.4)
let raised = Hoist(seconds:0.5)
let opening = Hoist(seconds:0.65)
let open = Hoist(seconds:0.8)
expect(high.drop == 0 && high.spread == 1, "start high with a full flag")
expect(abs(falling.drop - 0.5) < 0.001 && abs(falling.spread - 0.595) < 0.001, "old cloth drops and rolls together")
let cooler = Reading(date:dec,air:72,unit:.fahrenheit,humidity:50)
expect(falling.shown(old:cooler,new:second)?.band == .below, "old colour retained on descent")
expect(gathered.drop == 1 && gathered.spread == 0.19, "rolled at the bottom at three tenths")
expect(gathered.shown(old:cooler,new:second)?.band == .danger, "new colour starts at bottom")
expect(abs(lifting.drop - 0.5) < 0.001 && lifting.spread == 0.19, "new cloth stays rolled on the way up")
expect(raised.drop == 0 && raised.spread == 0.19, "hoisted by five tenths")
expect(opening.drop == 0 && abs(opening.spread - 0.595) < 0.001, "new flag unrolls in place")
expect(open.drop == 0 && open.spread == 1, "fully open by eight tenths")
expect(open.shown(old:second,new:nil) == nil, "final delete ends on empty flag")
expect(Days.oldStamp(jan,now:jan,calendar:utc) == nil, "today keeps the heat heading")
expect(Days.oldStamp(dec,now:jan,calendar:utc) == "Dec 31", "midnight changes heading on New Year")
expect(Days.oldStamp(leap,now:leap.addingTimeInterval(86400),calendar:utc) == "Feb 29", "last month still displays its date")
expect(Days.oldStamp(jan,now:jan.addingTimeInterval(366*86400),calendar:utc) == "Jan ’24", "same date last year shows year")
let whole = Draft(Reading(date:dec,air:28,unit:.celsius,humidity:65))
expect(whole.air == "28" && whole.humidity == "65", "edit fields omit trailing zeros")
let fraction = Draft(Reading(date:dec,air:28.5,unit:.celsius,humidity:65.25))
expect(fraction.air == "28.5" && fraction.humidity == "65.25", "edit fields retain meter decimals")
form.date = nil
form.unit = .fahrenheit
form.air = " 95 f "
form.humidity = "50%"
expect(form.reading(at:jan)?.display == "105°F", "meter suffix with spaces")
form.air = "140"
form.humidity = "100"
expect(form.reading(at:jan) == nil, "reject implausible air and humidity pair")
form.air = "140.01"
form.humidity = "5"
expect(form.reading(at:jan) == nil, "Fahrenheit upper bound")
form.air = "-40"
expect(form.reading(at:jan) != nil, "lower endpoint included")
let sameMinute = Reading(date:jan,air:80,unit:.fahrenheit,humidity:40)
expect(sameMinute.display == "80°F" && sameMinute.band == .caution, "category matches the rounded flag")
logbook.record(second)
logbook.record(sameMinute)
expect(logbook.rows.first == sameMinute && logbook.rows.count == 2, "equal timestamps keep both readings in entry order")
expect((try? Archive.load(logbook.save())) == logbook, "identical timestamps survive restart")
var huge = Archive()
huge.draft.air = String(repeating:"1",count:5_000_001)
expect((try? huge.save()) == nil, "oversized saves fail without dropping entries")
let invalid = Reading(date:jan,air:Double.infinity,unit:.fahrenheit,humidity:50)
logbook.record(invalid)
expect(logbook.rows.count == 2, "non-finite reading never stored")
var zone = utc
zone.timeZone = TimeZone(identifier:"America/New_York") ?? .current
let spring = Date(timeIntervalSince1970:1710046800)
let late = Reading(date:spring.addingTimeInterval(23*3600),air:78,unit:.fahrenheit,humidity:50)
expect(Archive(rows:[late]).day(spring,calendar:zone).isEmpty, "spring daylight saving day ends after 23 hours")
