import SwiftUI
import Foundation
import PDFKit

let date = Dates.demo
expectEqual(Dates.key(date),"2026-05-14")
expectEqual(Dates.label(date,"EEEE"),"Thursday")
expectEqual(Dates.time(0),"12 AM")
expectEqual(Dates.time(12),"12 PM")
expectEqual(Dates.time(23),"11 PM")
expect(Dates.date("2025-02-29") == nil,"invalid date")
expect(Dates.date("23/12/2026") == nil,"wrong format")
expectEqual(Dates.key(Dates.add(Dates.date("2024-02-28")!,1)),"2024-02-29")
let week = Dates.week(Dates.date("2023-01-01")!)
expectEqual(week.map { Dates.key($0) },["2022-12-26","2022-12-27","2022-12-28","2022-12-29","2022-12-30","2022-12-31","2023-01-01"])
let month = Dates.month(Dates.date("2026-03-31")!)
expectEqual(month.count,42)
expectEqual(Dates.key(month[0]),"2026-02-23")
expectEqual(Dates.key(month[41]),"2026-04-05")
var book = Book.sample
expectEqual(book.next(date)?.1,"Design review")
expectEqual(book.next(Dates.calendar.date(bySettingHour:14,minute:50,second:0,of:date)!)?.1,"Design review")
expectEqual(book.next(Dates.calendar.date(bySettingHour:15,minute:0,second:0,of:date)!)?.0,"4 PM")
expect(Book().next(date) == nil,"empty schedule")
let tomorrow = Dates.add(date,1)
let event = book[date].events[2]
expect(!book.move(event.id,from:date,to:date),"same day")
expect(!book.move(UUID(),from:date,to:tomorrow),"unknown entry")
expect(book.move(event.id,from:date,to:tomorrow),"drag move")
expectEqual(book[tomorrow].events.last,event)
expect(!book[date].events.contains(event),"removed source")
book[tomorrow].priorities = [Entry(text:"One"),Entry(text:"Two"),Entry(text:"Three")]
book[tomorrow].events.append(Entry(text:"Also at four",hour:16))
let total = book[date].items.count + book[tomorrow].items.count
expectEqual(book.carry(date),4)
expectEqual(book.carry(date),0)
expectEqual(book[tomorrow].events.filter { $0.hour == 16 }.count,2)
expectEqual(book[tomorrow].events.filter { $0.hour == -1 }.count,2)
expectEqual(book[date].items.count,3)
expectEqual(book[date].items.count + book[tomorrow].items.count,total)
expectEqual(book.search("   ").count,0)
expectEqual(book.search("STUDIO").count,3)
expectEqual(book.search("india ink").count,1)
expectEqual(book.search("2026-05-14").count,4)
book[date].notes = "Café\n台北 🗓"
expectEqual(book.search("cafe").count,1)
do {
    let saved = try book.encoded()
    let restored = try Book.decode(saved)
    expectEqual(restored[date].notes,book[date].notes)
    expectEqual(restored[tomorrow].items,book[tomorrow].items)
    expectEqual(restored.lists[0].items,book.lists[0].items)
    expect((try? Book.decode(Data("{}".utf8))) == nil,"invalid data")
    let report = restored.report(date)
    expect(report.contains("Café\n台北 🗓"),"UTF8")
    expect(!report.contains("Gallery opening"),"only selected week")
    expect(report.contains("[x] Priority 1"),"completed flag")
    expect(report.contains("Sunday brunch"),"last day")
    let pdf = try restored.pdf(date)
    let doc = PDFDocument(data:pdf)
    expect(doc?.string?.contains("Design review") == true,"PDF content")
    book[date].notes = String(repeating:"Long note for pagination\n", count:170)+"Final line"
    let long = PDFDocument(data:try book.pdf(date))
    expect((long?.pageCount ?? 0)>3,"multipage")
    expect(long?.string?.contains("Final line") == true,"no truncation")
} catch { expect(false,"encoding or PDF failed") }
var archive = Book()
for i in 0..<1000 { archive[Dates.add(date,i)].notes = "Journal entry \(i)" }
expectEqual(archive.search("Journal entry").count,1000)
expectEqual(archive.search("entry 999").count,1)
let lastDay = Dates.date("2026-12-31")!
archive[lastDay].events = [Entry(text:"Late plan",hour:23)]
expectEqual(archive.carry(lastDay),1)
expectEqual(archive[Dates.date("2027-01-01")!].events.first?.text,"Late plan")
expectEqual(archive.next(lastDay)?.0,"Jan 1 · 11 PM")
let size = CGSize(width:327,height:529)
for side in [true,false] {
    let hinge = CGPoint(x:side ? 327 : 0,y:200)
    let corner = CGPoint(x:side ? 0 : 327,y:0)
    for fraction in [0.0,0.35,0.75,1] {
        let effect = TurnSheet(left:side,amount:fraction).effectValue(size:size)
        let pinned = hinge.applying(effect)
        let lifted = corner.applying(effect)
        expect(abs(pinned.x-hinge.x) < 0.01 && abs(pinned.y-hinge.y)<0.01,"spine fixed")
        expect(lifted.x >= 0 && lifted.x <= 327 && lifted.y >= -10,"turn stays in binder")
        expect(abs(lifted.x-hinge.x) <= 327*cos(fraction * .pi / 2)+0.4,"sheet turns edge-on")
    }
}
