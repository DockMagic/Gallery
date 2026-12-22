import Foundation
let utc = Day.utc.timeZone
func day(_ iso:String, _ zone:TimeZone = Day.utc.timeZone) -> Day {
    Day(ISO8601DateFormatter().date(from:iso)!,zone:zone)
}
let first = day("2024-02-28T23:59:59Z")
let last = day("2024-03-01T00:00:00Z")
var book = try! Book.parse(nil)
expect(book.current == nil,"empty")
book.draft = "   "
book.add(first)
expect(book.signs.isEmpty,"reject blank")
book.draft = "  Cactus 🌵  "
book.draftDay = first
book.add(last)
expectEqual(book.current!.label,"Cactus 🌵")
expectEqual(book.current!.record(last),2)
expectEqual(book.current!.count(day("2024-02-29T00:00:00Z")),1)
book.signs[0].reset(last)
book.signs[0].reset(last)
expectEqual(book.current!.count(last),0)
expectEqual(book.current!.count(first),0)
expectEqual(book.current!.history.map(\.days),[2,0])
expectEqual(book.current!.record(last),2)
book.draft = String(repeating:"x",count:50)
book.draftDay = last
book.add(first)
expectEqual(book.current!.start,first)
expectEqual(book.current!.label.count,24)
book.draft = "unfinished"
let decoded = try! Book.parse(book.encoded())
expectEqual(decoded.selected,1)
expectEqual(decoded.draft,"unfinished")
expectEqual(decoded.signs[0].history.count,2)
expectEqual(decoded.signs[0].id,book.signs[0].id)
expect(decoded.current!.history.isEmpty,"independent histories")
expect((try? Book.parse("{bad")) == nil,"invalid data")
let ny = TimeZone(identifier:"America/New_York")!
expectEqual(day("2024-03-11T04:00:00Z",ny).number-day("2024-03-10T05:00:00Z",ny).number,1)
expectEqual(day("2024-11-04T05:00:00Z",ny).number-day("2024-11-03T04:00:00Z",ny).number,1)
expectEqual(day("2024-12-31T17:00:00Z",TimeZone(identifier:"Asia/Ho_Chi_Minh")!).title,"Jan 1, 2025")
