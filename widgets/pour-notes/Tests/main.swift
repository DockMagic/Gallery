import Foundation

var p = Pour()
expect(p.problem != nil,"Blank recipe is incomplete")
expect(Book().active.isEmpty,"Empty log")
p["name"] = "Amber"
p["ml"] = "250"
p["factor"] = "0,88"
p["count"] = "4"
p["load"] = "10"
p["wax"] = "10"
p["oil"] = "50"
p["jar"] = "2"
p["wickPrice"] = "0.25"
expect(abs((p.mix?.wax ?? 0)-840)<0.00001,"Wax accounts for spill and fragrance")
expect(abs((p.mix?.oil ?? 0)-84)<0.00001,"Load is relative to wax")
expect(abs((p.mix?.cost ?? 0)-5.40)<0.00001,"Includes jar and wick once per candle")
expect(roundedText(5.4,money:true) == "5.40","Money keeps two decimals")
expect(p.warning != nil,"Missing label data is disclosed")
p["waxMax"] = "10"
p["oilMax"] = "11"
expect(p.warning == nil,"Equality allowed")
p["oilMax"] = "9"
expect(p.warning?.contains("Over") == true,"Lower fragrance maximum")
p["waxMax"] = "8"
expect(p.warning?.contains("8%") == true,"Lower wax maximum")
for (k,v) in [("count","0"),("count","1.5"),("ml","-1"),("days","36501"),("factor","NaN"),("load","101"),("jar","1e999"),("spill","2,3.4"),("wax",String(repeating:"9",count:500))] {
    var bad = p
    bad[k] = v
    expect(bad.mix == nil,"Reject invalid " + k)
}
p.poured = Day.number(Day.utc.date(from:DateComponents(year:2024,month:2,day:16)) ?? Date(),zone:Day.utc.timeZone)
expect(Day.label(p.due) == "Mar 1, 2024","Leap day counted")
expect(p.status(p.due-1) == "In 1 day","Singular day")
expect(p.status(p.due) == "Ready","Ready at midnight")
expect(Day.number(Day.date(p.due).addingTimeInterval(-1),zone:Day.utc.timeZone) == p.due-1,"Before midnight")
var book = Book(draft:p)
book.commit()
var q = Pour()
q.fields = p.fields
q.poured = p.poured - 3
book.draft = q
book.commit()
expect(book.active.first?.id == q.id,"Earliest first")
q.finished = true
q["notes"] = "Warm, even burn"
book.draft = q
book.commit()
expect(book.active.first?.id == p.id && book.items.count == 2,"Finished edit leaves queue")
book.draft = p
book.draft?["ml"] = ""
let raw = (try? book.encode()) ?? ""
let restored = try? Book.read(raw)
expect(restored?.draft?["ml"] == "","Incomplete draft persists")
expect(restored?.items.first?["notes"] == "Warm, even burn","Notes round trip")
let legacy = (try? JSONEncoder().encode([p])) ?? Data()
expect((try? Book.read(String(decoding:legacy,as:UTF8.self)))?.active.count == 1,"Earlier array format")
expect((try? Book.read("broken")) == nil,"Reject damaged storage")
expect((try? Book.read("{\"version\":99,\"items\":[]}")) == nil,"Protect future versions")

var check = Pour()
expect(check.warning?.contains("fragrance load") == true,"New recipe asks for load")
check["waxMax"] = "10"
check["oilMax"] = "8"
for value in ["", "abc", "-1", "101", "NaN"] {
    check["load"] = value
    expect(check.warning?.contains("fragrance load") == true,"Require valid load even with both limits")
}
check["load"] = "8"
expect(check.warning == nil,"Valid load at the lower limit passes")
for key in ["waxMax","oilMax"] {
    for value in ["", "?", "101"] {
        var incomplete = check
        incomplete[key] = value
        expect(incomplete.warning?.contains(key == "waxMax" ? "wax limit" : "fragrance limit") == true,"Identify bad or absent limit")
    }
}
check["waxMax"] = ""
check["load"] = "9"
expect(check.warning?.contains("Over") == true && check.warning?.contains("wax limit") == true,"Warn about known excess and missing second limit together")
