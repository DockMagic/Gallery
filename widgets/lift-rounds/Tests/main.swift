import Foundation

expect(Hotel([]) == nil, "A puzzle needs guests")
expect(Hotel(Array(repeating: Guest(1,2,1),count:7)) == nil, "Refuse seven guests before search")
expect(Hotel([Guest(Int.min,6,1)]) == nil && Hotel([Guest(1,Int.max,1)]) == nil, "Reject bad floor numbers")
expect(Hotel([Guest(4,4,1)]) == nil, "Reject already arrived requests")
expect(Hotel([Guest(1,6,0)]) == nil && Hotel([Guest(1,6,Int.max)]) == nil, "Suitcases must fit alone")
expect(Hotel([Guest(6,1,5)])?.minimum() == 10, "Five floors up empty, five down carrying five cases")
expect(Hotel([Guest(1,6,2),Guest(1,6,3)])?.minimum() == 5, "Two can share one full ride")
expect(Hotel([Guest(1,6,3),Guest(1,6,3)])?.minimum() == 15, "A second trip needs an empty return")
expect(Hotel([Guest(1,5,1),Guest(3,6,4)])?.minimum() == 5, "A stop along the way adds no distance")

// Any solution visits 6 and returns to 1. Seven cases must cross 3->4,
// requiring a second ascent. If that comes after the return to 1, cost
// is at least 13. Otherwise an extra descent is needed, so at least 12.
// The following route attains 12, leaving B on 3 and F on 4 temporarily.
let transfer = Hotel([Guest(1,6,2),Guest(2,4,3),Guest(3,4,2),Guest(4,5,2),Guest(5,4,2),Guest(6,1,2)])
expect(transfer?.minimum() == 12, "True optimum with temporary drop-offs")
if let h = transfer {
    let moves: [(Int,[Int])] = [(1,[0]),(2,[1]),(3,[1]),(4,[3]),(5,[3]),(6,[0,5]),
                                 (5,[4]),(4,[4,5]),(3,[1,2]),(4,[1,2,5]),(1,[5])]
    var s: Stop? = h.initial
    for (f, actions) in moves {
        if s?.floor != f { s = s?.go(f,in:h) }
        for i in actions { s = s?.toggle(i,in:h) }
    }
    expect(s?.done(h) == true && s?.distance == 12, "Play the 12-floor solution with the real controls")
    expect(s?.go(2,in:h) == nil, "Finished round rejects travel")
    let first = h.initial
    expect(first.go(1,in:h) == nil && first.go(Int.max,in:h) == nil, "No travel outside the shaft or to current floor")
    expect(first.toggle(-1,in:h) == nil && first.toggle(Int.max,in:h) == nil, "Bad guest index")
    expect(first.toggle(1,in:h) == nil, "No remote boarding")
    let full = first.toggle(0,in:h)?.go(2,in:h)?.toggle(1,in:h)?.go(3,in:h)
    expect(full?.load(h) == 5 && full?.toggle(2,in:h) == nil, "Cannot board a sixth or seventh suitcase")
    let left = full?.toggle(1,in:h)
    expect(left?.places[1] == 3 && left?.distance == 2, "Set down without charging travel")
    expect(left?.go(6,in:h)?.go(3,in:h)?.toggle(1,in:h)?.load(h) == 5, "Return to collect a guest")
    let arrived = first.toggle(0,in:h)?.go(6,in:h)?.toggle(0,in:h)
    expect(arrived?.toggle(0,in:h) == nil, "Delivered guest stays delivered")
    let huge = Stop(floor:2,places:first.places,distance:Int.max)
    expect(huge.go(3,in:h) == nil, "Distance overflow does not wrap")
}

let d = Hotel(day:20240229)
expect(d == Hotel(day:20240229) && d != Hotel(day:20240301), "A stable daily puzzle changes at month end")
expect(d.guests.map(\.start) == Array(1...6) && Hotel(d.guests) != nil, "One valid guest on each floor")
let clock = ISO8601DateFormatter()
if let z = TimeZone(secondsFromGMT:7*3600), let utc = TimeZone(secondsFromGMT:0),
   let eve = clock.date(from:"2024-02-29T16:59:59Z"),
   let newYear = clock.date(from:"2024-12-31T17:00:00Z") {
    expect(Hotel.day(eve,zone:z) == 20240229, "Local leap day")
    expect(Hotel.day(eve.addingTimeInterval(1),zone:z) == 20240301, "Local midnight")
    expect(Hotel.day(newYear,zone:utc) == 20241231 && Hotel.day(newYear,zone:z) == 20250101, "Time zone and year boundary")
} else { expect(false,"Read ISO examples") }

