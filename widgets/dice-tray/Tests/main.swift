import Foundation
import simd

for k in kinds {
    let mesh = Solid.library[k]!
    expectEqual(mesh.faces.count,k)
    expect(mesh.normals.allSatisfy { abs(simd_length($0)-1)<0.0001 }, "normalized face normals")
}
expectEqual(formula([20,4,20,10]),"1d4 + 1d10 + 2d20")
expectEqual(formula([]),"")
var g = Game([])
expect(g.last == nil && g.roll(.zero).isEmpty, "empty tray")
g.change(5,by:1)
g.change(20,by:-1)
expect(g.dice.isEmpty,"invalid additions and removals ignored")
g.select([20,6,6])
g.hold(1)
expectEqual(g.unlocked,3)
g.draft = "  \n "
g.saveSet()
expect(g.sets.isEmpty,"empty name")
g.draft = "  Attack "
g.saveSet()
expectEqual(g.sets,[DiceSet(name:"Attack",sides:[20,6,6])])
g.change(4,by:1)
g.draft = "attack"
expectEqual(g.existing,0)
g.saveSet()
expectEqual(g.sets.count,1)
expectEqual(g.sets[0].sides,[20,6,6,4])
g.select(g.sets[0].sides)
let date = Date(timeIntervalSince1970: 1709164800)
let firstFrames = g.roll(Point(1400,300),at:date)
expect(firstFrames.count > 20 && firstFrames.count <= 49,"short, bounded motion")
expect(firstFrames[1][0].z > 0 && firstFrames[1][0].tilt != .zero,"rises and tumbles")
expect(firstFrames.last![0].z == 0,"lands")
expectEqual(g.last,g.dice.map(\.value).reduce(0,+))
expectEqual(g.history.first!.when,date)
expect(g.history.first!.timestamp.contains("2024"),"English dates include year")
print(g.history.first!.timestamp)
g.hold(0)
let original = g.dice[0]
g.change(20,by:-1)
expectEqual(g.dice.count,4)
let again = g.roll(Point(-1500,0))
expect(again.allSatisfy { $0[0].p == original.point && $0[0].yaw == original.yaw },"held die stays still")
expectEqual(g.dice[0],original)
for i in 1..<4 { g.hold(i) }
let before = g
let noRoll = g.roll(.zero)
expect(noRoll.isEmpty && g == before,"all locked prevents roll")
g.draft = "Next set"
do {
    let decoded = try Game.restore(g.encoded())
    expectEqual(decoded,g)
    let clean = try Game.restore(nil)
    expectEqual(clean, Game())
    for raw in ["bad json","{}",try g.encoded().replacingOccurrences(of:"\"sides\":20",with:"\"sides\":2")] {
        expect((try? Game.restore(raw)) == nil, "refuse malformed data")
    }
} catch { expect(false,"round trip failed") }
let last = g.last
g.select([])
expectEqual(g.last,last)
for _ in 0..<16 { g.change(20,by:1) }
expectEqual(g.dice.count,15)
for i in g.dice.indices { g.dice[i].value = 20 }
expectEqual(ThrowRecord(when:date,dice:g.dice).total,300)
var left = DieBody(p:Point(51,100),yaw:0,v:Point(120,0))
var right = DieBody(p:Point(149,100),yaw:0)
Table.contact(&left,&right,1,1,100)
expect(right.v.x > left.v.x && right.p.x-left.p.x >= 100,"collision transfers momentum")
left.p.x = 5
left.v.x = -500
Table.wall(&left,51)
expect(left.v.x > 0 && left.v.x < 500 && left.p.x == 51,"inelastic wall bounce")

// The wall clamps the free die back into the locked one after each contact.
// One substep has moved it 15 points down the narrow gap.
let safe = [Point(150,100), Point(51,125), Point(320,160)]
var wedge = [
    DieBody(p:safe[0],yaw:0),
    DieBody(p:Point(51,110),yaw:0,v:Point(0,-1800)),
    DieBody(p:Point(330,160),yaw:0,v:Point(1200,0))
]
Table.resolve(&wedge,inverse:[0,1,1],radius:51,previous:safe)
expectEqual(wedge[0].p,safe[0])
expectEqual(wedge[2].p,Point(330,160))
expect(wedge[1].p.x >= 51 && simd_distance(wedge[0].p,wedge[1].p) >= 101.9999,
       "locked die and wall cannot trap a neighbor in overlap")

