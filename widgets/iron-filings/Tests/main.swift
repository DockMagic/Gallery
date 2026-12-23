import Foundation
var s=Sheet()
expect(s.bars.isEmpty,"Starts without magnets")
for _ in 0..<6 { s.add() }
expect(s.bars.count==4,"Four magnets maximum")
s.remove(-1)
expect(s.bars.count==4,"Invalid removal ignored")
s.remove(0)
expect(s.bars.count==3,"Remove one")
var b=Bar(x:280,y:177,angle:0)
expect(b.pole(1).x==228 && b.pole(-1).x==332,"Opposite poles")
var f=Field([b])
let mid=CGPoint(x:280,y:177)
expect(abs(f.value(mid).x-2.0/2704)<1e-12,"At midpoint both fields point right at 1/52 squared each")
expect(f.value(mid).y==0,"No transverse component")
f.poles=[(.zero,1)]
expect(abs(f.value(CGPoint(x:3,y:4)).x-0.024)<1e-12,"3-4-5 triangle gives 3/125")
expect(f.value(CGPoint(x:2,y:0)).x==0.25,"Doubling distance quarters field")
expect(f.value(.zero).x.isFinite,"Pole remains finite")
b.rotate(.pi/2)
expect(abs(b.pole(1).y-125)<0.001 && b.contains(CGPoint(x:280,y:130)),"Quarter turn rotates pole and hit area")
b.rotate(.infinity)
expect(b.angle.isFinite,"Ignore infinite rotation")
b.move(1e300,-1e300)
expect(b.x==494 && b.y==66,"Huge drag stays on paper")
b.move(.nan,0)
expect(b.y==66,"Ignore invalid drag")
s.seed=412
s.lines=true
let saved=try? s.saved()
expect(saved != nil && (try? Sheet.read(saved))==s,"Read back full arrangement")
expect((try? Sheet.read("{\"bars\":[]}"))==Sheet(),"Earlier records default to loose filings")
expect((try? Sheet.read("broken"))==nil,"Corruption is reported")
let midnight=Date(timeIntervalSince1970:1709251200)
let snapshots=[midnight.addingTimeInterval(-1),midnight].map { _ in try? Sheet.read(saved) }
expect(snapshots.allSatisfy{$0==s},"No daily reset across leap day midnight")

let loose=Sheet()
let initial=Bed(loose)
var placed=Sheet(bars:[Bar(x:280,y:177,angle:0)])
placed.settle(from:loose,bed:initial)
let settled=Bed(placed)
let pairs=zip(initial.grains,settled.grains)
expect(pairs.allSatisfy { hypot($0.p.x-$1.p.x,$0.p.y-$1.p.y)<10.1 },"A grain cannot travel with a pole")
expect(pairs.contains { $0.p != $1.p },"Nearby filings clump")
expect(pairs.allSatisfy { hypot($0.p.x-228,$0.p.y-177)<42 || hypot($0.p.x-332,$0.p.y-177)<42 || $0.p==$1.p },"Distant grains stay put")
var removed=placed
removed.remove(0)
removed.settle(from:placed,bed:settled)
expect(removed.offsets==placed.offsets,"Removal keeps settled positions")
let stored=try? removed.saved()
expect((try? Sheet.read(stored))==removed,"Settled positions survive a restart")
var swivel=Swivel(loose)
swivel.update(placed,at:10,fresh:false,instant:false)
expect(abs(swivel.fraction(10.175)-0.5)<0.001,"Halfway through eased swivel")
expect(swivel.fraction(10.36)==1,"Swivel stops")
swivel.update(removed,at:11,fresh:false,instant:true)
expect(swivel.fraction(11)==1,"Reduced motion is immediate")
let needle=Particle(p:.zero,angle:0,length:4)
let flipped=Particle(p:.zero,angle:0.9 * .pi,length:4)
expect(abs(needle.toward(flipped,0.5).angle + Double.pi/20)<0.0001,"Shortest swivel for symmetric filing")
var dragged=placed
dragged.bars[0].move(454,260)
dragged.settle(from:placed,bed:settled)
let afterDrag=Bed(dragged)
expect(zip(settled.grains,afterDrag.grains).allSatisfy { hypot($0.p.x-228,$0.p.y-177)>42 || $0.p==$1.p },"Moving a magnet away leaves its old cluster behind")
var interrupted=Swivel(loose)
interrupted.update(placed,at:20,fresh:false,instant:false)
let halfway=interrupted.start.grains[0].toward(interrupted.end.grains[0],0.5)
interrupted.update(dragged,at:20.175,fresh:false,instant:false)
expect(abs(interrupted.start.grains[0].angle-halfway.angle)<0.000001,"Interrupted swivels resume from the visible angle")
let horizontal=[Bar(x:280,y:177,angle:0)]
let isolated=Field(horizontal)
var axial:[CGPoint]=[]
isolated.traces(horizontal,angles:[0]) { p,_,_ in axial.append(p) }
expect(axial.first == CGPoint(x:231,y:177) && axial.last == CGPoint(x:329,y:177),"Central chain runs from north to south")
expect(axial.allSatisfy{$0.y==177},"Axial chain stays straight")
var loop:[CGPoint]=[]
isolated.traces(horizontal,angles:[90]) { p,_,_ in loop.append(p) }
expect(loop.contains{$0.y>212} && (loop.last?.x ?? 0)>325,"Perpendicular chain bends back to south")
let pile=settled.grains.filter{hypot($0.p.x-228,$0.p.y-177)<12}
let distant=settled.grains.filter{$0.p.x<30}
expect(!pile.isEmpty && pile.allSatisfy{$0.strength>0.5},"Pile near north is dense")
expect(!distant.isEmpty && distant.allSatisfy{$0.strength<0.25},"Distant grains remain fine")
