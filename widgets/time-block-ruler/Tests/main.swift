import Foundation
let utc = Scale.calendar(TimeZone(secondsFromGMT: 0)!)
let ny = Scale.calendar(TimeZone(identifier: "America/New_York")!)
let spring = Scale.instant("2026-03-07", 0, cal: ny)!
expectEqual(Scale.key(spring, 1, cal: ny), "2026-03-08")
expectEqual(Scale.instant("2026-03-08", 0, cal: ny)!.timeIntervalSince(spring), 23 * 3600)
expectEqual(Scale.key(Scale.instant("2026-12-31", 64, cal: utc)!, 1, cal: utc), "2027-01-01")
expect(Scale.instant("2026-02-29", 1) == nil, "Invalid leap day")
expect(Scale.instant("2028-02-29", 1) != nil, "Leap year")
expect(Scale.instant("2026-13-01", 1) == nil, "Invalid month")
expect(Scale.instant("2026-x-07", 0) == nil, "Invalid syntax")
expectEqual(Scale.time(0), "06:00")
expectEqual(Scale.time(64), "22:00")
expectEqual(Scale.duration(75), "1h 15m")
expectEqual(Scale.snap(14.5), 15)
expectEqual(Scale.snap(-1), 0)
expectEqual(Scale.snap(70), 64)
let key = "2026-12-31"
let t = Scale.instant(key, 12, cal: utc)!
let a = Block(start: 12, end: 18, name: "   Design 📐  ")
let b = Block(start: 18, end: 21, kind: .pause)
let blocks = [a,b]
expectEqual(a.title, "Design 📐")
expectEqual(b.title, "Break")
expectEqual(Layout.total(blocks), 135)
expectEqual(Layout.total(blocks, .pause), 45)
expectEqual(Layout.total([], .meeting), 0)
expectEqual(Layout.create(10, 16, in: blocks)?.end, 12)
expectEqual(Layout.create(25, 16, in: blocks)?.start, 21)
expectEqual(Layout.create(64, 64, in: blocks)?.length, 1)
expect(Layout.create(16, 18, in: blocks) == nil, "No overlap")
expectEqual(Layout.change(a, .move, by: -50, in: blocks).start, 0)
expectEqual(Layout.change(a, .end, by: 6, in: blocks), a)
expectEqual(Layout.change(b, .start, by: 7, in: blocks).length, 1)
expectEqual(Layout.change(b, .move, by: 90, in: blocks).end, 64)
var book = Book()
book.set(b, on: key)
book.set(a, on: key)
book.set(Block(start: 15,end: 20), on: key)
expectEqual(book.days[key], blocks)
expectEqual(book.face(at: t, cal: utc)?.left, 90)
expectEqual(book.face(at: t.addingTimeInterval(89 * 60), cal: utc)?.left, 1)
expectEqual(book.face(at: t.addingTimeInterval(90 * 60), cal: utc)?.block, b)
expect(book.face(at: t.addingTimeInterval(135 * 60), cal: utc) == nil, "End is exclusive")
let sheet = Sheet(name: "A", blocks: blocks)
book.sheets = [sheet]
book.apply(sheet, to: "2027-01-01")
let next = book.face(at: t.addingTimeInterval(180*60), cal: utc)!
expect(next.tomorrow && next.left == nil && next.block.id != a.id, "Template has independent IDs")
let list = book.reminders(at: t, cal: utc)
expectEqual(list.count, 3)
expectEqual(list.first?.at, t.addingTimeInterval(90*60))
book.scheduled[list[0].id] = list[0]
book.alerts = false
expectEqual(book.reminders(at: t, cal: utc), [])
book.draft = "Morning"
let raw = try! book.encoded()
expectEqual(try! Book.decode(raw), book)
expect((try? Book.decode("{")) == nil, "Corrupt saved text")
book.days[key] = [b,a]
let bad = try! book.encoded()
expect((try? Book.decode(bad)) == nil, "Reject malformed plan")
expectEqual(Layout.draw(from: 6.1, to: 4.1, in: [])?.end, 6)
expectEqual(Layout.draw(from: 8.4, to: 8.8, in: [])?.length, 1)
expectEqual(Layout.draw(from: 3.8, to: 3.8, in: [])?.length, 4)
expectEqual(Layout.draw(from: 28, to: 35, in: [])?.length, 7)
expectEqual(Layout.draw(from: 40, to: 29, in: [])?.start, 29)
expectEqual(Layout.draw(from: 11.8, to: 13, in: blocks)?.start, 11)
expectEqual(Layout.draw(from: 21.1, to: 16, in: blocks)?.end, 22)
expectEqual(Layout.draw(from: 0, to: 64, in: [])?.length, 64)
expectEqual(Layout.draw(from: 63.9, to: 0, in: [])?.length, 64)
expectEqual(Layout.change(a, .move, by: 11, in: blocks).start, 23)
let full = (0..<64).map { Block(start:$0,end:$0+1) }
expectEqual(Layout.total(full),960)
expect(Layout.draw(from:25,to:29,in:full) == nil,"Full day")
var valid = true
for i in 0...64 {
    for j in 0...64 {
        if let block = Layout.draw(from:Double(i),to:Double(j),in:blocks) {
            valid = valid && Layout.valid((blocks+[block]).sorted { $0.start < $1.start })
        }
    }
}
expect(valid,"All pairs of drag endpoints respect bounds and gaps")
var duplicate = Book()
duplicate.days = [key:blocks,"2027-01-01":blocks]
let repeated = try! duplicate.encoded()
expect((try? Book.decode(repeated)) == nil, "Duplicate reminder identifiers")
let vn = Scale.calendar(TimeZone(identifier:"Asia/Ho_Chi_Minh")!)
let last = Scale.instant(key, 64, cal:utc)!
expectEqual(Scale.key(last,cal:vn),"2027-01-01")
expectEqual(Scale.time(Scale.minute(last,cal:utc)/15),"22:00")
let midnight = Scale.instant("2027-01-01",0,cal:vn)!.addingTimeInterval(-6*3600)
var twoDays = Book()
twoDays.apply(sheet, to:key)
twoDays.apply(sheet, to:"2027-01-01")
expect(twoDays.face(at:midnight.addingTimeInterval(-1),cal:vn)?.tomorrow == true,"Tomorrow just before midnight")
expect(twoDays.face(at:midnight,cal:vn)?.tomorrow == false,"Next today just after midnight")
expectEqual(twoDays.reminders(at:midnight,cal:vn).count,2)
var edited = twoDays.days["2027-01-01"]![0]
edited.name = "Revised"
edited.start = 13
twoDays.set(edited,on:"2027-01-01")
let revised = twoDays.reminders(at:midnight,cal:vn)
expectEqual(revised.first?.title, "Revised")
expectEqual(revised.first?.at,midnight.addingTimeInterval(9.25*3600))
expectEqual(twoDays.days[key]?.first?.name,a.name)
twoDays.days["2027-01-01"]?.removeFirst()
expectEqual(twoDays.reminders(at:midnight,cal:vn).count,1)
expectEqual(Scale.duration(960),"16h")
