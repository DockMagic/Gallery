for side in [false,true] {
    for length in [80.0,225,950,2000] {
        for breadth in [48.0,64,96] {
            let f = Fold(length:length,breadth:breadth,side:side)
            expect(f.reach == 19, "nineteen point taper")
            expect(f.inset(0) == f.inset(length), "symmetric ends")
            expect(f.inset(19) == 0 && f.inset(length-19) == 0, "full breadth")
            expect(!f.outline.isEmpty && !f.paths().0.isEmpty, "outline and layers")
            for x in stride(from:0.0, through:length, by:1.5) {
                let a = f.map(x,0)
                let b = f.map(x,breadth)
                let span = side ? b.x-a.x : b.y-a.y
                expect(abs(span-(breadth-2*f.inset(x))) < 0.00001, "taper compresses layers")
                for y in stride(from:-17.0,through:100.0,by:17.0) {
                    let p = f.point(x,y)
                    expect(p.x.isFinite && p.y.isFinite && (side ? p.y : p.x) == x, "finite rotated grain")
                }
            }
        }
    }
}

for side in [false,true] {
    for width in [45.0,90,225] {
        func frame(_ x: Double, _ span: Double) -> CGRect {
            side ? CGRect(x:4,y:x,width:45,height:span) : CGRect(x:x,y:4,width:span,height:45)
        }
        for gap in [3.0,6,10] {
            let next = 12+width+gap
            let stop = next+width
            var f = Fold(length:stop+72,breadth:53,side:side)
            f.locateEyes([frame(12,width),frame(next,width)],add:frame(stop+36,16))
            expect(abs(f.endEye*f.scale-stop-18)<0.001,"end knot centered before controls")
            expect(f.seams.count == (gap < 5 ? 0 : 1),"narrow seams skipped")
            expect(f.seamEyes(1).isEmpty == (gap < 5),"corner knot drawn when space allows")
            let eye = f.heart(6.8).boundingRect
            expect((side ? eye.minY : eye.minX) > stop,"eye clear of last plate")
            expect((side ? eye.maxY : eye.maxX) < stop+36,"eye clear of controls")
        }
    }
}

for side in [false,true] {
    for span in [45.0,90,225] {
        func rect(_ start: Double) -> CGRect {
            side ? CGRect(x:10,y:start,width:45,height:span) : CGRect(x:start,y:10,width:span,height:45)
        }
        let tile = rect(300)
        let halo = Heat.halo(tile,excluding:[tile])
        expect(halo.boundingRect == tile.insetBy(dx:-10,dy:-10),"halo extends ten points")
        expect(!halo.contains(CGPoint(x:tile.midX,y:tile.midY)),"content stays cool")
        for gap in [4.0,6,10,14] {
            let next = rect(300+span+gap)
            let prev = rect(300-span-gap)
            let region = Heat.halo(tile,excluding:[tile,next,prev])
            for neighbor in [next,prev] {
                let frame = Heat.window(neighbor,2.8)
                for i in 0...120 {
                    let t = Double(i)*Double.pi/60
                    let p = CGPoint(x:tile.midX+Double(tile.width/2+9)*cos(t),
                                    y:tile.midY+Double(tile.height/2+9)*sin(t))
                    if frame.contains(p) { expect(!region.contains(p),"neighbor bevel stays cold") }
                }
            }
            let hot = CGPoint(x:tile.midX,y:tile.minY-1)
            expect(region.contains(hot),"heat begins near edge")
        }
    }
}
