import Foundation
var book = Book()
expectEqual(book.goal,25)
expectEqual(book.total(0),0)
expectEqual(book.short(0),25)
expect(book.litres(0)==nil,"no area")
expectEqual(amount(" 1,5 "),1.5)
for s in ["","-1","1..2","nan","inf","1e20","1000001",String(repeating:"9",count:5000)] {
    expect(amount(s)==nil,"reject invalid or huge input")
}
expectEqual(amount("1000000"),1000000)
expectEqual(number(19.009),"19.01")
expectEqual(number(20),"20")
let march = day(Date(timeIntervalSince1970:1709251200),zone:TimeZone(secondsFromGMT:0) ?? .current)
expectEqual(stamp(march-1,"yyyy-MM-dd"),"2024-02-29")
expectEqual(day(Date(timeIntervalSince1970:1709251199),zone:TimeZone(secondsFromGMT:0) ?? .current),march-1)
book.entries = [Reading(date:march-7,mm:30),Reading(date:march-6,mm:4),Reading(date:march+1,mm:70)]
expectEqual(book.total(march),4)
book.area = 3
book.inches = true
book.watering = true
book.draft = "0.5"
book.add(today:march)
expectEqual(book.total(march),16.7)
expectEqual(number(book.litres(march) ?? 0),"24.9")
expectEqual(book.short(march+1),0)
book.draft = "-5"
book.add(today:march)
expectEqual(book.entries.count,4)
book.draft = "2"
book.selected = march+1
book.add(today:march)
expectEqual(book.entries.count,4)
do {
    let copy = try Book.read(book.encode())
    expectEqual(copy,book)
    let legacy = try Book.read(#"{"entries":[{"date":1,"mm":8}]}"#)
    expectEqual(legacy.goal,25)
    expectEqual(legacy.total(1),8)
} catch {expect(false,"round trip")}
for bad in ["broken",#"{"entries":[],"target":0}"#,#"{"entries":[],"version":3}"#]{
    expect((try? Book.read(bad))==nil,"protect unreadable storage")
}
let metric = GaugeScale(inches:false,value:0)
expectEqual(metric.capacity,50)
expectEqual(metric.reading(at:13.69/50),14)
expectEqual(metric.reading(at:0.8),40)
expectEqual(metric.reading(at:-1),0)
expectEqual(metric.reading(at:1.1),50)
expectEqual(metric.label(3),"30")
let imperial = GaugeScale(inches:true,value:1.7)
expectEqual(imperial.capacity,2)
expectEqual(imperial.reading(at:0.673),1.35)
expectEqual(imperial.reading(at:0.66),1.3)
expectEqual(imperial.label(3),"1.5")
let expanded = GaugeScale(inches:false,value:80)
expectEqual(expanded.capacity,100)
expectEqual(expanded.reading(at:0.1369),14)
expectEqual(GaugeScale(inches:true,value:2.1).capacity,4)
expectEqual(GaugeScale(inches:true,value:999999).capacity,1000000)
expectEqual(metric.reading(at:.nan),0)
