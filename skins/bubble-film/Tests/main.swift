import SwiftUI
let bottom = [CGRect(x:8,y:4,width:123,height:40),CGRect(x:137,y:4,width:172,height:40),CGRect(x:315,y:4,width:40,height:40),CGRect(x:361,y:4,width:222,height:40)]
let vertical = [CGRect(x:18,y:2.5,width:72,height:51),CGRect(x:93.5,y:2.5,width:50,height:51),CGRect(x:147,y:2.5,width:40,height:51),CGRect(x:190.5,y:2.5,width:78,height:51)]
func make(_ side: Bool, _ active: Int, _ pose: Pose) -> Film {
    let rects = side ? vertical : bottom
    return Film(box:CGRect(x:0,y:0,width:side ? 312:650,height:side ? 56:48),side:side,tiles:rects,controls:[],poses:rects.indices.map { $0 == active ? pose : Pose() })
}
func radiusClear(_ shape: Path, _ point: CGPoint) -> Double {
    var radius = 12.0
    for j in 0..<36 {
        let a = Double(j)*Double.pi/18
        var lo = 0.0, hi = radius
        for _ in 0..<7 {
            let mid = (lo+hi)/2
            if shape.contains(CGPoint(x:point.x+mid*cos(a),y:point.y+mid*sin(a))) { lo = mid }
            else { hi = mid }
        }
        radius = hi
    }
    return radius
}
for side in [false,true] {
    var worst = [Double](repeating: 20,count:4)
    for active in 0..<4 {
        for step in 0...5 {
            let f = make(side,active,Pose(lift:1,color:1,press:step == 5 ? 1:0,phase:Double(step)))
            let i = 1
            let tile = f.tiles[i]
            let shape = f.bubble(i).shape(1)
            let corners = side ? [(tile.midX-10,tile.midY-13),(tile.midX-10,tile.midY+13),(tile.midX+12,tile.midY-9),(tile.midX+12,tile.midY+9)] : [(tile.minX+4,16.0),(tile.minX+4,33.0),(tile.maxX-9,16.0),(tile.maxX-9,33.0)]
            for (j,xy) in corners.enumerated() {
                worst[j] = min(worst[j],radiusClear(shape, CGPoint(x:xy.0,y:xy.1)))
            }
        }
    }
    expect(worst.allSatisfy { $0 >= (side ? 8.0 : 5.0) }, "Corners of sample labels clear the face boundary")
    let idle = make(side,1,Pose())
    let full = make(side,1,Pose(lift:1,color:1,phase:2.35))
    let motion = side ? 1.995 : 3.42
    let widthChange = full.bubble(1).frame.width - idle.bubble(1).frame.width
    expect(abs(widthChange - 2*motion) < 0.01,"Expansion matches gap")
    for neighbor in [0,2] {
        let delta = idle.bubble(neighbor).frame.width - full.bubble(neighbor).frame.width
        expect(abs(delta - motion) < 0.01,"Adjacent cell gives up exactly one wall displacement")
    }
    for i in 0..<4 {
        for d in [0.0,0.06,0.48,0.84,1.0] {
            let b = full.bubble(i)
            let shape = b.shape(d)
            let bounds = shape.cgPath.boundingBoxOfPath
            expect(shape.contains(b.centre) && full.box.contains(bounds),"Film remains inside the canvas")
        }
    }
}
var event = Response()
event.aim(active:true,down:false,at:10)
expect(abs(event.pose(at:10.25).lift - 0.5) < 0.001, "Halfway through swell")
expect(event.pose(at:10.5).lift == 1, "Full swell at five tenths")
expect(event.pose(at:10.7).color == 1, "Colour settled after seven tenths")
expect(abs(event.pose(at:18).phase - 2 * .pi) < 0.001,"One complete turn in eight seconds")
event.aim(active:true,down:true,at:18)
expect(event.pose(at:18.15).press == 1, "Press reaches full depth")
expect(abs(event.pose(at:18.16).push - 0.35) < 0.001, "Press pulls the walls back")
event.aim(active:true,down:false,at:18.3)
let before = event.pose(at:19)
event.aim(active:false,down:false,at:19)
expect(abs(cos(before.phase) - cos(event.pose(at:19).phase)) < 0.001, "No colour jump on exit")
expect(event.pose(at:19.28).lift < -0.25,"Rebound passes resting shape")
expect(event.pose(at:19.56).lift > 0, "Return wave")
expect(event.pose(at:19.8).lift == 0,"Wobble finishes in eight tenths")
event.aim(active:true,down:false,at:20)
let middle = event.pose(at:20.21)
event.aim(active:false,down:false,at:20.21)
expect(event.pose(at:20.21).lift == middle.lift,"Fast reversal starts at current geometry")


