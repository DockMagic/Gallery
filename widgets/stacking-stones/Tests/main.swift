import Foundation

func simulate(_ run: Run, stone: Pebble) -> Balance {
    var sim = Balance(stones:run.stack + [stone], previous:run.height)
    while !sim.done { sim.step() }
    return sim
}

let seedStone = Pebble(6,0,base:true)
expect(seedStone == Pebble(6,0,base:true),"Seed reproduces the same stone")
expect(seedStone.local != Pebble(3,0,base:true).local,"Silhouette varies")
expect(seedStone.invMass < Pebble(6,0).invMass,"Larger stone carries more weight")
var fresh = Run()
fresh.prepare()
expect(fresh.height == 0 && fresh.portrait.isEmpty && fresh.stack.isEmpty,"Clean start")
fresh.aim(70,turn:0.25)
expectEqual(fresh.held.p.x,7)
expect(abs(fresh.held.angle-0.36)<0.001,"Rotation")
fresh.aim(-50)
expectEqual(fresh.held.p.x,-7)
fresh.pending = true
fresh.aim(2)
expectEqual(fresh.held.p.x,-7)
let pending = try! Run.decode(fresh.encoded())
expectEqual(pending,fresh)
expect((try? Run.decode("broken data")) == nil,"Refuse malformed save")
fresh.over = true
expect((try? Run.decode(fresh.encoded())) == nil,"Refuse contradictory status")

var test = Run()
for i in 0..<8 {
    var rock = Pebble(UInt64(i),i%5,base:i==0)
    rock.p.y = test.ceiling
    var sim = Balance(stones:test.stack+[rock],previous:test.height)
    sim.step()
    let firstSpeed = sim.stones.last!.v.y
    sim.step()
    expect(sim.stones.last!.v.y < firstSpeed && firstSpeed < 0,"Accelerates down")
    var bounce = 0.0, minSpin = 0.0, maxSpin = 0.0
    while !sim.done {
        sim.step()
        bounce = max(bounce,sim.stones.last!.v.y)
        minSpin = min(minSpin,sim.stones.last!.spin)
        maxSpin = max(maxSpin,sim.stones.last!.spin)
    }
    expect(bounce > 1,"Rebounds after contact")
    print("Drop",i+1,"ticks",sim.ticks,"angular speed range",minSpin,maxSpin)
    if i == 4 { expect(minSpin < -0.1 && maxSpin > 0.1,"Rocks in both directions") }
    expect(!sim.fallen && sim.ticks < 1000,"Balanced drop settles")
    expect(sim.stones.allSatisfy { $0.v == V() && $0.spin == 0 },"At rest")
    expect(abs(sim.stones[0].bottom)<0.15,"Lands at sand level")
    let old = test.height
    test.finish(sim)
    expect(test.height > old && test.height == test.stack.map(\.top).max()!,"Highest point in centimetres")
    expect(test.held.bottom > test.height,"Next stone clears the pile")
    expectEqual(test.stack,test.portrait)
}
let archive = try! test.encoded()
expectEqual(try! Run.decode(archive),test)
let best = test.portrait
let score = test.height
var miss = Pebble(200,1)
miss.p = V(16,test.ceiling)
miss.angle = .pi/2
var collapse = Balance(stones:test.stack+[miss],previous:score)
var spread = 0.0, speed = 0.0
while !collapse.done {
    collapse.step()
    let xs = collapse.stones.map(\.p.x)
    spread = max(spread,xs.max()!-xs.min()!)
    speed = max(speed,collapse.stones.dropLast().map { abs($0.v.x) }.max()!)
}
print("Scatter",collapse.ticks,collapse.brokenAt,spread,speed)
expect(spread > 30 && speed > 10,"Multiple stones scatter")
test.finish(collapse)
expect(test.over && test.height == score,"Topple ends run at last stable height")
expectEqual(test.portrait,best)
expectEqual(try! Run.decode(test.encoded()),test)
var again = Run(portrait:test.portrait)
again.prepare()
again.finish(simulate(again,stone:again.held))
expect(again.height > 0 && again.height < score && !again.over,"Play again")
expectEqual(again.portrait,best)
expectEqual(again.record,score)

// Rolling off the edge of a rotated base must not put it beyond reach.
for i in 0..<60 {
    var first = Pebble(UInt64(i),0,base:true)
    first.angle = Double(i)*0.122
    var aim = Run()
    aim.aim(i%2 == 0 ? 100 : -100)
    first.p = V(aim.held.p.x,27)
    var sim = Balance(stones:[first],previous:0)
    var extent = 0.0
    while !sim.done {
        sim.step()
        extent = max(extent,sim.stones[0].outline.map { abs($0.x) }.max()!)
    }
    expect(extent < 32 && abs(sim.stones[0].p.x) < 21 && !sim.fallen,"Base stays on screen")
}
