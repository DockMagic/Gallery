import Foundation

// Search using movement only, independently of the generator's depth calculation.
func path(_ cave: Cave, to goal: Int) -> [Flight]? {
    var visited: Set<Int> = [0]
    var pending: [(Int,[Flight])] = [(0,[])]
    while let (cell, moves) = pending.popLast() {
        if cell == goal { return moves }
        for d in Flight.allCases {
            if let next = cave.step(cell,d), visited.insert(next).inserted {
                pending.append((next, moves+[d]))
            }
        }
    }
    return nil
}

var random = SystemRandomNumberGenerator()
var checked = 0
var distinct = Set<[Int]>()
for level in 1...12 {
    for _ in 0..<16 {
        let cave = Cave.generate(level:level,using:&random)
        distinct.insert(cave.passages)
        guard let route = path(cave,to:cave.exit), cave.valid else { continue }
        var flight = Run(level:level,cave:cave)
        for move in route { _ = flight.act(move,at:0) }
        if flight.outcome == .escaped && flight.chirps == 12 &&
            cave.moths == flight.cave.moths && cave.moths.count >= 2 &&
            flight.score == 12*cave.side*cave.side { checked += 1 }
    }
}
expectEqual(checked,192,"Every generated maze is connected and solvable, with moths off the route")
expect(distinct.count > 180,"Random layouts vary on replay")
expectEqual(Cave.size(for:Int.min),7,"No underflow on a bad level")
expectEqual(Cave.size(for:Int.max),15,"Huge levels keep the maze readable")

var file = Journal()
expect(file.run == nil && file.deepest == 0,"An empty journal has no game or record")
file.enter()
expectEqual(file.deepest,1,"First entry records level one")
if var flight = file.run {
    let original = flight
    expectEqual(flight.chirps,12,"Start with twelve chirps")
    expect(flight.cave.step(-1,.east) == nil && flight.cave.step(Int.max,.north) == nil,"Bad cell IDs are blocked")
    expect(flight.cave.neighbor(6,.east) == nil && flight.cave.neighbor(7,.west) == nil,"No wrapping between rows")
    expect(flight.act(.north,at:0) == .bump && flight.chirps == 11 && flight.bat == 0,"Wall costs one without moving")
    expect(flight.act(nil,at:1) == .pulse && flight.chirps == 10,"Chirp costs one")
    expect(!flight.lit(3,0,at:1.1) && flight.lit(3,0,at:1.4),"The ring takes time to arrive")
    expect(!flight.lit(5,0,at:1.8),"Echo has finite reach")
    let arrival = 1 + 3*Echo.travel/Echo.range
    expect(flight.lit(3,0,at:arrival+1.999) && !flight.lit(3,0,at:arrival+2),"Two seconds per wall from arrival")
    _ = flight.act(nil,at:2,instant:true)
    expect(flight.lit(4,0,at:2) && flight.lit(0,0,at:3.5),"Reduced motion and overlapping reveals")
    flight.settle(4)
    expect(flight.echoes.isEmpty && !flight.lit(0,0,at:4),"No light remains")
    if let moth = flight.cave.moths.first, let moves = path(flight.cave,to:moth), let last = moves.last {
        for d in moves { _ = flight.act(d,at:5) }
        expectEqual(flight.chirps,11,"Eating a moth adds two")
        _ = flight.act(last.reverse,at:5)
        _ = flight.act(last,at:5)
        expectEqual(flight.chirps,11,"The same moth cannot be collected twice")
    } else { expect(false,"A side path must be reachable") }

    file.muted = true
    file.run = flight
    do {
        let restored = try Journal.read(file.stored())
        expectEqual(restored,file,"Maze, bat, collected moths, chirps, level and mute survive saving")
    } catch { expect(false,"Valid save should load") }

    flight = original
    for _ in 0..<12 { _ = flight.act(.west,at:6) }
    expect(flight.outcome == .lost && flight.chirps == 0,"Zero without a visible exit loses")
    expect(flight.act(.north,at:6) == .ignored && flight.chirps == 0,"No play or negative chirps after loss")
    file.run = flight
    file.enter()
    expect(file.run?.level == 1 && file.run?.chirps == 12,"Retry starts the same level with twelve")

    flight = original
    flight.chirps = 1
    flight.cave.exit = 48
    _ = flight.act(nil,at:8)
    expect(flight.outcome == .flying,"Final chirp can still find the exit")
    flight.settle(8.57)
    expect(flight.outcome == .lost,"Final wave missed")

    if let moves = path(original.cave,to:original.cave.exit), let last = moves.last {
        flight = original
        for d in moves.dropLast() { _ = flight.act(d,at:20) }
        flight.chirps = 1
        _ = flight.act(nil,at:20)
        var late = flight
        late.settle(22.2)
        expect(late.outcome == .lost,"Loss after the gate disappears")
        expect(flight.act(last,at:21) == .finish && flight.score == 0,"Can escape on zero with gate lit")
        file.run = flight
        file.enter()
        expect(file.deepest == 2 && file.run?.level == 2,"Winning advances the level")
    }
    var malformed = original
    malformed.cave.passages[0] = 15
    expect(!malformed.valid,"Reject passages outside grid")
    malformed = original
    malformed.chirps = Int.max
    file.run = malformed
    expect((try? Journal.read(file.stored())) == nil,"Reject impossible saved balance")
} else { expect(false,"Game must start") }