for side in [false,true] {
    let dims = side ? [(28,115),(149,80),(235,65),(306,126),(438,95),(539,80)] :
                      [(12,196),(218,273),(501,63),(575,274),(858,353),(1221,71)]
    let slots = dims.map { pair in CGRect(x:pair.0, y:side ? 3:6, width:pair.1, height:side ? 84:65) }
    let box = CGRect(x:0,y:0,width:side ? 676:1390,height:side ? 90:77)
    let rest = Film(box:box,side:side,tiles:slots,controls:[],poses:[])
    let hover = Film(box:box,side:side,tiles:slots,controls:[],poses:[Pose(), Pose(lift:1,color:1,phase:2.35)])
    let raised = hover.bubble(1)
    let normal = rest.bubble(1)
    let displacement = normal.rimInset-raised.rimInset
    expect((3...4).contains(displacement),"Hover pushes the long walls out three to four points")
    let ratio = (raised.faceInset-raised.rimInset)/(normal.faceInset-normal.rimInset)
    expect((1.55...2.4).contains(ratio),"Resting wall approximately doubles")
    expect(raised.leftBow < -3 && raised.rightBow > 3,"Pressure bends both shared walls")
    expect(raised.leftBow == hover.bubble(0).rightBow && raised.rightBow == hover.bubble(2).leftBow,"Both neighbours share wall deflections")
    let outer = raised.shape(0)
    for (x,direction) in [(raised.frame.minX,1.0),(raised.frame.maxX,-1.0)] {
        let probe = x + 1.6*direction
        expect(outer.contains(CGPoint(x:probe,y:box.midY)),"Wall bulges at middle")
        expect(!outer.contains(CGPoint(x:probe,y:box.height*0.25)),"Bent wall tapers at shoulder")
    }
    for active in [1,2,3,5] {
        for p in [Pose(lift:1,color:1,phase:2.35),Pose(lift:1,color:1,press:1,phase:1),Pose(lift:0.5,color:0.4,phase:4),Pose()] {
            let f = Film(box:box,side:side,tiles:slots,controls:[],poses:slots.indices.map { $0 == active ? p : Pose() })
            let cell = f.bubble(2)
            let face = cell.shape(1)
            let gauge = slots[2]
            let halo = min(gauge.width,gauge.height)*0.375+8
            let fits = (0..<72).allSatisfy { i in
                let angle = Double(i)*Double.pi/36
                return face.contains(CGPoint(x:gauge.midX+halo*cos(angle),y:gauge.midY+halo*sin(angle)))
            }
            expect(fits, "Compact face clears gauge at actual preview size")
            expect(face.contains(CGPoint(x:gauge.midX+halo*0.76,y:gauge.midY+halo*0.76)), "Face retains squared corners")
            for d in [0.0,0.06,0.48,0.84,1.0] {
                let bounds = f.bubble(active).shape(d).cgPath.boundingBoxOfPath
                expect(box.contains(bounds), "Moving layer inside preview")
            }
        }
    }
}
