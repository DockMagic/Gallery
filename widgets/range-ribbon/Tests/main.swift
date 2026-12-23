import Foundation

let mg = UnitChoice.mg
let mmol = UnitChoice.mmol
expect(mg.parse(" 70 ") == 700, "whole mg")
expect(mmol.parse("5.5") == 990, "5.5 mmol/L times 18 equals 99 mg/dL")
expect(mmol.parse(" 10,0 ") == 1800, "decimal comma")
expect(mmol.show(700) == "3.9", "70 divided by 18 rounds to 3.9")
expect(mmol.show(1800) == "10.0", "upper limit is ten")
expect(mg.show(702) == "70.2", "preserve converted decimals")
expect(mg.parse("1") == 10 && mg.parse("9999") == 99990, "numeric bounds")
expect(mg.parse("10000") == nil && mmol.parse("555.6") == nil, "reject larger values")
for bad in ["0","-7","nan","∞","1e8","1,200","99.99","1.2.3"," ",".", "17.", String(repeating:"8",count:500)] {
    expect(mg.parse(bad) == nil, "reject malformed or excessive input")
}
let target = Target()
expect(target.band(700) == .inside && target.band(1800) == .inside, "limits included")
expect(target.band(699) == .below && target.band(1801) == .above, "immediate neighbors excluded")
expect(!Target(low:900,high:900).valid && !Target(low:1200,high:800).valid, "bad order")
expect(Target(low:800,high:1200).band(750) == .below, "custom target")
var utc = Calendar(identifier:.gregorian)
utc.timeZone = TimeZone(secondsFromGMT:0) ?? .current
let end = utc.date(from:DateComponents(year:2024,month:3,day:13,hour:12)) ?? .distantPast
let first = utc.date(from:DateComponents(year:2024,month:2,day:29)) ?? .distantPast
var book = Book()
let empty = Summary(book,now:end,calendar:utc)
expect(empty.items.isEmpty && empty.percent(.inside) == "—" && empty.mean(.bed) == "—","no percentages or averages for an empty log")
book.readings = [
    Reading(ticks:700,time:first,meal:.before),
    Reading(ticks:1800,time:first.addingTimeInterval(3600),meal:.before),
    Reading(ticks:650,time:first.addingTimeInterval(5400),meal:.bed),
    Reading(ticks:2100,time:end,meal:.other),
    Reading(ticks:1500,time:first.addingTimeInterval(-1),meal:.after),
    Reading(ticks:1600,time:end.addingTimeInterval(1),meal:.after)
]
let stats = Summary(book,now:end,calendar:utc)
expect(stats.items.count == 4 && stats.items.last?.time == first,"14 days including leap day midnight, excluding future")
expect(stats.percent(.inside) == "50%" && stats.percent(.below) == "25%" && stats.percent(.above) == "25%","one below, two inside, one above")
expect(stats.mean(.before) == "125" && stats.mean(.after) == "—","(70+180)/2 and a missing tag")
expect(stats.latest == "210 mg/dL","latest by timestamp")
expect(book.readings[2].hour(utc) == 1.5,"01:30 plotted at 1.5")
book.readings.removeLast(3)
expect(Summary(book,now:end,calendar:utc).percent(.inside) == "67%","round two thirds")
book.draft.field.text = "111"
expect(book.changeUnit(.mmol) && book.draft.field.text == "6.2","convert draft")
expect(book.changeUnit(.mg) && book.draft.field.text == "111","round trip without drift")
book.draft.time = end.addingTimeInterval(60)
expect(book.record(now:end) == nil && book.readings.count == 3,"reject future record")
book.draft.time = end
let added = book.record(now:end)
expect(added != nil && book.readings.count == 4,"insert")
book.draft.editing = added
book.draft.field.text = "181"
book.draft.meal = .bed
expect(book.record(now:end) == added && book.readings.count == 4 && book.readings.last?.ticks == 1810, "edit in place")
if let added { book.remove(added) }
expect(book.readings.count == 3 && book.readings.allSatisfy { $0.id != added },"delete")
book.target = Target(low:800,high:1500)
book.draft.field.text = "109"
var saved: Data?
var writes = 0
var disk = Archive(read:{ saved }, write:{ saved = $0; writes += 1 })
do { try await disk.save(book) } catch {}
expect(writes == 0,"no writes before reading")
do {
    let initial = try await disk.load()
    expect(initial == Book(),"first launch")
    try await disk.save(book)
    expect(writes == 1 && saved != nil,"saved to backing store")
    var reopened = Archive(read:{ saved },write:{ _ in writes += 1 })
    let loaded = try await reopened.load()
    expect(loaded == book,"read back all readings, dates, ids, target and draft")
    saved = Data(#"{"version":1,"readings":[]}"#.utf8)
    let upgraded = try await reopened.load()
    expect(upgraded == Book(),"legacy log gets missing defaults")
    for bad in ["{", #"{"version":99,"readings":[]}"#, #"{"target":{"low":900,"high":10},"readings":[]}"#] {
        saved = Data(bad.utf8)
        do { _ = try await reopened.load() } catch {}
        do { try await reopened.save(book) } catch {}
        expect(!reopened.ready && writes == 1,"failed read locks writing")
    }
} catch { expect(false,"archive round trip") }
var failing = Archive(read:{ throw Book.Fault.invalid }, write:{ _ in writes += 1 })
do { _ = try await failing.load() } catch {}
do { try await failing.save(book) } catch {}
expect(writes == 1 && !failing.ready,"storage read failure never triggers overwriting")
var full = Archive(read:{ saved = nil; return nil },write:{ _ in throw Book.Fault.full })
var reported = false
do { _ = try await full.load(); try await full.save(book) } catch { reported = true }
expect(reported && full.ready,"write failure propagates and permits retry")
var local = Calendar(identifier:.gregorian)
local.timeZone = TimeZone(identifier:"America/New_York") ?? .current
let lastDay = local.date(from:DateComponents(year:2024,month:3,day:23,hour:23,minute:59)) ?? .distantPast
let spring = local.date(from:DateComponents(year:2024,month:3,day:10)) ?? .distantPast
var clockBook = Book()
clockBook.readings = [Reading(ticks:790,time:spring,meal:.other), Reading(ticks:860,time:spring.addingTimeInterval(-1),meal:.other)]
expect(Summary(clockBook,now:lastDay,calendar:local).items.count == 1,"daylight saving change still uses local days")
expect(Summary(clockBook,now:lastDay.addingTimeInterval(60),calendar:local).items.isEmpty,"midnight expires oldest local day")
var badDraft = Book()
badDraft.draft.field.text = "9.8.7"
expect(!badDraft.changeUnit(.mmol) && badDraft.draft.field.text == "9.8.7" && badDraft.unit == .mg,"malformed draft preserved without relabeling")
let sampleID = UUID()
badDraft.readings = [Reading(id:sampleID,ticks:980,time:end,meal:.other), Reading(id:sampleID,ticks:1900,time:first,meal:.after)]
expect(!badDraft.valid,"duplicate saved identifiers rejected")
let typical = ScatterLabels(upper:29,lower:89,top:9,bottom:93)
expect(typical.showMaximum && !typical.showMinimum, "keep a distant maximum and omit the minimum near the lower target")
let atLimits = ScatterLabels(upper:9,lower:93,top:9,bottom:93)
expect(!atLimits.showMinimum && !atLimits.showMaximum, "do not duplicate target labels at the extremes")
let compressed = ScatterLabels(upper:70,lower:73,top:9,bottom:93)
expect(compressed.oppositeSides && compressed.showMaximum && compressed.showMinimum, "close target labels use opposite margins")
