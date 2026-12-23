// Sample the actual cut path, including the inner half of the gold stroke.
// Test envelopes correspond to the gauge and type in the layout preview.
func distance(_ shape: Paper, _ box: CGRect) -> CGFloat {
    var value: CGFloat = 1000
    var prev = CGPoint.zero, start = CGPoint.zero
    shape.perimeter.forEach { el in
        var cur: CGPoint
        switch el {
        case .move(to:let p): prev=p; start=p; return
        case .line(to:let p): cur=p
        case .closeSubpath: cur=start
        default: return
        }
        for i in 0...40 {
            let f = CGFloat(i)/40
            let x = prev.x + f*(cur.x-prev.x), y = prev.y + f*(cur.y-prev.y)
            let dx = max(0,box.minX-x,x-box.maxX), dy = max(0,box.minY-y,y-box.maxY)
            value = min(value,hypot(dx,dy)-0.875)
        }
        prev=cur
    }
    return value
}

for side in [false, true] {
  for (w,h) in ( side ? [(71,53),(71,69),(71,98),(71,107),(71,82)] : [(45,45),(63,65),(196,65),(225,45),(325,65)]) {
    let size = CGSize(width:w, height:h)
    var smallest: CGFloat = 100
    for i in 0...30 {
       for press:CGFloat in [0,0.5,1] {
         let p = Paper(size:size,side:side,seed:0,phase:CGFloat(i)/30,press:press,held:false)
         var d:CGFloat = 0
         if p.compact {
           let r:CGFloat = side ? 20 : w==45 ? 16.2 : 23
           d=distance(p,CGRect(x:p.w/2,y:p.h/2,width:0,height:0))-r
         } else if side {
           let b = p.turned ? CGRect(x:20,y:14,width:p.w-40,height:p.h-28) : CGRect(x:17,y:21,width:37,height:31)
           d=distance(p,b)
         } else {
           let b = CGRect(x:7,y:p.h*0.277,width:p.w-14,height:p.h*0.446)
           d=distance(p,b)
         }
         smallest=min(d,smallest)
       }
    }
    let minimum: CGFloat = side || w <= h ? 8 : 5
    expect(smallest >= minimum, "Clearance for \(size)")
  }
}

for (at, goal) in [(0.0,0.0),(0.3,5.0),(0.4,8.0),(0.51,8.0),(1.0,0.0)] {
    expect(abs(Snap(progress:at).pull - goal) < 0.001, "End travel at \(at)")
}
for frame in 0...60 {
    let event = Snap(progress: CGFloat(frame)/60)
    expect((0...8).contains(event.pull), "Pull stays in range")
    expect((0...1).contains(event.burst), "Paper flight stays in range")
}
expect(Snap(progress:0.34).burst == 0, "Flecks launch after tension")
expect(Snap(progress:0.95).burst == 1, "Flecks finish before closure")

for side in [false,true] {
    let sheet = Foil(length: 1400, breadth:77, side:side)
    let second = Foil(length: 1400, breadth:77, side:side)
    expect(sheet.facets.count > 1900, "Point-sized mesh covers the bar")
    let lengths = sheet.facets.map { hypot($0.b.x-$0.a.x,$0.b.y-$0.a.y) }
    let typical = lengths.sorted()[lengths.count/2]
    expect((6...14).contains(typical), "Median crease is within the intended range")
    expect(sheet.glints.map(\.point) == second.glints.map(\.point), "No sliding during redraws")
    expect(sheet.glints.contains { $0.size < 2 }, "White pinpoints")
    expect(sheet.glints.contains { $0.size > 3 }, "Four-point glints")
    let wrapper = Wrapper(length:1400, breadth:77, side:side)
    expect(wrapper.waist == 38.5, "Neck is half the breadth")
    expect(min(wrapper.first,wrapper.last)-wrapper.tieWidth/2-1 >= 16, "Full span to outer pleat")
    for glint in sheet.glints where wrapper.sparkleZone.contains(glint.point.x) {
        let powers = (0...100).map { glint.intensity(CGFloat($0)/10) }
        expect((powers.max() ?? 0) > 0.99 && (powers.min() ?? 1) < 0.01, "Glint catches and loses the light")
        expect(sheet.bounds.contains(glint.highlight.boundingRect.insetBy(dx:-0.7,dy:-0.7)), "Complete glint")
    }
    for s in [CGSize(width:45,height:45), CGSize(width:71,height:69),
              CGSize(width:71,height:98),CGSize(width:325,height:65)] {
        let rest = Paper(size:s,side:side,seed:1,phase:0,press:0,held:false)
        let open = Paper(size:s,side:side,seed:1,phase:0.51,press:0,held:false)
        let closed = Paper(size:s,side:side,seed:1,phase:1,press:0,held:false)
        for end in 0...1 {
            for reverse in [true,false] {
                let a = rest.lip(0,reverse:reverse,end:end)
                let b = open.lip(0,reverse:reverse,end:end)
                expect(abs(a.x-b.x-8)<0.001,"Free rim travels eight points")
                expect(abs(open.twist*180 / .pi - 22)<0.001,"Peak twist")
                expect(a == closed.lip(0,reverse:reverse,end:end),"Rim returns")
            }
        }
    }
}
