import Foundation

// Independent solver. For each column, index legal next digits by the prefix
// already filled by previous rows. Stop at the second solution.
func countSolutions(_ game: GardenGame, permutations: [[Int]]) -> Int {
    let n = game.n, clues = game.clues
    func scan(_ a: [Int]) -> Int {
        var count = 0
        for i in a.indices where a[..<i].allSatisfy({ $0 < a[i] }) { count += 1 }
        return count
    }
    func candidates(_ a: Int, _ b: Int) -> [[Int]] {
        permutations.filter { scan($0) == a && scan($0.reversed()) == b }
    }
    var rows = [[[Int]]]()
    var columns = [[Int:Int]]()
    for i in 0..<n {
        rows.append(candidates(clues[3*n+i],clues[n+i]))
        var options = [Int:Int]()
        for column in candidates(clues[i],clues[2*n+i]) {
            var prefix = 0
            for d in column {
                options[prefix,default:0] |= (1 << d)
                prefix = prefix * 10 + d
            }
        }
        columns.append(options)
    }
    func visit(_ level: Int, _ prefixes: [Int]) -> Int {
        if level == n { return 1 }
        let masks = (0..<n).map { columns[$0][prefixes[$0]] ?? 0 }
        var total = 0
        outer: for row in rows[level] {
            for i in 0..<n where masks[i] & (1 << row[i]) == 0 { continue outer }
            total += visit(level+1, (0..<n).map { prefixes[$0]*10 + row[$0] })
            if total > 1 { break }
        }
        return total
    }
    return visit(0,Array(repeating:0,count:n))
}
func permutations(_ digits: [Int]) -> [[Int]] {
    if digits.isEmpty { return [[]] }
    return digits.flatMap { d in permutations(digits.filter { $0 != d }).map { [d]+$0 } }
}
for n in 4...6 {
    let bank = GardenBank.boards[n-4]
    let digits = Array(1...n)
    let perms = permutations(digits)
    for seed in bank.indices {
        let game = GardenGame(n, seed: seed)
        expectEqual(countSolutions(game, permutations: perms),1)
        for t in 0..<8 {
            let test = GardenGame(n, seed: seed+t*bank.count)
            let answer = test.answer
            for c in 0..<(4*n) {
                expectEqual(test.line(c).map { answer[$0] }.sorted(),digits)
            }
        }
    }
    print("Verified \(bank.count) unique \(n)×\(n) puzzles and their symmetries")
    var game = GardenGame(n, seed: 1)
    game.play(-1,.grow)
    game.play(n*n,.grow)
    game.play(0,.pencil(n+1))
    expect(!game.canUndo,"out of bounds")
    for i in 1...n {
        game.play(0,.grow)
        game.play(0,.pencil(1))
        expectEqual(game.beds[0],i)
    }
    game.play(0,.grow)
    expectEqual(game.planted,0)
    for d in digits { game.play(0,.pencil(d)) }
    expectEqual(game.beds[0],1-(1<<n))
    game.play(0,.pencil(1))
    game.play(0,.grow)
    game.undo()
    expectEqual(game.beds[0],2-(1<<n))
    game.play(0,.erase)
    let solution = game.answer
    for i in solution.indices { for _ in 0..<solution[i] { game.play(i,.grow) } }
    expect(game.solved,"completed")
    game.play(1,.grow)
    expect(!game.solved,"incomplete or mistaken")
    game.undo()
    expect(game.solved,"undo")
}
var game = GardenGame(4,seed:0)
expectEqual(game.line(4),[3,2,1,0])
expectEqual(game.line(10),[14,10,6,2])
expectEqual(game.visible(12,in:[-2,2,2,3]),[1,3])
expectEqual(game.visible(4,in:[4,2,3,1]),[3,2,0])
let utc = TimeZone(secondsFromGMT:0)!
let west = TimeZone(identifier:"America/Los_Angeles")!
let date = ISO8601DateFormatter().date(from:"2024-03-01T00:00:00Z")!
let today = GardenBook.localDay(date,zone:utc)
expectEqual(today, GardenBook.localDay(date.addingTimeInterval(-1),zone:utc)+1)
expectEqual(today, GardenBook.localDay(date,zone:west)+1)
let spring = ISO8601DateFormatter().date(from:"2024-03-10T08:00:00Z")!
expectEqual(GardenBook.localDay(spring,zone:west)+1,GardenBook.localDay(spring.addingTimeInterval(23*3600),zone:west))
var book = GardenBook(day:today)
book.size = 6
book.current.play(2,.pencil(5))
book.current.play(3,.grow)
book.daily = true
let daily = book.current
book.current.play(1,.grow)
let encoded = try book.encode()
var saved = try GardenBook.restore(encoded)
expectEqual(saved.current,book.current)
saved.current.undo()
expectEqual(saved.current,daily)
saved.fresh()
expectEqual(saved.current,daily)
saved.rollover(today+1)
expect(saved.current.answer != daily.answer,"new daily")
expectEqual(saved.current,GardenBook.dailyGame(6,day:today+1))
saved.daily = false
expectEqual(saved.current.beds[2],-16)
saved.current.undo()
expectEqual(saved.current.planted,0)
saved.fresh()
expect(!saved.current.canUndo,"new practice puzzle")
for bad in ["", "{}",encoded.replacingOccurrences(of:"\"size\":6",with:"\"size\":0"),encoded.replacingOccurrences(of:"-16",with:"-99")] {
    expect((try? GardenBook.restore(bad)) == nil,"invalid save")
}
for n in 4...6 {
    for mode in [true,false] {
        saved.size = n
        saved.daily = mode
        for _ in 0..<550 { saved.current.play(n*n-1,.grow) }
    }
}
let full = try saved.encode()
expect(full.utf8.count < 512*1024,"storage limit")
print("Full history uses \(full.utf8.count) bytes")

