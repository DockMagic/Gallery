import Foundation
var count = 0
func check(_ ok: Bool, _ label:String) {
    expect(ok,label)
    count += 1
}
var b = Book()
b.use("Ghost")
check(b.history.isEmpty && !b.ready,"Empty")
b.add("   ")
b.add(String(repeating:"9",count:100000))
b.add("\u{202e}bad")
check(b.kids.isEmpty,"Reject invalid names")
b.add("  Bo ")
b.add("BO")
check(b.kids == ["Bo"],"Trim and deduplicate")
b.add("Lift",child:false)
b.add("Film",child:false)
b.add("Jo")
check(b.next("Lift") == "Jo" && b.next("Film") == "Jo","New first")
b.toggle("Jo")
b.use("Jo")
check(b.history.isEmpty && b.next("Film") == "Bo" && b.next("Lift") == "Jo","Skip scoped")
b.toggle("Bo")
check(b.next("Film") == nil,"All away")
b.toggle("Bo")
let midnight = Date(timeIntervalSince1970:1709251200)
b.use("Bo",at:midnight.addingTimeInterval(-1))
b.toggle("Jo")
check(b.next("Film") == "Jo","Return preserves priority")
b.use("Jo",at:midnight)
check(b.next("Film") == "Bo","Least recent")
let utc = TimeZone(secondsFromGMT:0) ?? .current
check(b.history.first?.stamp(zone:utc) == "Mar 1, 2024 · 00:00","Midnight")
check(b.history.last?.stamp(zone:utc) == "Feb 29, 2024 · 23:59","Leap month")
b.use("Jo",at:Date(timeIntervalSince1970:1e100))
check(b.history.count == 2,"Bad date")
for _ in 0..<30 { b.use("Jo",at:midnight) }
check(b.history.count == 20 && b.next("Film") == "Bo","History independent")
b.toggle("Bo")
b.nameDraft = "Ada"
let data = try b.saved()
check(try Book.read(data) == b,"Round trip")
check((try? Book.read("bad")) == nil,"Corrupt storage")
b.version = 1
b.absent = nil
let migrated = try Book.read(b.saved())
check(migrated.version == 2 && migrated.next("Film") == "Bo","Migration")
b.version = Int.max
check((try? Book.read(b.saved())) == nil,"Future version")
for i in 0..<50 { b.add("Child \(i)"); b.add("Thing \(i)",child:false) }
check(b.kids.count == 16 && b.hooks.count == 24,"Limits")
b.version = 2
b.lines["Film"] = []
check((try? Book.read(b.saved())) == nil,"Broken line")
var family = Book.example
let original = family
family.use("Mia")
check(family.next("Front seat") == "Ivy","Advance")
family = try Book.read(family.saved())
family.undo()
check(family.lines == original.lines && family.history == original.history,"Persistent undo")
let once = family
family.undo()
check(family == once,"Single undo")
family.use("Ivy")
family.rename("Leo",to:"Leon",child:true)
check(family.away("Front seat").contains("Leon") && family.history.contains { $0.child == "Leon" } == false,"Rename away")
family.rename("Front seat",to:"Seat",child:false)
check(family.focus == "Seat" && family.history.first?.thing == "Seat","Rename hook")
family.rename("Mia",to:"IVY",child:true)
check(family.kids.contains("Mia"),"Rename collision")
family.undo()
check(family.lines["Seat"] == ["Mia","Ivy","Leon"],"Undo after edits")
family.delete("Leon",child:true)
check(family.away("Seat").isEmpty && family.lines.values.allSatisfy { !$0.contains("Leon") },"Remove everywhere")
family.use("Mia")
family.delete("Seat",child:false)
check(family.previousLine == nil && family.focus == "Film pick","Delete active hook")
check(try Book.read(family.saved()) == family,"Retain past turns")
for i in 0..<20 { family.use("Ivy",at:midnight.addingTimeInterval(Double(i))) }
let before = family.history
family.use("Mia")
family.undo()
check(family.history == before,"Restore twentieth turn")
family.delete("Ivy",child:true)
family.delete("Mia",child:true)
check(try Book.read(family.saved()).kids.isEmpty,"Empty roster with history")
let archive = family.history
family.add("Ivy")
family.rename("Ivy",to:"Rose",child:true)
check(archive == family.history,"Reused names leave past turns intact")
