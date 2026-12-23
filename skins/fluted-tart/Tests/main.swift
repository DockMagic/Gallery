import SwiftUI

// Include the dimensions reported by the renderer before preview downsampling.
let samples: [(Double,Double,Bool)] = [
    (40,40,false),(45,45,false),(123,40,false),(172,40,false),(222,40,false),(225,45,false),
    (52,39,true),(52,51,true),(52,78,true),(62.82,46.82,true),
    (71,53,true),(71,69,true),(71,98,true),(71,107,true),
    (63,65,false),(196,65,false),(273,65,false),(353,65,false)
]
for (w,h,side) in samples {
    let pad = h > 60 ? 6.0 : 4.0
    let bar = side ? CGSize(width:w+6,height:576) : CGSize(width:1388,height:h+2*pad)
    let slot = CGRect(x:side ? 3:12,y:side ? 20:pad,width:w,height:h)
    let layout = Setting(slot:slot,bar:bar,side:side,index:2)
    let p = layout.plate
    expect(p.minY-2 >= 0 && p.maxY <= bar.height && p.minX >= 0 && p.maxX <= bar.width, "lift stays inside")
    let ray = Reflection(p.size)
    expect(abs(ray.position(0.5) - Double(p.width)/2)<0.00001, "preview is centered")
    let extent = ray.band/2 + ray.slope*Double(p.height)/2
    expect(ray.position(0)+extent < 0 && ray.position(1)-extent > p.width,"fully outside on both ends")
    if w >= 120 { expect((60...90).contains(ray.band),"wide band") }
    let axis = ray.halfAxis
    expect(abs(2.0*(Double(axis.x)+ray.slope*Double(axis.y)) - ray.band) < 0.001, "projected width")
    for k in 1...36 {
        let t = Double(k)/36
        expect(ray.position(t) > ray.position(Double(k-1)/36),"one forward pass")
        let margins = CurdMargins(layout, fraction:t)
        let center = slot.midY-p.minY
        expect(margins.top < center && margins.bottom > center,"middle excluded")
        if side && h <= 53 {
            let ringRadius = (h-10)/2
            expect(margins.top < center-ringRadius && margins.bottom > center+ringRadius,"no gloss on ring")
            expect(margins.pool.minY < margins.top && margins.pool.maxY > margins.bottom, "room for both halves")
        }
    }
    let rim = Rim(p.size,radius:layout.tart.radius)
    let arc = Double.pi*rim.r/2
    let half = rim.length/2
    let corners = [rim.sample(rim.r,0),rim.sample(p.width-rim.r,0),rim.sample(p.width,rim.r),rim.sample(p.width,p.height-rim.r),rim.sample(p.width-rim.r,p.height),rim.sample(rim.r,p.height),rim.sample(0,p.height-rim.r),rim.sample(0,rim.r)]
    let offsets = [0,rim.horizontal,rim.horizontal+arc,half-arc,half,half+rim.horizontal,half+rim.horizontal+arc,rim.length-arc]
    for k in offsets.indices {
        expect(abs(corners[k].s-offsets[k])<0.001 || abs(corners[k].s-offsets[k]-rim.length)<0.001,"tangent arc length")
        expect(abs(corners[k].depth)<0.001,"continuous contour")
    }
    if layout.tart.compact {
        let lip = layout.tart.cap*1.19
        expect(p.minY+lip < slot.minY+5 && p.maxY-2-lip > slot.maxY-5,"ring clears rim at rest and lift")
        if side {
            expect(lip <= 2,"wave included in two-point limit")
            expect(slot.minY+5 - (p.minY+lip) >= 3 && (p.maxY-2-lip) - (slot.maxY-5) >= 3,"three points of curd")
        }
    }
}
for gap in [3.0,4.0,4.5,5.0,6.0] {
    let slots = [CGRect(x:3,y:22,width:71,height:53), CGRect(x:3,y:75+gap,width:71,height:53)]
    let pair = slots.indices.map { Setting(slot:slots[$0],bar:CGSize(width:77,height:576),side:true,index:$0,slots:slots) }
    expect(pair[1].plate.minY-2-pair[0].plate.maxY >= 0.75,"separate raised neighbours")
}
expect(smooth(0) == 0 && smooth(1) == 1 && smooth(2) == 1, "finite lift")