// Check the actual projection at the four resize extremes and the default.
for width in [576,650,720] {
    for height in [576,640,700] {
        for n in 4...6 {
            let map = PlotMap(CGSize(width:width-40,height:height-147),n)
            var garden = GardenGame(n,seed:0)
            let rect = CGRect(origin:.zero,size:map.size)
            for clue in 0..<(4*n) {
                let q = map.clue(clue)
                expectEqual(map.hit(q,game:garden),-1-clue)
                expect(rect.insetBy(dx:map.radius+23,dy:map.radius+2).contains(q),"inset clue and eye")
                let first = map.bed(garden.line(clue)[0])
                let next = map.bed(garden.line(clue)[1])
                expect(abs((first.x-q.x)*(next.y-first.y) - (first.y-q.y)*(next.x-first.x)) < 0.01,"clue alignment")
            }
            for i in garden.beds.indices {
                expectEqual(map.hit(map.bed(i),game:garden),i)
                for d in 1...n { garden.play(i,.pencil(d)) }
            }
            for i in garden.beds.indices {
                let a = map.noteBox(i,count:n)
                expect(map.noteStep*0.96 >= 10,"readable pencil digits")
                for j in garden.beds.indices where j != i {
                    let b = map.noteBox(j,count:n)
                    expect(!a.intersects(b),"notes must not overlap")
                    let p = map.bed(j)
                    let r = min(12,max(9,map.h*0.34))
                    let badge = CGRect(x:p.x-r,y:p.y-map.rise(Double(n))-r,width:2*r,height:2*r)
                    expect(!a.intersects(badge),"notes clear a tall neighbor")
                }
            }
            for i in garden.beds.indices {
                for _ in 0..<n { garden.play(i,.grow) }
            }
            for i in garden.beds.indices {
                let q = map.bed(i)
                expectEqual(map.hit(q,game:garden),i)
                expectEqual(map.hit(CGPoint(x:q.x,y:q.y-map.rise(Double(n))),game:garden),i)
            }
        }
    }
}
var mid = Growth(GardenGame(4,seed:0)) + Growth(GardenGame.preview("Solved",empty:false))
mid.scale(by:0.5)
expectEqual(mid.values[0],1.5)
