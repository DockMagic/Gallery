import Foundation

let shots: [(Double,Double)] = [(-39,255), (36,270), (-38,285), (27,265), (-49,234), (-35,285), (4,260), (10,345), (-16,321), (-41,350), (-46,280), (43,310), (-25,286), (48,293), (-48,288)]
var book = Campaign()
expectEqual(book.unlocked,0)
book.select(2)
expectEqual(book.index,0)
for (i,shot) in shots.enumerated() {
    let level = Stage.all[i]
    book.select(i)
    expectEqual(book.index,i)
    let pull = V.polar(shot.0 * Double.pi/180, -shot.1/4.5)
    let v = V.launch(pull)!
    let path = Flight(level,v)
    let guide = Flight(level,v,preview:true)
    expectEqual(guide.points,Array(path.points.prefix(level.guideSteps+1)))
    expect(path.result == .won,level.title)
    expectEqual(path.dust(at:path.last),7)
    expectEqual(path.jumps.count,i >= 10 ? 1 : 0)
    expect(path.points.allSatisfy { $0.length.isFinite }, "finite path")
    expect(guide.last < path.last, "partial preview")
    expectEqual(path.dust(at:0),0)
    let run = Run(path:path,collected:0)
    expectEqual(run.frame(run.start.addingTimeInterval(-0.5)),0)
    expectEqual(run.frame(run.start.addingTimeInterval(0.5)),60)
    expectEqual(run.frame(run.start.addingTimeInterval(50)),path.last)
    expect(level.bodies.contains { body in path.points.contains { ($0-body.center).length - body.radius < 85 } }, "passes close enough to pulse")
    for (p,r) in [(level.start,90.0),(level.goal,level.aperture+13)] {
        expect(p.x >= r && 650-p.x >= r && p.y >= r && 346-p.y >= r,"inset launch and gate")
    }
    for planet in level.bodies {
        let r = planet.radius
        expect(min(planet.center.x,650-planet.center.x) > 1.78*r && min(planet.center.y,346-planet.center.y) >= r+16,"inset planets")
    }
    var neighbors = 0
    for x in -2...2 { for y in -2...2 {
        let drag = V(pull.x.rounded()+Double(x),pull.y.rounded()+Double(y))
        if Flight(level,V.launch(drag)!).result == .won { neighbors += 1 }
    }}
    expect(neighbors >= 2,"multiple whole-point drags win")
    book.current.finish(path,velocity:v)
    expectEqual(book.current.stars,3)
    print(i+1,level.title,path.last)
}
expectEqual(book.unlocked,14)
do {
    let restored = try Campaign.read(book.encoded())
    expectEqual(restored,book)
    let fresh = try Campaign.read(nil)
    expectEqual(fresh,Campaign())
    let empty = try Campaign.read("")
    expectEqual(empty,Campaign())
} catch { expect(false,"storage roundtrip") }
expect((try? Campaign.read("bad")) == nil,"invalid save")
book.index = -1
expect((try? Campaign.read(book.encoded())) == nil,"out of range")
expect(V.launch(V(5,2)) == nil,"ignore click")
expect(V.launch(V(.infinity,0)) == nil,"invalid pull")
expectEqual(V.launch(V(-120,0)),V(360,0))
expectEqual((0...4).map(Record.rating),[0,3,2,1,1])
let home = Stage.all[0]
expect(Flight(home,V(340,0)).result == .impact,"planet collision")
let miss = Flight(home,V(-200,0))
expect(miss.result == .lost,"out of bounds")
expect(Planet(10,0,2,-1).acceleration(V(0,0)).x < 0,"repulsion")
expect(Planet(10,0,2).acceleration(V(0,0)).x > 0,"attraction")
var record = Record()
let win = Flight(home,V.polar(-39 * Double.pi/180,255))
record.finish(miss,velocity:V(-200,0))
record.finish(win,velocity:V(198,-160))
expectEqual(record.stars,2)
record.restart()
expectEqual(record.dust,7)
expectEqual(record.attempts,0)
for _ in 0..<3 { record.finish(miss,velocity:V(-200,0)) }
record.finish(win,velocity:V(198,-160))
expectEqual(record.stars,2)
let locked = Stage("Pass first",164,V(405,164),20,[],[],[V(204,40),V(505,302)])
expect(Flight(locked,V(300,0)).result == .lost,"no shortcut past the spirals")
let tunnel = Stage("Portal",164,V(525,210),20,[],[],[V(204,164),V(385,210)])
let transit = Flight(tunnel,V(300,0))
expect(transit.result == .won,"unlocked gate")
expectEqual(transit.jumps.count,1)
let jump = transit.jumps.first!
expectEqual(transit.points[jump],V(385,210))
expectEqual(transit.points[jump+1],V(387.5,210))
expect(Flight(home,V(0,0),preview:true).last <= home.guideSteps,"limited preview")
let emptySpace = Stage("Empty",170,V(505,210),20,[],[])
expect(Flight(emptySpace,V(0,0)).result == .timeout,"bounded idle flight")
var progress = Campaign()
progress.current.finish(miss,velocity:V(-200,0))
expectEqual(try? Campaign.read(progress.encoded()),progress)
progress.current.dust = 8
expect((try? Campaign.read(progress.encoded())) == nil,"invalid dust mask")
progress.records = []
expect((try? Campaign.read(progress.encoded())) == nil,"missing levels")