var old = Game([6,6,8])
for i in old.dice.indices {
    old.dice[i].point = [Point(150,100),Point(51,110),Point(330,160)][i]
    old.dice[i].value = i+1
    if i < 2 { old.hold(i) }
}
old.history = [ThrowRecord(when:date,dice:old.dice)]
do {
    var repaired = try Game.restore(old.encoded())
    expectEqual(repaired.history,old.history)
    expectEqual(repaired.dice.map(\.value),old.dice.map(\.value))
    expectEqual(repaired.dice.map(\.held),old.dice.map(\.held))
    let locks = Array(repaired.dice.prefix(2))
    expect(simd_distance(locks[0].point,locks[1].point) >= 101.9999,"repair old overlapping locks")
    let restored = try Game.restore(repaired.encoded())
    expectEqual(restored,repaired)
    _ = repaired.roll(Point(-1800,-500))
    expectEqual(Array(repaired.dice.prefix(2)),locks)
} catch { expect(false,"restore older tray") }

var one = Game([6])
for i in 0..<82 { _ = one.roll(.zero,at:date.addingTimeInterval(Double(i))) }
expectEqual(one.history.count,80)
expectEqual(one.history.last!.when,date.addingTimeInterval(2))
var worst = 0.0
var elapsed = 0.0
for n in 1...15 {
    var tray = Game((0..<n).map { kinds[$0%6] })
    let r = Table.radius(n)
    for t in 0..<5 {
        let start = Date()
        let frames = tray.roll(Point(1900,850))
        elapsed = max(elapsed,Date().timeIntervalSince(start))
        expect(tray.dice.allSatisfy { (1...$0.sides).contains($0.value) },"each die in range")
        expect(frames.allSatisfy { $0.allSatisfy { (r...Table.width-r).contains($0.p.x) && (r...Table.height-r).contains($0.p.y) } },"frames stay in bounds")
        expect(frames.allSatisfy { frame in
            frame.indices.allSatisfy { i in
                (0..<i).allSatisfy { j in simd_distance(frame[i].p,frame[j].p) >= 2*r-0.0001 }
            }
        },"every frame keeps dice separated for \(n) dice, throw \(t+1)")
        for i in tray.dice.indices {
            for j in 0..<i {
                worst = max(worst,2*r-simd_distance(tray.dice[i].point,tray.dice[j].point))
            }
            if t == 0 && i%3 == 1 { tray.hold(i) }
        }
        do {
            let copy = try Game.restore(tray.encoded())
            expectEqual(copy,tray)
        } catch { expect(false,"round trip after roll") }
    }
}
print("Worst resting overlap",worst,"slowest simulation",elapsed)
expect(worst<1,"settles without overlap")
var many = Game(Array(repeating:20,count:15))
for i in 0..<40 {
    many.draft = "Set \(i)"
    many.saveSet()
}
many.draft = "Another"
expect(!many.canSave,"set limit")
many.draft = "Set 1"
expect(many.canSave,"can update at set limit")
for _ in 0..<80 { _ = many.roll(.zero) }
do {
    let raw = try many.encoded()
    print("Storage at capacity",raw.utf8.count,"bytes")
    expect(raw.utf8.count < 512*1024,"fits local storage")
    let restored = try Game.restore(raw)
    expectEqual(restored,many)
} catch { expect(false,"restore at capacity") }
var single = Game([20])
let toss = single.roll(Point(2100,0))
expect(toss.first!.first!.v.x > 0 && toss.contains { $0[0].v.x < 0 },"strong flick hits right wall and reverses")
expect(toss.contains { $0[0].rise < 0 } && toss.contains { $0[0].rise > 0 && $0[0].rise < 170 && $0[0].z < 6 },"gravity and rebound")
let tilt = toss.last![0].tilt
expect(abs(sin(tilt.x/2))+abs(sin(tilt.y/2)) < 0.0001,"settled face is upright")
