import Foundation

var shapes = 0
var largestStep = 0.0
expectEqual(Firing.lapFPS,30.0,"fast clock rate")
for size in [45.0, 65, 71, 90] {
    for side in [false,true] {
        for factor in [1.0,1.5,2,3,4,5] {
            let r = CGRect(x:side ? 3:12,y:side ? 24:6,
                           width:side ? size:size*factor,height:side ? size*factor:size)
            let m = Mould.tile(r,side:side,index:shapes)
            let expected = 2*(m.face.width+m.face.height)+(2*Double.pi-8)*m.radius
            expect(abs(m.length-expected)<0.0001,"rounded rectangle perimeter")
            expectEqual(m.point(0).offset(), m.point(m.length).offset(),"loop closes")
            var last = m.point(0).offset()
            var radialError = 0.0, frameRoom = 100.0, sugarRoom = 100.0
            var steps = 0
            var flameMargin = 100.0
            var flameEndRoom = 100.0
            for j in 1...1200 {
                let d = m.length*Double(j)/1200
                let p = m.point(d)
                radialError = max(radialError,abs(hypot(p.nx,p.ny)-1))
                let point = p.offset()
                if abs(hypot(point.x-last.x,point.y-last.y)-m.length/1200)<0.001 { steps += 1 }
                last = point
                let outer = m.edge(p,1.04)
                frameRoom = min(frameRoom,outer.x,outer.y,r.maxX+(side ? 3:12)-outer.x,r.maxY+(side ? 24:6)-outer.y)
                let flame = m.flameSlice(d)
                let out = flame.at(1)
                flameMargin = min(flameMargin,out.x,out.y,r.maxX+(side ? 3:12)-out.x,r.maxY+(side ? 24:6)-out.y)
                if m.wide && abs(p.nx) > 0.995 {
                    let tip = flame.at(-1)
                    flameEndRoom = min(flameEndRoom,p.nx < 0 ? r.minX+5-tip.x : tip.x-(r.maxX-5))
                    let inner = m.hotPoint(d).offset(-1.04*m.depth(p))
                    sugarRoom = min(sugarRoom, p.nx < 0 ? r.minX+5-inner.x : inner.x-(r.maxX-5))
                }
            }
            expect(radialError<0.00001 && steps == 1200,"continuous unit speed and normals")
            expect(flameMargin>1.2,"feathered blue body stays inside the bar")
            if m.wide { expect(flameEndRoom>=5,"white core clear of wide tile text") }
            expect(frameRoom>1.2,"outer ceramic shadow has room")
            if m.wide { expect(sugarRoom>=5,"wide ends leave 5pt or more") }
            let run = side ? m.face.height : m.face.width
            let cornerGap = run - 2*m.radius + m.bend
            let forksFit = m.corners.indices.allSatisfy { i in
                let resting = m.crackSpan(i,0)
                let pressed = m.crackSpan(i,1)
                return resting > 9 && pressed > resting && pressed*2 < cornerGap
            }
            expect(forksFit,"pressed cracks extend along the band without meeting")
            if !side {
                let first = Mould.tile(r,side:false,index:0)
                let left = first.edge(first.point(first.length-first.bend-first.h/2),1)
                expect(abs(left.x-1.9)<0.001,"one porcelain return at the leading end")
                expect(abs(first.wall.boundingRect.minX-left.x)<0.001,"leading grooves reach the outer rim")
                expect(first.face.minX-left.x>8,"wide leading flute")
                let next = Mould.tile(r.offsetBy(dx:r.width+9,dy:0),side:false,index:1)
                expect(next.lipX >= 3.7 && next.endCount >= 6,"broad, fluted end lips")
                expectEqual(first.endCount,next.endCount,"facing ends have matching flutes")
                for i in 0...1 {
                    let sign = i == 0 ? 1.0 : -1.0
                    let t = Double(next.endCount/2)
                    let separation = sign*(next.endPoint(i,t+0.5).x-next.endPoint(i,t).x)
                    expect(separation > 1.1,"pronounced relief at each end")
                }
                expect(next.wall.boundingRect.minX-first.wall.boundingRect.maxX>1,"custard channel stays visible")
            }
            let lap = Heat.duration(m)
            let firing = Firing(started:0)
            let step = firing.heat(1/Firing.lapFPS).coverage(m)
            largestStep = max(largestStep,step)
            expect(step < 9,"front travels less than a quarter of its span per frame")
            expect(abs(firing.remainingLap(m,at:lap/2)-lap/2)<0.0001,"press keeps remaining lap time")
            expectEqual(firing.remainingLap(m,at:lap),0,"fast clock stops after lap")
            let exited = Firing(started:0,left:lap/3)
            expectEqual(exited.remainingLap(m,at:lap/2),0,"no fast clock during cooling")
            let mid = Heat(elapsed:lap*0.702,cool:0,impact:0)
            expect(abs(mid.coverage(m)-m.length*0.702)<0.0001,"preview position")
            expect(mid.age(m.length*0.5,m)>0.4 && mid.age(m.length*0.75,m)<0,"heat follows the front")
            let set = Heat(elapsed:lap+0.85,cool:0,impact:0)
            expectEqual(set.coverage(m),m.length,"fully torched")
            expect(set.age(m.length,m)>0.65,"last bubbles have time to set")
            shapes += 1
        }
    }
}
print("Largest nominal advance",largestStep,"pt/frame")
print("Checked",shapes,"plate shapes")
let f = Firing(started:100,left:101,pressed:100.8)
expect(f.heat(100.8).impact==1 && f.heat(101.5).impact==0,"press response")
expectEqual(f.heat(101.5).elapsed,1.0,"heat stops advancing on exit")
expect(abs(f.heat(101.95).cool-0.5)<0.0001,"halfway to pale")
expectEqual(f.heat(103).cool,1.0,"back to pale")
