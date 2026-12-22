import Foundation

// Fly with the same eight directional inputs available to a player.
let paths:[[V]] = [
    [V(212,114),V(387,94)],
    [V(110,196),V(213,99),V(352,223),V(426,190),V(492,105)],
    [V(195,238),V(290,212),V(345,92),V(420,73),V(492,99),V(500,193)],
    [V(125,180),V(211,229),V(323,91),V(385,119),V(490,212)],
    [V(127,204),V(182,138),V(268,101),V(385,215),V(478,182)],
    [V(119,202),V(198,97),V(282,116),V(342,131),V(444,91),V(492,158),V(523,216)],
    [V(103,140),V(168,68),V(233,103),V(327,199),V(387,146),V(453,86),V(518,147)],
    [V(116,126),V(212,218),V(292,122),V(335,68),V(400,142),V(479,154),V(553,181)],
    [V(122,200),V(213,105),V(273,145),V(368,242),V(429,203),V(511,89)],
    [V(152,174),V(208,157),V(278,101),V(331,140),V(391,143),V(450,172),V(501,163)]
]
for (i,path) in paths.enumerated() {
    var ship = Dive()
    ship.state.area = i
    ship.state.restartArea()
    ship.running = true
    let c = ship.state.cove
    expect(c.ceiling.count == 13 && c.floor.count == 13, "complete profile")
    for goal in path+[c.end] {
        for _ in 0..<65 {
            let offset = goal-ship.state.pos
            if ship.finished || length(offset)<15 { break }
            let aim = offset-ship.velocity*0.12
            let a = (atan2(aim.y,aim.x)*4/Double.pi).rounded()*Double.pi/4
            ship.steering = V(cos(a).rounded(),sin(a).rounded())
            ship.advance(1.0/24)
        }
    }
    print(i+1,ship.state.delivered,Int(ship.time),Int(ship.state.air),ship.state.pos)
    expect(ship.state.delivered,"reachable route \(i+1)")
    expect(ship.state.count == i+1,"count after delivery")
    let money = ship.state.wallet
    ship.advance(0.1)
    expectEqual(ship.state.wallet,money)
    ship.state.next()
    expectEqual(ship.state.area,min(i+1,9))
    expectEqual(ship.state.delivered,i==9)
}
var a = Dive()
a.advance(0.1)
expectEqual(a.state.air,40.0)
a.running = true
a.steering = V(1,0)
a.advance(0.25)
expect(a.state.x>65 && a.velocity.x<155 && !a.bubbles.isEmpty,"thrust and bubbles")
let prev = a.state.x
a.steering = .zero
a.advance(0.1)
expect(a.state.x>prev && a.velocity.x<100,"drift")
let before = a.state.air
a.advance(25)
expectEqual(a.state.air,before)
a.state.pos = a.state.cove.pearls[0]
a.advance(0.04)
expectEqual(a.state.wallet,1)
a.advance(0.04)
expectEqual(a.state.wallet,1)
a.state.pos = a.state.cove.jellyAt(0,a.time)
let startAir = a.state.air
a.advance(0.1)
expect(abs(startAir-a.state.air-6.1)<0.0001,"one sting with immunity")
a.state.air = 0.02
a.advance(0.1)
expect(a.finished && !a.running && a.state.air == 0,"air limit")
a.state.restartArea()
expect(a.state.has(0) && a.state.air==40 && !a.finished,"retry preserves pearl")
a.state.buy(.tank)
expectEqual(a.state.paid[0],0)
a.state.collected = 7
a.state.buy(.tank)
expect(a.state.wallet==0 && a.state.capacity==52 && a.state.air==52,"purchase")
a.state.next()
expectEqual(a.state.area,0)
a.state.area = 9
a.state.collected = (1<<30)-1
for g in Gear.allCases {
    a.state.buy(g)
    a.state.buy(g)
    a.state.buy(g)
}
expectEqual(a.state.wallet,24)
expect(a.state.capacity==64 && a.state.thrust==217 && a.state.radius==174,"maximum upgrades")
do {
    let json = try a.state.encode()
    let loaded = try Voyage.read(json)
    let again = try loaded.encode()
    let original = try Voyage.read(nil)
    expectEqual(original.count,0)
    expect(loaded.wallet==24 && loaded.air==64 && loaded.pos==a.state.pos && loaded.area==9 && !again.isEmpty,"logbook round trip")
    for bad in ["","{}","null","not a logbook"] {
        expect((try? Voyage.read(bad)) == nil,"bad logbook")
    }
    a.state.paid = [999]
    expect((try? Voyage.read(a.state.encode())) == nil,"invalid gear")
    a.state.area = -1
    expect((try? Voyage.read(a.state.encode())) == nil,"invalid area")
} catch { expect(false,"save failed") }
var flow = Dive()
flow.running = true
flow.state.pos = flow.state.cove.flows[0].center
flow.advance(0.2)
expect(flow.velocity.y < -20,"current pushes")
flow.state.pos = V(40,150)
flow.steering = V(-1,0)
for _ in 0..<10 { flow.advance(0.1) }
expect(flow.state.x>=28,"left wall")
flow.steering = V(0,-1)
for _ in 0..<10 { flow.advance(0.1) }
expect(flow.state.y>flow.state.cove.edge(true,flow.state.x)+20,"roof")


// Explore the navigable water on a 5 point grid, respecting hull clearance.
for c in Cove.route {
    var seen = Set<Int>()
    var queue = [c.start]
    var found = Set<Int>()
    while let p = queue.popLast() {
        if p.x<28 || p.x>620 || p.y<20 || p.y>300 { continue }
        if !seen.insert(Int(p.x)*400+Int(p.y)).inserted { continue }
        if c.rocks.contains(where: { length(p-$0.0)<$0.1+22 }) { continue }
        var free = true
        for dx in stride(from:-22.0,through:22.0,by:2.0) {
            let h = sqrt(484-dx*dx)
            if p.y-h<c.edge(true,p.x+dx) || p.y+h>c.edge(false,p.x+dx) { free = false; break }
        }
        if !free || length(p-c.end)<49 { continue }
        for i in c.pearls.indices where length(p-c.pearls[i])<29 { found.insert(i) }
        if found.count==3 { break }
        for d in [V(5,0),V(0,5),V(-5,0),V(0,-5)] { queue.append(p+d) }
    }
    expect(found.count == 3,"pearls in \(c.name), got \(found)")
}
