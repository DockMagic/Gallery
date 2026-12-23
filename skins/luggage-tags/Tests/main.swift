import SwiftUI

let poses = [Pose(), .peak, .raised, .pinched] + Pose.arrival.map { $0.1 }
func gaugeClearance(side: Bool, width: Double, diameter: Double) {
    let tag = Tag(CGRect(x:0,y:side ? 3 : 6,width:width,height:side ? 71 : 65),side:side,index:2,depth:77)
    let center = pt(width/2,38.5)
    for p in poses {
        let m = tag.transform(p)
        let anchor = tag.eye.applying(m)
        let holeGap = hypot(center.x-anchor.x,center.y-anchor.y)-diameter/2-tag.radius-1.0
        let frame = tag.outline(tag.border).applying(m)
        var clearance = 20.0
        for i in 0..<180 {
            let a = Double(i) * Double.pi/90
            var low = 0.0
            var high = diameter/2+20
            for _ in 0..<12 {
                let mid = (low+high)/2
                if frame.contains(pt(center.x+mid*cos(a),center.y+mid*sin(a))) {
                    low = mid
                } else {
                    high = mid
                }
            }
            clearance = min(clearance,low-diameter/2-0.5)
        }
        expect(min(clearance,holeGap) >= 8,"Ring clearance")
    }
}
gaugeClearance(side:false,width:63,diameter:46)
gaugeClearance(side:true,width:53,diameter:38)
func edgeClearance(_ tag: Tag,_ rect: CGRect) {
    var worst = 50.0
    var worstEye = 50.0
    for p in poses {
        let m = tag.transform(p)
        let frame = tag.outline(tag.border).applying(m)
        let eye = tag.eye.applying(m)
        let dx = max(0,rect.minX-eye.x,eye.x-rect.maxX)
        let dy = max(0,rect.minY-eye.y,eye.y-rect.maxY)
        worstEye = min(worstEye,hypot(dx,dy)-tag.radius-1.65)
        for x in [rect.minX,rect.maxX] {
            for y in [rect.minY,rect.maxY] {
                for i in 0..<36 {
                    let a = Double(i)*Double.pi/18
                    var low = 0.0
                    var high = 20.0
                    for _ in 0..<10 {
                        let m = (low+high)/2
                        if frame.contains(pt(x+m*cos(a),y+m*sin(a))) {
                            low=m
                        } else {
                            high=m
                        }
                    }
                    worst = min(worst,low-0.56)
                }
            }
        }
    }
    expect(worst >= 4,"Printed frame clearance at width \(tag.width), measured \(worst)")
    expect(worstEye >= 5,"Hardware clearance at width \(tag.width), measured \(worstEye)")
}
for i in 0..<6 {
    let w: Double = [196,273,63,274,353,71][i]
    let t = Tag(CGRect(x:0,y:6,width:w,height:65),side:false,index:i,depth:77)
    if t.wide {
        edgeClearance(t,CGRect(x:6.3,y:24,width:70,height:30))
        edgeClearance(t,CGRect(x:w-55,y:22,width:40,height:33))
    }
    let h: Double = [98,69,53,107,82,69][i]
    let u = Tag(CGRect(x:0,y:3,width:h,height:71),side:true,index:i,depth:77)
    if !u.tight {
        let w: Double = [36,32,38,38,38,30][i]
        edgeClearance(u,CGRect(x:(h-w)/2,y:18,width:w,height:41))
    }
}

expect(abs(Pose.arrival.reduce(0) { $0 + $1.0 } - 1.5) < 0.001,"Arrival takes 15 tenths")
for side in [true,false] {
    for depth in [48.0,60,77,96] {
        for ratio in [0.7,0.85,1.0,1.3,2,3,4,5] {
            let tag = Tag(CGRect(x:0,y:side ? 3 : 6,width:depth*ratio,
                                 height:depth-(side ? 6 : 12)),side:side,index:2,depth:depth)
            var displacements: [Double] = []
            for (_,p) in Pose.arrival {
                let m = tag.transform(p)
                let point = pt(tag.eye.x,tag.foot).applying(m)
                let pivot = tag.eye.applying(m)
                displacements.append(pivot.x-point.x)
                expect(m.a*m.d-m.b*m.c > 0.75,"Face stays open during swing")
                expect(tag.outline(0).applying(m).contains(pt(tag.width/2,depth/2)),"Face covers middle")
            }
            expect(displacements[0] > 2.3,"Free end swings visibly")
            for i in 1...3 {
                expect(displacements[i]*displacements[i-1] < 0 && abs(displacements[i]) < abs(displacements[i-1]),"Damped sway")
            }
        }
    }
}