var store = Archive()
var record = Record(stop:d.initial)
expect((try? store.save(record,hotel:d)) == nil, "No writes before reading")
do {
    let empty = try store.read(nil,hotel:d)
    expect(empty == nil && store.readable, "New day has no fake game")
    if let boarded = record.stop.toggle(0,in:d)?.go(2,in:d) { record.apply(boarded,hotel:d) }
    let saved = try store.save(record,hotel:d)
    var reopened = Archive()
    let result = try reopened.read(saved,hotel:d)
    expect(result == record && result?.previous == d.initial && result?.stop.places.first == 0, "Read back the entire saved game, riders and undo")
    let older = #"{"places":[1,2,3,4,5,6],"floor":1,"distance":0}"#
    let migrated = try reopened.read(older,hotel:d)
    expect(migrated?.stop == d.initial, "Import an old unwrapped stop")
} catch { expect(false,"Save and read valid data") }
for bad in ["", "{}", "{", #"{"version":2,"stop":{"places":[1,2,3,4,5,6],"floor":1,"distance":0}}"#,
            #"{"places":[],"floor":1,"distance":0}"#, #"{"places":[0,0,0,0,0,0],"floor":1,"distance":0}"#,
            #"{"places":[1,2,3,4,5,9],"floor":1,"distance":0}"#, #"{"places":[1,2,3,4,5,6],"floor":1,"distance":-1}"#] {
    _ = try? store.read(bad,hotel:d)
    expect(!store.readable && (try? store.save(record,hotel:d)) == nil, "Protect unreadable saves: " + bad)
}
let trip = Trip(from:1,to:6)
expect(trip.position(0).closed == 0 && trip.position(0.2).closed == 1, "Doors meet before travel")
expect(abs(trip.position(0.8).floor-3.5) < 0.001 && trip.position(0.8).closed == 1, "Car and dial are halfway, doors shut")
expect(trip.position(1.6).floor == 6 && trip.position(1.6).closed == 0, "Doors open on arrival")
expect(Trip(from:3,to:2).duration == 0.8, "A single floor takes eight tenths including doors")
let board = Transfer(index:0,boarding:true,floor:1)
let leave = Transfer(index:2,boarding:false,floor:3)
expect(board.fraction(0) == 0 && board.fraction(0.5) == 1, "Board from list to car")
expect(leave.fraction(0) == 1 && leave.fraction(0.4) == 0, "Set down from car to list")
expect(trip.position(0.1).closed == 0.5 && trip.position(0.1).floor == 1, "Panels slide halfway without moving the car")

let lobby = Hotel(day:20261224)
expect(Hotel.floors.allSatisfy { lobby.initial.waiting(on:$0,in:lobby) == [$0-1] }, "Every starting landing has its own guest")
let onBoard = lobby.initial.toggle(0,in:lobby)
expect(onBoard?.waiting(on:1,in:lobby) == [], "Boarding clears the landing")
let setDown = onBoard?.go(2,in:lobby)?.toggle(0,in:lobby)
expect(setDown?.waiting(on:2,in:lobby) == [0,1], "A transfer joins an occupied landing")
expect(setDown?.waiting(on:2,in:lobby,excluding:0) == [1], "Guest in flight does not appear twice")
expect(setDown?.toggle(0,in:lobby)?.waiting(on:2,in:lobby) == [1], "Collecting one guest leaves the other in place")
let delivered = onBoard?.go(3,in:lobby)?.toggle(0,in:lobby)
expect(delivered?.waiting(on:3,in:lobby) == [2], "Arrivals are no longer waiting")
let crowd = Stop(floor:2,places:[2,2,2,2,2,2],distance:21)
expect(crowd.waiting(on:2,in:lobby).count == 6, "A single landing can show the entire guest list")
expect(Transfer(index:5,boarding:true,floor:6).row == 0 && Transfer(index:0,boarding:false,floor:4).row == 5, "Token flies to fixed rows in reverse order")

var outcome = Round.preview(nil,"Longer route")
expect(outcome.summary == "All home in 16 floors. The best route takes 12.", "Finish compares this run with the exact optimum")
expect(outcome.shorterToday == 14, "A shorter earlier route is credited separately")
outcome.record?.personal = 16
expect(outcome.shorterToday == nil, "No personal best line for a first or tied finish")
expect(outcome.hasDial && outcome.caption == "Done, 16 floors", "Complete tile keeps the needle and the result")
outcome.transfer = Transfer(index:2,boarding:false,floor:1)
expect(!outcome.showingResult && outcome.position.closed == 0, "Last passenger exits through open doors")
let finale = Trip(from:4,to:4,kind:.finish)
expect(finale.position(0).closed == 0 && finale.position(0.1).closed == 0.5 && finale.position(0.2).closed == 1, "Doors slide closed after the last exit")
expect(finale.position(0.1).glow == 0 && finale.position(0.4).glow > 0.99 && finale.position(0.8).glow == 0, "Dial glows briefly after closing")
expect(finale.position(0.4).floor == 4 && finale.position(0.8).closed == 1, "Needle rests and doors stay closed")
let replay = Trip(from:4,to:1,kind:.replay)
expect(replay.position(0).closed == 1 && replay.position(0.4).closed == 1 && replay.position(0.4).floor == 2.5, "Replay travels with doors already shut")
expect(replay.position(replay.duration).floor == 1 && replay.position(replay.duration).closed == 0, "Replay opens on the first floor")
let atHome = Trip(from:1,to:1,kind:.replay)
expect(atHome.position(0).closed == 1 && atHome.position(0.1).closed == 0.5 && atHome.position(0.2).closed == 0, "Replay at Floor 1 opens once without a trip")
