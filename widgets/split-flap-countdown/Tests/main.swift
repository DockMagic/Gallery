import Foundation

let leap = Day(year: 2028, month: 2, day: 29)
expect(leap.valid, "leap day")
expect(!leap.changing(year: 2027).label.contains("29"), "changing years clamps leap day")
expectEqual(leap.changing(year: 2100).day, 28)
expect(!Day(year: 2027,month: 2,day: 29).valid, "non-leap year")
expect(!Day(year: 2027,month: 4,day: 31).valid, "short month")
expect(!Day(year: 2027,month: 13,day: 1).valid, "bad month")
expectEqual(leap.plus(1).label, "01 Mar 2028")
expectEqual(leap.plus(-1).until(leap.plus(1)), 2)
expectEqual(leap.weekday, "Tuesday")
let eve = Day(year: 2026, month: 12, day: 31)
expectEqual(eve.plus(1).label, "01 Jan 2027")
expectEqual(eve.until(eve), 0)
expectEqual(eve.until(eve.plus(-100)), -100)
expectEqual(eve.until(eve.plus(36160)), 36160)
let utc = TimeZone(secondsFromGMT: 0)!
let ny = TimeZone(identifier: "America/New_York")!
let east = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
func local(_ instant: String, _ zone: TimeZone) -> Day {
    Day.local(ISO8601DateFormatter().date(from: instant)!, zone: zone)
}
expectEqual(local("2026-12-31T17:00:00Z",east), eve.plus(1))
expectEqual(local("2026-12-31T16:59:59Z",east), eve)
expectEqual(local("2026-12-31T17:00:00Z",utc), eve)
expectEqual(local("2026-03-08T05:00:00Z",ny).until(local("2026-03-09T04:00:00Z",ny)),1)
expectEqual(local("2026-11-01T04:00:00Z",ny).until(local("2026-11-02T05:00:00Z",ny)),1)

var board = Schedule()
expect(board.nearest(on: eve) == nil, "no example data")
board.begin(on: eve)
expectEqual(board.draft?.date, eve.plus(1))
board.draft?.name = "   "
board.commit()
expect(board.events.isEmpty, "blank refused")
board.draft?.name = "  Launch  "
board.commit()
expectEqual(board.events.first?.name, "Launch")
let first = board.events[0]
for n in [1, -2, 0, -1, 300] {
    board.begin(on: eve)
    board.draft?.name = "Event \(n)"
    board.draft?.date = eve.plus(n)
    board.commit()
}
expect(board.full, "six events")
expectEqual(board.ranked(on: eve).map { $0.remaining(on: eve) }, ["TODAY","1","1","300","PAST","PAST"])
expectEqual(board.nearest(on: eve)?.name, "Event 0")
expectEqual(board.nearest(on: eve.plus(1)), first)
expectEqual(board.nearest(on: eve.plus(2))?.name, "Event 300")
expect(board.nearest(on: eve.plus(301)) == nil, "past events skipped")
board.begin(on: eve)
expect(board.draft == nil, "seventh refused")
board.draft = first
board.draft?.date = leap
board.draft?.name = "Café ✈️"
board.clack = true
expect(board.editing, "edit at capacity")
let json = try! board.encoded()
var restored = try! Schedule.read(json)
expectEqual(restored, board)
restored.commit()
expectEqual(restored.events.count, 6)
expectEqual(restored.events.first?.id, first.id)
expectEqual(restored.events.first?.date, leap)
expectEqual(restored.events.first?.name, "Café ✈️")
restored.draft = restored.events.first
restored.deleteDraftEvent()
expectEqual(restored.events.count, 5)
expect(restored.draft == nil && !restored.full, "delete frees slot")
restored.begin(on: eve)
restored.draft?.name = "New"
expectEqual(try! Schedule.read(restored.encoded()),restored)
expectEqual(try! Schedule.read(nil), Schedule())
func rejects(_ text: String) -> Bool {
    (try? Schedule.read(text)) == nil
}
expect(rejects("not JSON") && rejects("{}"), "malformed data")
var bad = Schedule(events: [first,first])
expect(rejects(try! bad.encoded()), "duplicate IDs")
bad = Schedule(events: board.events + [Departure(name: "Too many", date: leap)])
expect(rejects(try! bad.encoded()), "saved board over capacity")
bad = Schedule(events: [Departure(name: "Bad", date: Day(year: 2001, month: 2, day: 29))])
expect(rejects(try! bad.encoded()), "invalid saved date")
expectEqual(Departure.limited("12345678901234567"), "1234567890123456")
expectEqual(Departure.limited("123456789012345ß"), "123456789012345")
expectEqual(Departure.limited(" A\nB\tC "), " ABC ")
expectEqual(FlapStrip.cells("12", count: 5, centered: false, trailing: true), ["","","","1","2"])
expectEqual(FlapStrip.cells("TODAY", count: 5, centered: false, trailing: true).joined(), "TODAY")
expectEqual(FlapStrip.cells("Long", count: 2, centered: false, trailing: false), ["L","o"])

expectEqual(FlapMotion.progress(0, index: 0, count: 16), 0)
expect(FlapMotion.progress(0.15, index: 0, count: 16) > 0, "first flap swings")
expectEqual(FlapMotion.progress(0.15, index: 5, count: 16), 0)
expect(FlapMotion.progress(0.5, index: 5, count: 16) > FlapMotion.progress(0.5, index: 6, count: 16), "staggered")
expect(FlapMotion.progress(1, index: 15, count: 16) > 0.999, "last flap lands")
expect(FlapMotion.duration(16) < 0.6, "short bounded animation")
expectEqual(FlapMotion.progress(0.5, index: 0, count: 1),0.5)
expectEqual(FlapMotion.progress(-1, index: 0, count: 5),0)
expectEqual(FlapMotion.progress(2, index: 0, count: 5),1)
expectEqual(Departure.limited("Holiday ✈️"),"Holiday ✈️")
expectEqual(eve.changing(month: 2).day,28)
expectEqual(eve.changing(year: 2028,month: 2).day,29)
expectEqual(eve.changing(month: 6).day,30)
expectEqual(eve.changing(year: 2125).label, "31 Dec 2125")
expectEqual(Day(year: 2027,month: 5,day: 8).plus(32671).label, "19 Oct 2116")
