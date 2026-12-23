import SwiftUI

func clearance(_ grid: SwarmGrid, _ index:Int, _ radius:Double) {
    let t = grid.tiles[index]
    var space = 100.0
    var travel = 0.0
    for source in grid.facets where source.owner == index || source.neighbor == index {
        let f = source.facing(index)
        let start = f.vertices(.init()).2
        for tick in 0...40 {
            let time = min(1,Double(tick)/30)
            let press = max(0,Double(tick - 30)/10)
            let pose = RaisedScale(f,tile:t,motion:time,press:press).pose
            let (a,b,c) = f.vertices(pose)
            let extensionSize = f.wallDepth(pose) * (f.across ? -1 : 1)
            for point in [a,b,c] {
                let p = point.offset(f.along ? 0 : extensionSize,f.along ? extensionSize : 0)
                let gap = hypot(p.x-t.midX,p.y-t.midY) - radius
                space = min(space,gap)
            }
            if f.along { travel = max(travel,abs(c.x-start.x)) }
        }
    }
    print("Gauge clearance",space,"travel",travel)
    expect(space >= 8, "scales leave eight points around the gauge")
    expect(travel >= 3, "scales visibly slide to lock")
}

let floorGrid = SwarmGrid(size:CGSize(width:1370,height:77),side:false,frames:[
    CGRect(x:12,y:6,width:196,height:65),CGRect(x:218,y:6,width:274,height:65),
    CGRect(x:501,y:6,width:63,height:65),CGRect(x:575,y:6,width:274,height:65),
    CGRect(x:858,y:6,width:353,height:65),CGRect(x:1221,y:6,width:71,height:65)])
let wallGrid = SwarmGrid(size:CGSize(width:77,height:576),side:true,frames:[
    CGRect(x:3,y:24,width:71,height:98),CGRect(x:3,y:128,width:71,height:69),
    CGRect(x:3,y:201,width:71,height:53),CGRect(x:3,y:260,width:71,height:106),
    CGRect(x:3,y:371,width:71,height:82),CGRect(x:3,y:458,width:71,height:69)])
clearance(floorGrid,2,23)
clearance(wallGrid,2,20)
for depth in [45.0,65,80] {
    for ratio in [1.0,2,5] {
        let frame = CGRect(x:12,y:6,width:depth*ratio,height:depth)
        let grid = SwarmGrid(size:CGSize(width:frame.maxX+82,height:depth+12),side:false,frames:[frame])
        expect(grid.facets.count > 0,"nonempty mesh")
        var gap = 100.0
        for source in grid.facets where source.owner == 0 || source.neighbor == 0 {
            let scale = source.facing(0)
            for t in 0...30 {
                let pose = SwarmPose.rim(Double(t)/30,distance:scale.distance(in:frame),press:0)
                let (a,b,c) = scale.vertices(pose)
                for p in [a,b,c] where abs(p.y-frame.midY) <= depth * 0.27 {
                    gap = min(gap,Double(abs(p.x-frame.midX)) - Double(frame.width)*0.5 + 5.0)
                }
            }
        }
        if gap < 4.99 { print(depth,ratio,gap) }
        expect(gap >= 4.99,"ends leave five points to labels")
    }
}
let locked = SwarmPose.rim(1,distance:1,press:0)
let pressed = SwarmPose.rim(1,distance:0,press:1)
expect(locked.angle == .pi && locked.height == 4 && locked.slide == 1,"rise after turn")
expect(pressed.height == 1 && pressed.angle < 0.7 * .pi,"fold on press")
expect(SwarmPose.rim(0.3,distance:0,press:0).angle == .pi,"center first")
expect(SwarmPose.rim(0.3,distance:1,press:0).angle == 0,"ends wait")
expect(SwarmPose.wave(0).angle == .pi && SwarmPose.wave(1).angle == 0,"idle reversal")
for distance in [0.0,0.25,0.5,0.75,1.0] {
    let delay = 0.4 * distance
    let sideways = SwarmPose.rim(delay + 0.15,distance:distance,press:0)
    let rising = SwarmPose.rim(delay + 0.45,distance:distance,press:0)
    let flat = SwarmPose.rim(0,distance:distance,press:0)
    expect(abs(sideways.angle - .pi / 2) < 0.001 && sideways.height == 0,"turn edge-on before rising")
    expect(abs(rising.height - 2) < 0.001 && abs(rising.slide - 0.5) < 0.001,"halfway to lock")
    expect(flat.angle == 0 && flat.slide == 0 && flat.height == 0,"return flat")
}
for grid in [floorGrid,wallGrid] {
    let points = grid.facets.map { $0.center }
    expect(points.allSatisfy { $0.x >= 0 && $0.x <= grid.length && $0.y >= 0 && $0.y <= grid.breadth },"mesh spans bar")
    print("Visible mesh",points.count,"scales before control recesses")
}

