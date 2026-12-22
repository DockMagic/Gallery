import Foundation
let day = 20261223
let instant = Date(timeIntervalSince1970: 1709251200)
expectEqual(Journal.day(instant, zone: TimeZone(secondsFromGMT: -3600)!), 20240229)
expectEqual(Journal.day(instant, zone: TimeZone(secondsFromGMT: 25200)!), 20240301)
let newYear = Date(timeIntervalSince1970: 1735689600)
expectEqual(Journal.day(newYear, zone: TimeZone(secondsFromGMT: -28800)!), 20241231)
expectEqual(Journal.day(newYear, zone: TimeZone(secondsFromGMT: 0)!), 20250101)
var record = Journal(regular: Round(seed: 99))
expectEqual(record.percentage, 0)
expect(record.undo() == nil, "empty undo")
expect((try? Journal.read("broken")) == nil, "bad JSON")
record.regular.moves = [6]
expect((try? Journal.read(record.encoded())) == nil, "bad history")
record.regular.moves = []
record.onDaily = true
expect((try? Journal.read(record.encoded())) == nil, "missing daily")
record.onDaily = false
var rules = Board(columns: [[5,4,3,2,1,0],[10,13,16],[],[],[],[]])
expect(rules.apply(-1) == nil && rules.apply(13) == nil && rules.apply(3) == nil, "bad moves")
for _ in 0..<3 { expect(rules.apply(0) != nil && rules.apply(1) != nil, "opposite directions") }
expect(!rules.up(0) && rules.up(1) && rules.last(0) == nil, "first flip")
expect(rules.apply(0) != nil && rules.apply(0) == nil, "strictly descending")
expect(rules.apply(7) != nil && rules.apply(7) == nil && rules.stuck, "one spare, no exits")
for seed in 0..<250 {
    let d = Deal(seed: UInt64(seed))
    expectEqual(d.columns.flatMap { $0 }.sorted(), Array(0..<36))
    expect(d.columns.allSatisfy { $0.count == 6 }, "balanced")
    var j = Journal(regular: Round(seed: UInt64(seed)))
    var b = j.regular.replay()!
    let initial = b
    let first = d.solution[0]
    expect(j.push(first + 7, board: &b, day: day), "store")
    expect(!j.push(7, board: &b, day: day), "occupied")
    let saved = try! Journal.read(j.encoded())
    expect(saved == j && saved.current.replay() == b, "saved jar")
    expect(j.push(6, board: &b, day: day), "release")
    _ = j.undo()
    b = j.undo()!
    expect(b == initial, "undo jar")
    for step in d.solution { expect(j.push(step, board: &b, day: day), "solution") }
    expect(b.won && j.wins == 1 && j.played == 1 && j.tally[day] == 4, "win")
    b = j.undo()!
    expect(!b.won && j.push(d.solution.last!, board: &b, day: day+1), "redo")
    expect(j.wins == 1 && j.tally[day+1] == nil, "no double counting")
}
record.today(day)
var b = record.current.replay()!
let path = Deal(seed: UInt64(day)).solution
_ = record.push(path[0], board: &b, day: day)
record.newDeal()
record.today(day)
expect(record.current.replay() == b, "daily resumed")
for s in path.dropFirst() { _ = record.push(s, board: &b, day: day) }
expect(record.dailyWins == 1 && record.percentage == 100, "daily win")
let stored = try! Journal.read(record.encoded())
expect(stored == record && stored.current.replay()!.won, "restore win")
record.today(day+1)
expect(record.current.moves.isEmpty && record.current.replay()!.columns != b.columns, "new day")
record.played = 6
expectEqual(record.percentage, 17)
print("250 complete deals, rules, dates, storage and statistics passed")

for w in [600.0, 668.0, 720.0] {
    for h in [548.0,610.0,692.0] {
        let table = Table(size:CGSize(width:w,height:h))
        expect(table.step >= 24 && table.jar.maxX < w-18, "header and right inset")
        var board = Journal(regular:Round(seed:11)).current.replay()!
        for s in 0..<6 {
            let id = board.columns[s].last!
            let p = table.center(id,board)
            expect(abs(p.y + table.height/2 - table.bottom) < 0.001, "last card clears caption")
            for i in 0..<4 {
                let result = table.target(table.lamp(i).center,id,board)
                expect(result == (i == id/9 ? i : nil), "only the matching lamp")
            }
            expect(table.target(table.jar.center,id,board) == 7, "jar target")
            expect(table.target(p,id,board) == nil, "dropping back on pile")
        }
        let first = board.apply(7)!
        expect(table.center(first,board) == table.jar.center, "jar location")
    }
}
let loadingJournal = Journal(regular:Round(seed:UInt64.max))
expect(try! Journal.read(loadingJournal.encoded()) == loadingJournal, "full width seed round-trip")
var resumed = stored
_ = resumed.undo()
let reopened = try! Journal.read(resumed.encoded())
expect(reopened.current.moves.count == 35 && reopened.current.credited, "undo win persists")
var nextBoard = resumed.current.replay()!
expect(resumed.push(path.last!,board:&nextBoard,day:day+1) && resumed.dailyWins == 1, "daily win remains unique")
var wrong = loadingJournal
wrong.played = -1
expect((try? Journal.read(wrong.encoded())) == nil, "invalid statistics")
