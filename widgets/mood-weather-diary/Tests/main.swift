import Foundation
import AppKit

let utc = DiaryDates(zone: TimeZone(secondsFromGMT: 0)!)
func stamp(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
    utc.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}
let newYear = stamp(2027,1,1)
expectEqual(utc.week(ending: newYear).map(utc.day), [20261226,20261227,20261228,20261229,20261230,20261231,20270101])
expectEqual(utc.day(utc.adding(.month, -1, to: newYear)), 20261201)
expectEqual(utc.label(newYear,"EEEE, MMMM d"),"Friday, January 1")
expectEqual(utc.grid(stamp(2024,2,5)).compactMap{$0}.count,29)
expectEqual(utc.grid(stamp(2025,2,5)).compactMap{$0}.count,28)
expectEqual(utc.grid(stamp(2026,3,15)).count,42)
expectEqual(utc.grid(stamp(2026,3,15))[6], stamp(2026,3,1))
expectEqual(utc.grid(stamp(2026,6,15))[0], stamp(2026,6,1))
let pacific = DiaryDates(zone: TimeZone(identifier: "America/Los_Angeles")!)
expectEqual(pacific.day(newYear),20261231)
expectEqual(pacific.week(ending: stamp(2026,3,10,8)).map(pacific.day),[20260304,20260305,20260306,20260307,20260308,20260309,20260310])
expectEqual(Set(pacific.week(ending: stamp(2026,11,3,9)).map(pacific.day)).count,7)
expectEqual(Reading(.sunny,"",at:newYear,dates:pacific).time,"16:00")
expectEqual(Reading(.sunny,"",at:newYear,dates:utc).time,"00:00")
expectEqual(Reading(.sunny,"",at:stamp(2026,12,31,23,59),dates:utc).time,"23:59")

var diary = Diary()
diary.log(at:newYear,dates:utc)
expect(diary.readings.isEmpty,"No choice cannot create an entry")
diary.setDraft(String(repeating: "🌿", count: 42))
expectEqual(diary.draft.count,32)
func add(_ sky: Sky, _ word: String, _ day: Int) {
    diary.choice = sky
    diary.setDraft(word)
    diary.log(at:stamp(2026,12,day,12),dates:utc)
}
add(.sunny,"  Walk  ",1)
add(.breezy,"walk",1)
add(.rainy,"   Deep   sleep  ",2)
add(.stormy,"\t",2)
add(.rainy,"Work",2)
add(.breezy,"WALK",3)
add(.cloudy,"Quiet",4)
add(.sunny,"coffee",5)
add(.stormy,"snow",5)
expectEqual(diary.readings.last?.sky,.stormy)
expectEqual(diary.readings.count,9)
expectEqual(Set(diary.readings.map(\.id)).count,9)
expectEqual(diary.draft,"")
expect(diary.choice == nil,"Choice clears after saving")
let summary = Patterns(diary.readings)
expectEqual(summary.averages[20261201],1.5)
expectEqual(summary.averages[20261202],-4.0/3.0)
expectEqual(summary.averages[20261205],0)
expect(summary.averages[20261206] == nil,"Missing days have no score")
expectEqual(summary.reasons(month:202612,good:true).map(\.word),["walk"])
expectEqual(summary.reasons(month:202612,good:true).first?.count,2)
expectEqual(summary.reasons(month:202612,good:false).map(\.word),["deep sleep","work"])
expect(summary.reasons(month:202701,good:true).isEmpty,"Month scope")
expectEqual(Sky.nearest(-0.5),.rainy)
expectEqual(Sky.nearest(0.49),.cloudy)
expectEqual(Sky.nearest(1.5),.sunny)
for sky in Sky.allCases { expectEqual(Sky.nearest(Double(sky.score)),sky) }

actor Memory: DiaryStorage {
    var bytes: Data?
    var broken = false
    func fail(_ flag: Bool) { broken = flag }
    func read() async throws -> Data? { bytes }
    func write(_ data: Data) async throws {
        if broken { throw CocoaError(.fileWriteUnknown) }
        await Task.yield()
        bytes = data
    }
}

@MainActor func verifyStorage() async throws {
    let store = Memory()
    let a = Journal(storage: store)
    a.change { $0.choice = .sunny }
    expect(a.diary.choice == nil,"No writes during initial read")
    await a.load()
    expectEqual(a.status,.ready)
    a.change { $0 = diary }
    await Task.yield()
    a.change { $0.choice = .cloudy; $0.setDraft("café") }
    while a.writing { await Task.yield() }
    let b = Journal(storage: store)
    await b.load()
    expectEqual(b.diary, a.diary)
    expectEqual(b.diary.draft,"café")
    await store.fail(true)
    b.change { $0.log(at:newYear,dates:utc) }
    while b.writing { await Task.yield() }
    expectEqual(b.status,.unsaved)
    await store.fail(false)
    await b.retry()
    expectEqual(b.status,.ready)
    await a.load()
    expectEqual(a.diary.readings.last?.reason,"café")
    a.change { $0.readings.removeLast() }
    while a.writing { await Task.yield() }
    await b.load()
    expectEqual(b.diary,diary)
    try await store.write(Data("damaged".utf8))
    await b.load()
    expectEqual(b.status,.unreadable)
    b.change { $0 = Diary() }
    let original = try await store.read()
    expectEqual(original,Data("damaged".utf8))
    try await store.write(try JSONEncoder().encode(Diary()))
    await b.retry()
    expectEqual(b.diary,Diary())
}
try await verifyStorage()