func checkLift(_ grid: SwarmGrid) {
    let t = grid.tiles[1]
    let rim = grid.facets.filter { $0.owner == 1 || $0.neighbor == 1 }.map { $0.facing(1) }
    var wall = 100.0
    var growth = 100.0
    var inward = 0.0
    for f in rim {
        let pose = RaisedScale(f,tile:t,motion:1,press:0).pose
        wall = min(wall,f.wallDepth(pose))
        let edge = f.innerBase ? f.tip : f.a
        let before = f.project(edge,SwarmPose(angle:.pi,engagement:1))
        let after = f.project(edge,pose)
        let delta = f.along ? after.y - before.y : after.x - before.x
        growth = min(growth,Double(delta * f.outward))
        if f.innerBase {
            for p in [f.a,f.b] {
                let foot = f.displace(f.project(p,pose),out:-f.wallDepth(pose))
                let drift = f.along ? foot.y - p.y : foot.x - p.x
                inward = max(inward,-Double(drift * f.outward))
            }
        }
    }
    print("Minimum wall, outward travel, inward drift",wall,growth,inward)
    expect(wall >= 3,"lit wall is three points or deeper")
    expect(growth >= 3 && growth <= 4,"outer course uses the reserved space")
    expect(inward < 0.001,"inner foot stays outside the face")
    for progress in [0.79,1.0] {
        let items = rim.map { RaisedScale($0,tile:t,motion:progress,press:0) }
        let standing = items.filter { abs($0.pose.angle - .pi/2) < 0.39 }
        print("At",progress,"standing",standing.count)
        expect(standing.count >= 2,"several scales show their edges")
        expect(items.contains { !$0.scale.innerBase && $0.scale.key > 0.24 && $0.pose.height >= 3 },"raised second course")
    }
}
checkLift(floorGrid)
checkLift(wallGrid)

let field = floorGrid.facets.filter { $0.field }
let points = field.flatMap { [$0.a,$0.b,$0.tip] }
let minX = points.map(\.x).min() ?? 0
let maxX = points.map(\.x).max() ?? 0
var area = 0.0
var openEdges: [CGPointPair] = []
struct CGPointPair: Equatable {
    let a,b: CGPoint
    static func == (l:Self,r:Self) -> Bool {
        (l.a == r.a && l.b == r.b) || (l.b == r.a && l.a == r.b)
    }
}
for f in field {
    let ab = f.a.offset(-f.b.x,-f.b.y)
    let ac = f.a.offset(-f.tip.x,-f.tip.y)
    area += Double(abs(ab.x*ac.y - ab.y*ac.x)) / 2
    for edge in [CGPointPair(a:f.a,b:f.b),CGPointPair(a:f.b,b:f.tip),CGPointPair(a:f.tip,b:f.a)] {
        if let index = openEdges.firstIndex(of:edge) { openEdges.remove(at:index) }
        else { openEdges.append(edge) }
    }
}
expect(minX < 1306 && maxX == floorGrid.length,"continuous mesh includes divider and both sockets")
expect(abs(area - Double((maxX-minX)*floorGrid.breadth)) < 0.001,"control mesh has full area")
expect(openEdges.allSatisfy { edge in
    let a = edge.a, b = edge.b
    return (a.x == b.x && (a.x == minX || a.x == maxX)) ||
           (a.y == b.y && (a.y == 0 || a.y == floorGrid.breadth))
},"every interior edge belongs to two scales")
