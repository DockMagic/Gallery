import SwiftUI
func close(_ a:CGFloat,_ b:CGFloat) -> Bool { abs(a-b)<0.001 }
for edge in 0...2 {
  let vertical = edge != 0
  for size:CGFloat in [45,77,106] {
    let k = size/77
    var x = (vertical ? 24.0 : 12.0)*k
    let widths: [CGFloat] = vertical ? [98,69,53,107,82,69] : [196,273,65,274,355,71]
    let faces = widths.map { length in
      defer { x += (length+(vertical ? 5:10))*k }
      return vertical ? CGRect(x:3*k,y:x,width:71*k,height:length*k) : CGRect(x:x,y:6*k,width:length*k,height:65*k)
    }
    let bar = vertical ? CGSize(width:size,height:x+44*k) : CGSize(width:x+74*k,height:size)
    let r = Reef(size:bar,vertical:vertical,tiles:faces,buttons:[],divider:nil)
    expectEqual(r.tides.count,faces.count,"one pair per bed")
    let ring = r.beds[2]
    let radius = (vertical ? 19.5 : 23.5)*k + 8*k
    for n in 0...63 {
        let a = CGFloat(n)*CGFloat.pi/32
        let p = CGPoint(x:ring.rect.midX+radius*cos(a), y:ring.rect.midY+radius*sin(a))
        expect(ring.shape.contains(p),"8pt clearance on the gauge, \(edge) at \(size)")
    }
    func onCoral(_ p: CGPoint) -> Bool {
        r.outline.contains(p) && !r.beds.contains { $0.rect.contains(p) && $0.shape.contains(p) }
    }
    for (i,tide) in r.tides.enumerated() {
        expectEqual(tide.arms.count,2,"two fronts")
        let first = tide.arms[0], second = tide.arms[1]
        expect(first.points.first == second.points.first && first.points.last == second.points.last,"fronts start and meet at same junctions")
        for arm in tide.arms {
            expect(close(Tide.surge(1,on:arm)*arm.distance,24),"full travel on press")
            expect(arm.points.allSatisfy(onCoral),"unbroken perimeter \(edge), \(size), tile \(i)")
            expect(arm.points.allSatisfy { $0.x.isFinite && $0.y.isFinite },"finite")
        }
        let adjacent = Set(tide.branches.compactMap { $0.neighbour })
        let wanted = Set([i-1,i+1].filter { faces.indices.contains($0) })
        expectEqual(adjacent,wanted,"flow reaches each adjacent tile")
        for b in tide.branches {
            expect(close(b.fraction(at:tide.duration),1) && close(b.fraction(at:b.delay),0)
                   && close(b.fraction(at:b.delay+b.seconds/2),0.5),"travel at a steady rate")
            var visible = true
            b.path.forEach { element in
                if case .line(let p) = element, !onCoral(p) { visible = false }
            }
            expect(visible, "branch stays on the coral \(edge), \(size), tile \(i) at \(b.fadeFrom)")
            if let adjacentTile = b.neighbour {
                let neighbour = r.beds[adjacentTile].rect
                expect(close(b.seconds,2),"two-second spread")
                expect(b.reach > neighbour.width*0.75,"spreads along most of neighbouring channel")
                expect(neighbour.minX < b.fadeTo.x && b.fadeTo.x < neighbour.maxX,"ends beside neighbour")
                expect(abs(b.fadeTo.x-b.fadeFrom.x) > neighbour.width*0.55,"reaches across the tile")
                expect(b.strength(at:0) > b.strength(at:0.5) && b.strength(at:0.5) > b.strength(at:1),"pigment weakens with distance")
                let arm = tide.arms[b.pink ? 0 : 1]
                let launch = arm.path.trimmedPath(from:0,to:Tide.front(b.delay)).currentPoint ?? .zero
                expect(hypot(launch.x-b.fadeFrom.x,launch.y-b.fadeFrom.y)<0.1*k,"no jump at the junction")
            }
        }
        expect(close(Tide.front(0.9),0.5) && close(Tide.front(1.8),1),"travel round frame")
        expect(close(tide.duration*(1.5/1.8)*(1.8/tide.duration),1.5),"drain time")
    }
  }
}
for n in [1,2,5] {
    let f = CGRect(x:12,y:6,width:65*n,height:65)
    let r = Reef(size:CGSize(width:f.width+24,height:77),vertical:false,tiles:[f],buttons:[],divider:nil)
    expect(r.tides[0].arms[0].distance > f.width,"folded length grows around face")
    expect(r.beds[0].rect.width >= f.width,"wide ends unobstructed")
}
let narrow = Reef(size:CGSize(width:77,height:142),vertical:true,tiles:[CGRect(x:3,y:24,width:71,height:69)],buttons:[],divider:nil)
let flat = narrow.beds[0].shape
// The preview's side clock and label occupy a centred area about 37 x 32 pt.
for dx:CGFloat in [-24,24] {
    for dy:CGFloat in [-26.5,26.5] {
        expect(flat.contains(CGPoint(x:58.5+dx,y:38.5+dy)),"side clock clearance")
    }
}
let empty = Reef(size:CGSize(width:90,height:77),vertical:false,tiles:[],buttons:[CGRect(x:51,y:6,width:30,height:30)],divider:nil)
expect(empty.tides.isEmpty && empty.controls.count == 1 && !empty.outline.isEmpty,"button alone")

