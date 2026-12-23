import Foundation

let empty = Mobile()
expect(!empty.solved && empty.balancedCount == 0,"No credit for unloaded rods")
expect(!Mobile(places:[]).valid,"Missing pieces are invalid")
expect(!Mobile(level:Int.max).valid && !Mobile(level:Int.min).valid,"Reject extreme levels")
expect(!Mobile(places:[0,0,2]).valid,"Two objects cannot occupy one hook")
expect(!Mobile(places:[0,2,Int.max]).solved,"Extreme hook rejected")
var game = ProgressBook()
game.place(Int.max,2)
game.place(1,Int.min)
game.place(0,1)
expect(game.board == empty,"Ignore invalid moves and hooks supporting a child")
expect(empty.puzzle.weights == [1,3,4],"First shelf has one, three and four")
game.place(0,14)
game.place(1,11)
expect(game.board.balancedCount == 1 && game.board.loads[0].moment == -12,"3 × 1 = 1 × 3. Four units at left three give −12")
game.place(2,5)
expect(game.board.loads[0].moment == -4 && game.board.angles[0] < 0,"4 × 2 falls four short of 4 × 3")
game.place(2,6)
expect(game.board.solved && game.last == game.board,"4 × 3 balances the four-unit branch")
game.advance()
expect(game.board.level == 2 && game.last?.level == 1,"Next board keeps last solution")
game.place(1,0)
game.place(2,1)
game.place(1,1)
expect(game.board.places == [-1,1,0],"Drop on occupied hook swaps")
game.place(2,-1)
expect(game.board.places == [-1,1,-1],"Shelf removes one shape")
let raw = game.encoded()
expect(raw != nil && ProgressBook.read(raw) == game,"Save and restore both boards")
expect(ProgressBook.read(nil) == ProgressBook(),"First run starts blank")
expect(ProgressBook.read("broken") == nil,"Damaged save is not an empty game")
expect(ProgressBook.read(#"{"level":1,"places":[0,1,2,3]}"#)?.last?.solved == true,"Migrate old single board")
let old = ProgressBook.read(#"{"version":1,"board":{"level":1,"places":[0,-1,2,-1]},"last":{"level":1,"places":[0,1,2,3]}}"#)
expect(old?.board.places == [11,-1,19,-1] && old?.last?.solved == true,"Preserve old partial and solved boards")
expect(ProgressBook.read(#"{"version":9,"board":{"level":1,"places":[0,1,2,3]}}"#) == nil,"Preserve unknown versions")
expect(ProgressBook(last:empty).encoded() == nil,"Refuse an unsolved exhibit")
var calendar = Calendar(identifier:.gregorian)
calendar.timeZone = TimeZone(secondsFromGMT:0) ?? calendar.timeZone
let midnight = calendar.date(from:DateComponents(year:2024,month:3,day:1)) ?? Date.distantPast
let dates = [midnight.addingTimeInterval(-1),midnight]
expect(dates.map { calendar.component(.day,from:$0) } == [29,1] && dates.allSatisfy { _ in ProgressBook.read(raw) == game },"Progress has no calendar expiry across leap-day midnight")

func endSolution(_ level:Int,_ free:[Int],_ chosen:[Int],_ count:Int) -> Bool {
    if chosen.count == count { return Mobile(level:level,places:chosen).solved }
    return free.contains { h in endSolution(level,free.filter { $0 != h },chosen+[h],count) }
}
expect(Puzzle.designs.count == 16,"Sixteen designs")
for level in 1...Puzzle.designs.count {
    var m = Mobile(level:level)
    let p = m.puzzle
    let n = 3+(level-1)/4
    expect(!m.solved && p.weights.count == n && Set(p.weights).count == n && p.weights.allSatisfy { (1...9).contains($0) },"Distinct pieces at level \(level)")
    expect(p.rods == (n == 3 ? 2 : n == 6 ? 4 : 3),"Progressive rods at level \(level)")
    for (id,h) in p.solution.enumerated() { m.move(id,to:h) }
    expect(m.solved && m.balancedCount == p.rods,"Play the generated solution for level \(level)")
    let ends = p.available.filter { $0%8 == 0 || $0%8 == 7 }
    expect(!endSolution(level,ends,[],n),"No end-only solution at level \(level)")
    expect(p.solution.contains { !ends.contains($0) } && p.solution.enumerated().allSatisfy { id,h in
        var changed = m
        guard let other = p.available.first(where:{ $0/8 == h/8 && !m.places.contains($0) }) else { return false }
        changed.move(id,to:other)
        return !changed.solved
    },"Changing distance breaks balance at level \(level)")
    let r = Rig(m,m.angles)
    expect(r.hooks.count == p.rods*8 && p.available.allSatisfy { r.target(r.hooks[$0].shift(5,15)) == $0 },"All free hooks can be targeted at level \(level)")
    expect(r.widths.allSatisfy { $0 >= 64 && $0 <= 84 },"Full-size solution at level \(level)")
    expect(m.loads[0].mass == p.weights.reduce(0,+),"Nested weights counted exactly once at level \(level)")
}
let final = Mobile(level:16,places:Puzzle.make(16).solution)
expect(final.loads.map { $0.mass } == [33,15,9,10],"Nested 8+2 supports a 5, then 15 × 3 = 9 × 3 + 9 × 2")