// Check every part of the Widget's possible layout, including a centered title.
// Include the return path and interruptions such as pressing mid-swing.
func samples() -> [Pose] {
    let keys = [Pose()] + (Pose.arrival + Pose.departure).map { $0.1 }
    let pairs = Array(zip(keys,keys.dropFirst())) + keys.map { ($0, Pose.pinched) }
        + [(Pose.pinched,Pose.peak),(.pinched,Pose.departure[0].1)]
    return pairs.flatMap { start, end in
        (0...10).map { step in
            let t = Double(step)/10
            return Pose(lift:start.lift+(end.lift-start.lift)*t,
                        swing:start.swing+(end.swing-start.swing)*t,
                        push:start.push+(end.push-start.push)*t)
        }
    }
}

let sequence = samples()
func fullFace(width: Double, depth: Double, index: Int, room: Double, side: Bool = false) {
    // Left and right share these coordinates. The right Dock mirrors y at the screen edge.
    let gutter: Double = side ? 3 : 6
    let tile = CGRect(x:0,y:gutter,width:width,height:depth-2*gutter)
    let area = tile.insetBy(dx:8,dy:8)
    let tag = Tag(tile,side:side,index:index,depth:depth,room:room)
    let outline = tag.outline(tag.border)
    let ink = outline.strokedPath(StrokeStyle(lineWidth:tag.borderWidth))
    let c = tag.reinforcementCenter
    let r = tag.reinforcementRadius
    let corners = [pt(area.minX,area.minY), pt(area.maxX,area.minY),
                   pt(area.maxX,area.maxY), pt(area.minX,area.maxY)]
    let name = "side \(side), index \(index), width \(width), depth \(depth), gap allowance \(room)"
    if side {
        expect(min(tag.eye.x, width-tag.eye.x) < 16,"Side eyelet at corner, \(name)")
    } else {
        expect(tag.wide && tag.eye.x < 16,"Eyelet seated at clipped end, \(name)")
    }
    let m = tag.transform(.peak)
    let tip = pt(width-1.15,tag.eye.y).applying(m)
    let pivotAtPeak = tag.eye.applying(m)
    if !side && width >= depth*2 {
        expect(tip.y-pivotAtPeak.y > 4,"Free end swings through 4 pt, \(name)")
    }
    for p in sequence {
        let transform = tag.transform(p)
        let inverse = transform.inverted()
        let pivot = tag.eye.applying(transform)
        let mountBottom = c.applying(transform).y + r*hypot(transform.b,transform.d)
        // Check the outer metal rim independently of the reinforcement.
        let rim = (tag.radius + 0.4)*hypot(transform.b,transform.d)
        expect(pivot.y+rim <= area.minY && pivot.y-rim >= 0,"Metal rim outside margin, \(name), \(p)")
        let loop = tag.loop(pivot,tag.line+tag.sag(p)).strokedPath(tag.loopStroke)
        expect(mountBottom <= area.minY && c.applying(transform).y - r*hypot(transform.b,transform.d) >= 0,"Reinforcement intrusion, \(name), \(p)")
        expect(loop.boundingRect.maxY <= area.minY,"Loop intrusion, \(name), \(p)")
        // The printed outline is convex. If all four corners are inside its inner
        // stroke boundary, their entire convex hull is inside, including the middle.
        let clear = corners.allSatisfy { corner in
            let local = corner.applying(inverse)
            let aboveLip = p.lift == 0 || local.y < tag.foot-tag.lip
            return aboveLip && outline.contains(local) && !ink.contains(local)
        }
        expect(clear,"Printed edge or paper lip intrusion, \(name), \(p)")
    }
}
for (i,w) in [196.0,273,274,353].enumerated() {
    fullFace(width:w,depth:77,index:i,room:4)
}
for depth in [48.0,60,77,96] {
    for (i,ratio) in [1.06,1.3,1.56,2,3,4,5].enumerated() {
        for room in [0.0,2.1] {
            fullFace(width:depth*ratio,depth:depth,index:i,room:room)
        }
    }
}

// Side preview slots, plus both mounting corners and different amounts of space
// between neighbors, including compact pairs.
for (i,w) in [98.0,69,53,107,82,69].enumerated() {
    fullFace(width:w,depth:77,index:i,room:4,side:true)
}
for depth in [48.0,60,77,96] {
    for ratio in [0.65,0.81,0.82,0.9,1.0,1.3,2,3,5] {
        for index in [0,3] {
            for room in [0.0,3.15] {
                fullFace(width:depth*ratio,depth:depth,index:index,room:room,side:true)
            }
        }
    }
}