expect((try? Journal.read("not json")) == nil,"Corrupt save is not overwritten as an empty game")
expect((try? Journal.read(#"{"deepest":2,"version":77}"#)) == nil,"Unknown formats must be preserved")
if let old = try? Journal.read(#"{"deepest":17}"#) {
    expect(old.deepest == 17 && !old.muted && old.run == nil,"Read earlier record-only saves")
} else { expect(false,"Record-only migration") }

let before = Date(timeIntervalSince1970:1709251199) // February 29, 2024 at 23:59:59 UTC
let stamp = before.timeIntervalSinceReferenceDate
var midnight = Example.journal
midnight.run?.echoes = [Echo(origin:40,start:stamp,instant:true)]
if let saved = try? Journal.read(midnight.stored()), var loaded = saved.run {
    let next = before.addingTimeInterval(1.5).timeIntervalSinceReferenceDate
    loaded.settle(next)
    expect(loaded.lit(4,4,at:next) && loaded.chirps == 9,"Midnight and month rollover preserve active echoes and game")
    loaded.settle(stamp+86400)
    expect(loaded.echoes.isEmpty && loaded.chirps == 9,"Coming back a day later does not reset the level")
} else { expect(false,"Load across midnight") }

expectEqual(levelText(99),"99","Exact ordinary level")
expectEqual(levelText(1400),"1.4K","Round very large records consistently")
expect(!levelText(Int.max).isEmpty,"Maximum record formats safely")

var bend = WallContours(side:3)
bend.join(0,1)
bend.join(1,2)
bend.join(2,6)
expectEqual(bend.trace(),[[0,1,2,6]],"Straight runs and bends form one uninterrupted line")
var loop = WallContours(side:2)
loop.join(0,1)
loop.join(1,4)
loop.join(4,3)
loop.join(3,0)
let outline = loop.trace()
expect(outline.count == 1 && outline.first?.count == 5 && outline.first?.first == outline.first?.last,
       "Closed contour returns to its start")
var fork = WallContours(side:2)
for tip in [1,3,5,7] { fork.join(4,tip) }
let branches = fork.trace()
expectEqual(branches.reduce(0) { $0 + $1.count - 1 },4,"Every arm at a crossing is stroked once")
if var board = Example.journal.run {
    board.echoes = [Echo(origin:40,start:0,instant:true)]
    let n = board.cave.side
    let walls = board.litWalls(at:1)
    var actual: [Int] = []
    let vertices = (n+1)*(n+1)
    for chain in walls {
        for (a,b) in zip(chain,chain.dropFirst()) {
            actual.append(min(a,b)*vertices+max(a,b))
        }
    }
    var expected = Set<Int>()
    for i in board.cave.passages.indices {
        let x = i%n, y = i/n
        let v = y*(n+1)+x
        for d in Flight.allCases where board.cave.step(i,d) == nil {
            let vertical = d == .east || d == .west
            let a = v + (d == .south ? n+1 : d == .east ? 1 : 0)
            let b = a + (vertical ? n+1 : 1)
            let mx = Double(a%(n+1)) - (vertical ? 0.5 : 0)
            let my = Double(a/(n+1)) - (vertical ? 0 : 0.5)
            if board.lit(mx,my,at:1) { expected.insert(a*vertices+b) }
        }
    }
    expectEqual(actual.sorted(),expected.sorted(),"Contours cover exactly the lit walls without duplicates or shortcuts")
    expect(board.litWalls(at:2).isEmpty,"Contours disappear when light expires")
}
expect(Example.deep.run?.valid == true && Example.deep.run?.cave.side == 15,"Deep preview uses a playable maximum-size maze")
