import SwiftUI
let sizes:[(Int,Int,Bool,Double,Double)] = [(63,65,false,3.72,4.02),(71,63,true,1.22,1.52),(71,69,true,1.22,1.52),(71,98,true,1.22,1.52),(71,82,true,1.22,1.52),(353,65,false,3.72,4.02),(45,45,false,3.72,3.0),(225,45,false,3.72,3.0)]
func clearance(_ f:LeafSpace, _ x:CGFloat,_ y:CGFloat) -> CGFloat {
    let a = f.arc(end:1,flank:1,outer:false)
    let point = f.point(x,y)
    let dist = (0...300).map { i in span(a.at(CGFloat(i)/300),point) }.min() ?? 0
    return f.outline(outer:false).contains(point) ? dist : -dist
}
for (w,h,vertical,dx,dy) in sizes {
    let r = CGRect(x:0,y:0,width:w,height:h)
    let f = LeafSpace(rect:r, vertical:vertical, extensionAtTip:dx, extensionAtSide:dy)
    let a = f.arc(end:1,flank:1,outer:false)
    let b = f.arc(end:1,flank:1,outer:true)
    let outside = f.outline(outer:true)
    let distances = (0...80).map { index -> CGFloat in
        let p = a.at(CGFloat(index)/80)
        let d = (0...180).map { span(p, b.at(CGFloat($0)/180)) }.min() ?? 0
        return outside.contains(p) ? d : -d
    }
    let radii = (0...100).map { span(f.point(0,0), a.at(CGFloat($0)/100)) }
    let tissue = Tissue(size:r.size, vertical:vertical)
    let leaf = Leaf(f, seed:1, tissue:tissue)
    expect(f.half-f.innerHalf >= 5,"midrib depth")
    expect((distances.min() ?? 0)>1,"separate outlines")
    expect(!leaf.stem.isEmpty && !leaf.ribs.isEmpty,"midrib and laterals")
    if w == 63 || (vertical && h == 63) || w == 45 {
        let gauge = vertical ? 20.0 : Double(w)/2 - 8
        expect((radii.min() ?? 0) > gauge + 3,"gauge clears the lace")
    }
    if w == 71 && h == 69 { expect(clearance(f,13.6,18.25)>5,"side label") }
    if w == 71 && h == 82 { expect(clearance(f,18,21)>2.5,"chart") }
    guard let reach = b.points.dropFirst(24).first else {
        expect(false,"missing shoulder")
        continue
    }
    let taper = span(reach, f.point(f.half,vertical ? reach.x-r.midX : reach.y-r.midY))
    let gap = (vertical ? 5.0 : 10.0)-2*dx-1.18
    expect((1...2).contains(gap),"cream between points")
    if !f.compact {
        expect((11.99...16.01).contains(taper),"12–16 pt taper")
        if !vertical {
            let clearanceAtInset = clearance(f, r.width/2-8,r.height*0.23)
            expect(clearanceAtInset > 4,"plain face at 8 pt inset")
        }
    }
    let x = b.points.map { vertical ? $0.y : $0.x }
    expect(zip(x,x.dropFirst()).allSatisfy { $0 >= $1 },"continuous taper, no nib")
    let crossing = leaf.cells.filter { cell in
        let bounds = cell.shape.boundingRect
        let range = vertical ? bounds.minY...bounds.maxY : bounds.minX...bounds.maxX
        return range.contains(vertical ? r.midY : r.midX)
    }
    expect(crossing.count > 1,"polygons span centre")
    for press in [true,false] {
        let wave = Seep(pressed:press)
        let mid = leaf.cells.map { wave.progress(at:wave.travel/2,arrival:$0.arrival) }
        expect(mid.contains(0) && mid.contains(1), "front spans wet and dry cells")
        expect(mid.contains { $0>0 && $0<1 }, "partly wet cells at front")
        expect(leaf.cells.allSatisfy { abs(wave.progress(at:wave.travel,arrival:$0.arrival) - 1) < 0.0001 }, "reaches centre")
        expect(wave.opacity(at:wave.duration) == 0, "ends at clear")
        expect(abs(wave.opacity(at:wave.travel+wave.fade/2)-0.5)<0.0001,"fade halfway")
        expect(leaf.cells.filter { $0.arrival == 0 }.count >= 4,"four simultaneous fronts")
        expect(leaf.cells.allSatisfy { $0.radius > 0 && $0.arrival >= 0 && $0.arrival <= 1 }, "safe cell bounds")
        expect(abs(wave.progress(at: wave.fill/2,arrival:0)-0.5) < 0.001,"liquid spreads halfway across first cell")
    }
    expect(a.points.allSatisfy { outside.contains($0) },"contours nest")
}
for vertical in [false,true] {
    let tissue = Tissue(size:CGSize(width:250,height:78),vertical:vertical)
    let diameters = tissue.polygons.map { polygon -> CGFloat in
        let v = polygon.vertices
        var area:CGFloat = 0
        for i in 0..<v.count {
            let a = v[i], b = v[(i+1)%v.count]
            area += a.x*b.y - a.y*b.x
        }
        return sqrt(abs(area)*2 / .pi)
    }
    let count = diameters.filter { (3...6).contains($0) }.count
    expect(count*10 > diameters.count*9,"fine polygon mesh")
}
