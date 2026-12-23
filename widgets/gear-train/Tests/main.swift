import Foundation

expectEqual(Challenge.free,20)
let first = Challenge.levels[0]
expectEqual(Workshop().parts,[])
expectEqual(Workshop().wheels,first.fixed)
for (i,kit) in Challenge.levels.enumerated() {
    expect(kit.motor.valid && kit.output.valid && kit.output.x == 40, "fixed pegs \(i+1)")
    expect(kit.accepts(kit.solution), "legal inventory and clearances \(i+1)")
    expect(!kit.solved([]), "empty is not a win")
    if i < Challenge.free {
        expect(kit.solved(kit.solution), "witness solution \(i+1)")
        expect(!kit.solved(Array(kit.solution.dropLast())), "broken drive \(i+1)")
    }
}
let a = Wheel(6,10,16), b = Wheel(14,10,16), c = Wheel(14,10,8,true)
let d = Wheel(22,10,24,true)
let gear = Drive([a,b,c,d])
expectEqual(gear.speed(b),-1)
expectEqual(gear.speed(c),gear.speed(b))
expect(abs(gear.speed(d)-1.0/3) < 1e-9,"compound ratio")
expectEqual(Drive([a,d]).speed(d),0)
expect(!Wheel(7,10,8).fits([a]),"overlap")
expect(!Wheel(1,2,32).valid,"edge")
expect(!Wheel(Int.max,Int.min,16).valid,"malformed peg")
expect(!Wheel(5,10,Int.max).valid,"invalid size")
expect(!first.accepts([Wheel(16,10,32)]),"not in kit")
expect(!first.accepts([Wheel(16,10,8),Wheel(21,10,8)]),"inventory exhausted")
expect(Challenge.levels[20].accepts([Wheel(16,10,8),Wheel(21,10,8)]),"free build")
let bad = [a,b,Wheel(6,10,8,true),Wheel(14,10,24,true)]
expectEqual(Drive(bad).jam.count,4)
expectEqual(Drive(bad).speed(a),0)
let odd = [a,b,Wheel(6,10,8,true),Wheel(10,10,8,true),Wheel(14,10,8,true)]
expectEqual(Drive(odd).jam.count,5)
expect(Drive([a,b,Wheel(6,10,16,true),Wheel(14,10,16,true)]).jam.isEmpty,"consistent cycle")
let idleLoop = Drive([Wheel(36,10,24)] + odd)
expectEqual(idleLoop.jam.count,5)
expectEqual(idleLoop.speed(Wheel(36,10,24)),1)
expectEqual(Drive.multiple(0.375),"0.38×")
expectEqual(Drive.multiple(-1.5),"1.5×")
expectEqual(Drive.multiple(.nan),"Stopped")
var state = Workshop()
state.go(Int.max)
expectEqual(state.level,0)
expect(state.change(first.solution),"install")
expect(state.completed.contains(0),"completion")
state.change([])
state.go(20)
state.change([Wheel(20,10,32)])
let saved = try state.encoded()
var restored = try Workshop.read(saved)
expectEqual(restored,state)
restored.go(0)
restored.undo()
expectEqual(restored.parts,first.solution)
expectEqual(try Workshop.read(nil),Workshop())
let old = try Workshop.read(#"{"parts":[{"x":12,"y":10,"teeth":8,"front":false}]}"#)
expectEqual(old.parts,[Wheel(12,10,8)])
for wrong in ["", "{}", "null", #"{"version":33,"boards":{}}"#, #"{"level":9223372036854775807,"parts":[]}"#, #"{"parts":[{"x":-1,"y":0,"teeth":8,"front":false}]}"#] {
    expect((try? Workshop.read(wrong)) == nil,"reject corrupt data")
}
// Motion depends only on elapsed time. Calendar boundaries never reset a train.
let leapEnd = Date(timeIntervalSince1970:1709251199)
let elapsed = leapEnd.addingTimeInterval(2).timeIntervalSince(leapEnd)
expect(abs(gear.angle(a,elapsed) - gear.angle(a,0) - 1.08) < 1e-8,"midnight after leap day")
expect(abs(gear.angle(c,elapsed) - gear.angle(c,0) + 1.08) < 1e-8,"shaft reverses")
print("All 20 level solutions and workshop checks ran.")

for (i,kit) in Challenge.levels.enumerated() {
    var used = kit.fixed
    for w in kit.solution {
        let peg = Board.nearby(Board.center(w),teeth:w.teeth,front:w.front,others:used)
        expectEqual(peg,w)
        used.append(w)
    }
    if i == 0 {
        expectEqual(Board.nearby(CGPoint(x:185,y:168),teeth:8,front:false,others:kit.fixed),Wheel(12,10,8))
    }
}
expect(Board.nearby(CGPoint(x:Double.infinity,y:0),teeth:8,front:false,others:[]) == nil,"nonfinite drag")
expect(Board.nearby(CGPoint(x:-20,y:0),teeth:8,front:false,others:[]) == nil,"outside board")
expect(Board.nearby(Board.center(a),teeth:16,front:false,others:[a]) == nil,"occupied")
let start = Board.center(a)
expectEqual(Board.nearby(start,teeth:16,front:true,others:[a]),Wheel(6,10,16,true))

// A jam must still schedule motion, without transmitting any net rotation.
let locked = Drive(bad + [first.output])
let center = CGPoint(x:60,y:40)
let forward = locked.pose(a,at:center,time:0.1)
let backward = locked.pose(a,at:center,time:0.3)
expect(locked.hasMotion(a),"stalled motor still animates")
expectEqual(locked.speed(a),0)
expect(abs(forward.angle - backward.angle - .pi/20) < 1e-9,"nine degrees from peak to peak")
let shake = hypot(forward.center.x-center.x,forward.center.y-center.y)
expect((1...2).contains(shake),"one to two points of judder")
expect(forward.center.x > center.x && backward.center.x < center.x,"judder reverses")
expectEqual(locked.pose(bad[2],at:center,time:0.1).center,forward.center)
expect(locked.pose(b,at:center,time:0.1).angle < locked.angle(b,0),"meshing wheels rock opposite ways")
expectEqual(locked.pose(first.output,at:center,time:0.1).center,center)
expectEqual(gear.pose(d,at:center,time:0.1).angle,gear.angle(d,0.1))
expectEqual(gear.pose(d,at:center,time:0.1).center,center)
expectEqual(locked.pose(a,at:center,time:0).center,center)
expectEqual(TrainLayout([],size:.zero,jammed:false).items.count,0)

let branch = first.fixed + first.solution + [Wheel(20,2,8),Wheel(20,18,8)]
let fixtures = [branch,bad + [first.output]] + Challenge.levels.map { $0.fixed + $0.solution }
for (width,height) in [(29,10),(43,14),(80,17),(90,20),(75,30),(90,38),(144,29),(197,114),(324,86)] {
    let size = CGSize(width:width,height:height)
    for wheels in fixtures {
        let drive = Drive(wheels)
        let plan = TrainLayout(wheels,size:size,jammed:!drive.jam.isEmpty)
        expect(Set(plan.items.map(\.wheel)) == Set(wheels) && plan.items.count == wheels.count, "no missing or duplicated gears")
        expect(plan.scale > 0,"positive scale")
        let base = plan.items.first
        expect(plan.items.allSatisfy { item in
            guard let base else { return false }
            let dx = CGFloat(item.wheel.x - base.wheel.x) * plan.scale
            let dy = CGFloat(item.wheel.y - base.wheel.y) * plan.scale
            return abs(item.center.x - base.center.x - dx) < 1e-7 &&
                   abs(item.center.y - base.center.y - dy) < 1e-7 &&
                   item.radius == CGFloat(item.wheel.radius) * plan.scale
        }, "real peg positions and pitch radii")
        expect(plan.items.allSatisfy { item in
            let r = item.radius + plan.scale
            return [0.1,0.3].allSatisfy { time in
                let p = drive.pose(item.wheel,at:item.center,time:time).center
                return p.x >= r && p.y >= r && p.x+r <= size.width && p.y+r <= size.height
            }
        }, "room for teeth throughout shudder")
    }
}
let stacks = TrainLayout(bad,size:CGSize(width:90,height:38),jammed:true).items
expectEqual(stacks.filter(\.stacked).count,2)
expect(stacks.filter(\.stacked).allSatisfy { top in
    stacks.contains { $0.center == top.center && $0.radius > top.radius }
},"smaller wheels stay visible over larger wheels")
let matched = TrainLayout([a,Wheel(6,10,16,true)],size:CGSize(width:90,height:38),jammed:false)
expectEqual(matched.items.filter(\.matchingPair).count,1)
expect(matched.items.contains { $0.stacked && $0.faceRadius < $0.radius }, "equal tooth counts keep both faces visible")
