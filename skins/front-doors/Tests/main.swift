import Foundation

for side in [true,false] {
    for length in [45,55,62,65,71,88,110] {
        for scale in 1...5 {
            let tile = CGRect(x:3,y:5,width:side ? length : length*scale,height:side ? length*scale : length)
            let f = DoorFit(tile,side:side)
            let wide = !side && scale >= 2
            let bounds = tile.insetBy(dx:wide ? -2.5 : 0,dy:0)
            expect(bounds.contains(f.slab), "Frame stays within its allowance")
            if wide {
                expect(f.slab.minX <= tile.minX-2 && f.slab.maxX >= tile.maxX+2, "Extended trim")
            }
            expect(f.slab.contains(f.knob) && f.slab.contains(f.slot), "Hardware fits")
            expect(!f.slot.intersects(f.knob), "Separate fittings")
            expect(f.slot.midX == tile.midX && f.slot.midY > tile.midY, "Upright slot")
        }
    }
}
expect(lift(0) == 0 && lift(1) == 0 && lift(0.52) == 1, "Closed ends and open preview")
for i in 0...100 {
    expect((0...1).contains(lift(CGFloat(i)/100)), "Bounded travel")
}

for (width,height,side) in [(63,65,false),(81,62,true),(81,63,true),(45,45,false)] {
    let tile = CGRect(x:0,y:0,width:width,height:height)
    let fit = DoorFit(tile,side:side)
    expect(fit.compact, "Gauge uses a short flap")
    let ringRadius = min(tile.width,tile.height)*0.375
    expect(fit.slot.minY-fit.travel > tile.midY+ringRadius, "Open flap clears gauge")
}
for (width,height,side) in [(273,65,false),(353,65,false),(81,80,true)] {
    let fit = DoorFit(CGRect(x:0,y:0,width:width,height:height),side:side)
    expect(fit.travel > 6, "Full flap lifts past six points")
    expect(fit.slot.minY-fit.travel > fit.slab.midY, "Lift stays in lower half")
}

for width: CGFloat in [196,273,284,353] {
    let f = DoorFit(CGRect(x:0,y:0,width:width,height:65),side:false)
    let labels = [CGRect(x:6,y:17,width:73,height:30),
                  CGRect(x:width-58,y:17,width:52,height:30)]
    expect(f.fields.count == 2, "Pair of raised panels")
    for field in f.fields {
        expect(field.height > field.width && field.height >= f.slab.height*0.45, "Upright proportions")
        expect(!field.intersects(f.slot.insetBy(dx:-4,dy:-f.travel)), "Flap has room to lift")
    }
    for label in labels {
        let safe = label.insetBy(dx:-4,dy:-4)
        expect(f.slab.insetBy(dx:2.6,dy:3).contains(safe), "Plain face at ends")
        expect(!f.knob.insetBy(dx:-0.65,dy:-0.65).intersects(safe), "Rose clears label")
        expect(!f.fields.contains { $0.intersects(safe) }, "Mouldings clear label")
    }
}
