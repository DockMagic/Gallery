import SwiftUI

for thickness: CGFloat in [5.4, 6.25, 9, 9.4] {
    for span: CGFloat in [45, 90, 225, 1400] {
        for vertical in [false,true] {
            let rect = CGRect(x:2,y:3,width:vertical ? 42 : span,height:vertical ? span : 42)
            let rope = Circuit(box:rect,width:thickness)
            expect(rope.count.isMultiple(of:2), "Alternating strands join")
            expect(rope.pitch > thickness*1.35 && rope.pitch < thickness*1.75, "Coil spacing")
            expect(rope.point(0) == CGPoint(x:rect.midX,y:rect.minY), "Top centre start")
            var worst: CGFloat = 0
            var distance: CGFloat = 0
            var previous = rope.point(0)
            for n in 1...2000 {
                let s = CGFloat(n)*rope.length/2000
                let p = rope.point(s)
                let next = rope.point(s+rope.length)
                worst = max(worst,hypot(next.x-p.x,next.y-p.y))
                distance += hypot(p.x-previous.x,p.y-previous.y)
                previous = p
            }
            expect(worst < 0.00001,"Continuous wrap")
            expect(abs(distance-rope.length) < 0.2,"Travel follows all four corners")
        }
    }
}

let track = Circuit(box:CGRect(x:0,y:0,width:280,height:69),width:9)
expect(track.travel(turn:1,press:0) == 2*track.pitch, "Two pitches on hover")
expect(track.travel(turn:0,press:1) == track.pitch/2, "Half pitch on press")
for i in 0..<track.count {
    expect(track.cherry(i,turn:0,press:0) == 0, "Fully unwound")
    expect(track.cherry(i,turn:1,press:0) == (i.isMultiple(of:2) ? 1 : 0), "Two interlocking strands")
}
expect(track.cherry(0,turn:0.5,press:0) == 1 && track.cherry(track.count-2,turn:0.5,press:0) == 0, "Mid-wind preview")

// Preview proportions, including the short ring between taller tiles.
let pin = CGRect(x:30,y:4,width:16,height:16)
let sideLayout = SlabLayout(bounds:CGRect(x:0,y:0,width:77,height:580),side:true,gauge:9.4,pin:pin)
let sideTiles = [CGRect(x:3,y:24,width:71,height:99),
                 CGRect(x:3,y:127,width:71,height:69),
                 CGRect(x:3,y:200,width:71,height:56),
                 CGRect(x:3,y:260,width:71,height:107)]
let bottomLayout = SlabLayout(bounds:CGRect(x:0,y:0,width:900,height:77),side:false,gauge:6.25,pin:nil)
let bottomTiles = [CGRect(x:12,y:6,width:196,height:65),
                   CGRect(x:218,y:6,width:273,height:65),
                   CGRect(x:501,y:6,width:63,height:65),
                   CGRect(x:574,y:6,width:74,height:65)]
for (layout,tiles,ringRadius) in [(sideLayout,sideTiles,20.0),(bottomLayout,bottomTiles,24.0)] {
    let loops = layout.tracks(tiles)
    let cuts = layout.cuts(loops)
    expect(cuts.count == tiles.count+1,"One continuous cut at each shared joint")
    for cut in cuts {
        expect(layout.bounds.contains(cut),"Cut stays on bar")
        let span = layout.side ? cut.width : cut.height
        expect(span > 0.65*77,"Cut spans most of the slab")
        if let seat = layout.pin {
            expect(cut.minY > seat.maxY + 7,"Clear weave below pin")
        }
    }
    for loop in loops {
        expect(loop.width == layout.gauge,"Same rope width on short and wide tiles")
        expect(layout.bounds.contains(loop.box.insetBy(dx:-loop.width/2,dy:-loop.width/2)),"Full rope inside canvas")
    }
    let ring = tiles[2]
    let inside = loops[2].box.insetBy(dx:layout.gauge/2,dy:layout.gauge/2)
    let margin = min(ring.midX-inside.minX,inside.maxX-ring.midX,ring.midY-inside.minY,inside.maxY-ring.midY)
    expect(margin >= ringRadius+8,"Eight points around ring without a cover")
}
