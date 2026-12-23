import Foundation

var b = Book()
expect(!b.addPet("   "), "Record check at line \(#line)")
expect(b.addPet(" Kitty "), "Record check at line \(#line)")
expect(!b.addPet("kitty"), "Record check at line \(#line)")
expect(b.addPet("Dog"), "Record check at line \(#line)")
expect(b.pending.isEmpty, "Record check at line \(#line)")
expect(Day.next("2024-01-31","1",.months) == "2024-02-29", "Record check at line \(#line)")
expect(Day.next("2024-02-29","1",.years) == "2025-02-28", "Record check at line \(#line)")
expect(Day.next("2025-12-31","1",.weeks) == "2026-01-07", "Record check at line \(#line)")
expect(Day.next("2025-02-29","1",.days) == nil, "Record check at line \(#line)")
expect(Day.next("9999-12-31","1",.days) == nil, "Record check at line \(#line)")
expect(Day.distance("2024-03-01","2024-02-29") == -1, "Record check at line \(#line)")
expect(Day.label(-1) == "1 day late", "Record check at line \(#line)")
expect(Day.label(0) == "Today", "Record check at line \(#line)")
for bad in ["","-1","0","1.2","1e6","999999999999999999999999","9223372036854775807"] {
    expect(Day.next("2025-01-01",bad,.days) == nil, "Record check at line \(#line)")
}
var f = b.form
f.interval = "2"
f.given = "2024-01-31"
expect(f.record(today:"2024-02-01") == nil, "Record check at line \(#line)")
f.product = " Spot A / β "
expect(f.record(today:"2024-01-30") == nil, "Record check at line \(#line)")
if var r = f.record(today:"2024-02-01") {
    expect(r.due == "2024-02-02", "Record check at line \(#line)")
    expect(r.finish("2024-02-03"), "Record check at line \(#line)")
    expect(!r.finish("2024-02-03"), "Record check at line \(#line)")
    expect(!r.finish("2024-01-01"), "Record check at line \(#line)")
    expect(r.due == "2024-02-05", "Record check at line \(#line)")
    b.records.append(r)
    b.draft = f
    let saved = try Book.read(b.encoded())
    expect(saved.records.first?.product == f.product, "Record check at line \(#line)")
    expect(saved.history.count == 2, "Record check at line \(#line)")
    expect(saved.form.interval == "2", "Record check at line \(#line)")
    expect(saved.pending.first?.id == r.id, "Record check at line \(#line)")
    b.records[0].stopped = true
    expect(b.pending.isEmpty && b.history.count == 2, "Record check at line \(#line)")
} else { preconditionFailure("Missing record") }
let legacy = try Book.read(Data(#"{"pets":[],"records":[]}"#.utf8))
expect(legacy.form.page == "Due", "Record check at line \(#line)")
expect((try? Book.read(Data("bad".utf8))) == nil, "Record check at line \(#line)")
expect((try? Book.read(Data(#"{"pets":[],"records":[],"version":9}"#.utf8))) == nil, "Record check at line \(#line)")
print("All record checks passed")
expect(b.rows.map(\.day) == ["2024-02-03","2024-01-31"],"History is newest first")
expect(Set(b.rows.map(\.id)).count == 2,"Each completion has its own sticker")
expect(b.rows.first?.record.product == f.product,"Product kept verbatim in table")
expect(b.rows.first?.record.pet == "Dog","History retains the pet")
expect(Set(["Flea drops","Worming","Vaccine","Other"].map { Art($0).icon }).count == 4,"Distinct sticker symbols")
