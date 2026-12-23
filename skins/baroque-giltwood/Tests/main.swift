import Foundation

func near(_ a: CGPoint, _ b: CGPoint) -> Bool {
    hypot(a.x-b.x, a.y-b.y) < 0.00001
}

func verify(_ tile: CGRect, side: Bool) {
    let normal = GalleryFrame(tile,side:side,hover:false,down:false)
    let active = GalleryFrame(tile,side:side,hover:true,down:false)
    let down = GalleryFrame(tile,side:side,hover:true,down:true)
    expect(active.outer.contains(normal.outer), "Hover projects the frame outward")
    expect(normal.outer.contains(down.outer) && !down.raised, "Press sets the frame back")
    expect(active.face == normal.face && down.face == normal.face, "Stable canvas")
    expect(normal.corner*2 <= min(tile.width,tile.height), "Curls fit short edge")
    for f in [normal,active,down] {
        expect(f.outer.contains(f.track) && f.track.contains(f.face), "Moulding surrounds canvas")
        if !side && tile.width >= 2*tile.height {
            expect(abs(f.face.minX - tile.minX - 2) < 0.1 &&
                   abs(tile.maxX - f.face.maxX - 2) < 0.1, "Four clear points inside a six-point label inset")
        }
    }
    let r = active.track
    let start = CGPoint(x:r.minX,y:r.maxY)
    expect(near(active.wick(0), start) && near(active.wick(1), start), "Closed path")
    expect(near(active.wick(0.5), CGPoint(x:r.maxX,y:r.minY)), "Preview lights upper right")
    let perimeter = 2*(r.width+r.height)
    expect(near(active.wick(r.height/perimeter), CGPoint(x:r.minX,y:r.minY)), "First bend")
    var last = start
    var length = 0.0
    var clear = true
    for step in 1...256 {
        let p = active.wick(Double(step)/256)
        clear = clear && active.outer.contains(p) && !active.face.contains(p)
        length += abs(last.x-p.x) + abs(last.y-p.y)
        last = p
    }
    expect(clear, "Candle stays on the moulding")
    expect(abs(length-perimeter) < 0.00001, "Exactly one lap")
    expect(active.duration >= 2 && active.duration <= 4.6, "Bounded animation time")
    let entered = 12345.0
    let lap = active.duration
    expect(active.candleProgress(at: entered, since: nil) == 0, "First tick starts a new hover")
    let midpoint = active.candleProgress(at: entered + lap/2, since: entered)
    expect(near(active.wick(midpoint), active.wick(0.5)), "Live midpoint matches the preview")
    expect(active.candleProgress(at: entered + lap + 0.05, since: entered) == 1,
           "The first tick past the end stops the animation")
    expect(active.candleProgress(at: entered + 10*lap, since: entered) == 1,
           "Holding the pointer still never wraps the gleam")
}

for h in [32.0, 40, 45, 46.815789, 53, 65, 71, 95, 120] {
    for factor in 1...5 {
        verify(CGRect(x:12,y:6,width:h*Double(factor),height:h),side:false)
        verify(CGRect(x:3,y:24,width:h+16,height:h*Double(factor)),side:true)
    }
}
for h in [53.0,69,82,98,107] {
    verify(CGRect(x:3,y:24,width:71,height:h),side:true)
}

expect(Gilding.corners.count == 4 && Gilding.corners.allSatisfy { $0 != nil }, "All corner stamps")
expect(Gilding.runs.count == 4 && Gilding.runs.allSatisfy { $0 != nil }, "All fluted strips")
