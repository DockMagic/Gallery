import Foundation
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? cal.timeZone
let start = Date(timeIntervalSince1970:1709251190) // Feb 29, 2024, 23:59:50 UTC
let later = start.addingTimeInterval(20)
var book = Journal()
expect(book.days(start,cal) == nil,"Empty day count")
expect(book.months(cal).isEmpty,"Empty groups")
expectEqual(book.report,"")
book.end(later)
expect(book.entries.isEmpty,"Stop without start")
book.begin(start)
book.begin(later)
expectEqual(book.active,start)
do {
    let resumed = try Journal.read(book.encoded())
    expectEqual(resumed.active,start)
    book = resumed
} catch { expect(false,"Restore running session") }
book.end(start.addingTimeInterval(-1))
expect(book.active != nil,"Reject negative interval")
book.end(later)
expectEqual(book.entries.first?.duration,20)
expectEqual(book.days(later,cal),1)
expectEqual(book.days(start,cal),0)
book.begin(later)
book.end(later,measured:48.9)
book.begin(later.addingTimeInterval(80))
book.end(later.addingTimeInterval(90))
let months = book.months(cal)
expectEqual(months.count,2)
expectEqual(months.first?.entries.count,2)
expectEqual(months.first?.longest,48.9)
expectEqual(months.last?.longest,20)
expectEqual(elapsedText(59.99),"00:59")
expectEqual(elapsedText(3601),"1:00:01")
expectEqual(elapsedText(86401),"1d 00:00:01")
expectEqual(elapsedText(.infinity),"Unknown")
expectEqual(elapsedText(.greatestFiniteMagnitude),"10,000+ days")
expectEqual(elapsedText(-1),"Unknown")
if !book.entries.isEmpty {
    book.entries[0].notes = "Two lines\n“quoted” 🌊" + String(repeating:"x",count:12000)
    book.entries[0].place = "Garden"
    book.entries[0].trigger = "Unknown"
    do {
        let saved = try Journal.read(book.encoded())
        expectEqual(saved.report,book.report)
        expectEqual(saved.editing,book.editing)
        expect(saved.report.contains("Garden") && saved.report.contains("Unknown"),"Export all fields")
    } catch { expect(false,"Journal round trip") }
    book.entries[0].notes = String(repeating:"a",count:4900001)
    expect((try? book.encoded()) == nil,"Detect storage limit before replacing saved data")
}
for invalid in ["{", "{}", "[{\"start\":1,\"duration\":-1}]", "[{\"start\":1e100,\"duration\":1}]", "{\"version\":2,\"entries\":[]}"] {
    expect((try? Journal.read(Data(invalid.utf8))) == nil,"Reject invalid or newer archive")
}
let legacy = try? Journal.read(Data("[{\"start\":0,\"duration\":75,\"notes\":\"Old\"}]".utf8))
expectEqual(legacy?.entries.first?.place,"")
expectEqual(legacy?.entries.first?.notes,"Old")

var logbook = Journal()
logbook.begin(later)
logbook.end(later,measured:5)
logbook.begin(later.addingTimeInterval(60))
logbook.end(later,measured:92)
if let target = logbook.editing, let other = logbook.entries.last?.id {
    logbook.entries[0].notes = "Accidental start"
    expect(!logbook.deleteEditing(other),"Ignore stale confirmation")
    expectEqual(logbook.entries.count,2)
    expect(logbook.deleteEditing(target),"Remove selected entry")
    expect(logbook.editing == nil,"Close deleted editor")
    expect(!logbook.report.contains("Accidental start"),"Deleted notes excluded from export")
    expectEqual(logbook.months(cal).first?.longest,5)
    expectEqual(logbook.months(cal).first?.entries.count,1)
    let reopened = try? Journal.read(logbook.encoded())
    expectEqual(reopened?.entries.first?.id,other)
    logbook.editing = other
    expect(logbook.deleteEditing(other),"Delete final entry")
    expect(logbook.days(later,cal) == nil && logbook.report.isEmpty,"Empty after deletion")
}
expectEqual(minuteReading(59.99),"00")
expectEqual(minuteReading(60),"01")
expectEqual(minuteReading(3599),"59")
expectEqual(minuteReading(3600),"00")
expectEqual(minuteReading(.nan),"—")
let glide = HandReturn(elapsed:110)
expectEqual(glide.position(after:0),-10)
expectEqual(glide.position(after:0.3),-1.25)
expectEqual(glide.position(after:0.6),0)
expectEqual(HandReturn(elapsed:72).position(after:0),12)
