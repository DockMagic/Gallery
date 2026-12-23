for side in [true, false] {
    for size in [32.0, 40, 45, 52, 64, 80] {
        for n in 1...5 {
            let length = size * Double(n)
            let tile = CGRect(x:10,y:10,width:side ? size : length,height:side ? length : size)
            let b = Brick(tile,side:side)
            expect(b.outer.contains(b.inner), "Face fits inside the rim")
            expect(b.inner.contains(tile.insetBy(dx:6,dy:6)), "Content stays in the frost")
            expect(b.face.contains(CGPoint(x:tile.midX,y:tile.midY)), "Hover excludes centre")
            let positions = (0...80).map { b.travel(Double($0)/10) }
            expect(positions.allSatisfy { (0...1).contains($0) }, "Sweep stays in bounds")
            expect((positions.max() ?? 0) - (positions.min() ?? 1) > 0.99, "Full sweep")
        }
    }
}

for side in [false,true] {
    for size in [32.0,40,45,52,64,80] {
        for factor in 1...5 {
            let long = size * Double(factor)
            let b = Brick(CGRect(x:10,y:10,width:side ? size : long,height:side ? long : size),side:side)
            let r = b.outer
            let edges = [b.inner.minX-r.minX,r.maxX-b.inner.maxX,b.inner.minY-r.minY,r.maxY-b.inner.maxY]
            expect(edges.allSatisfy { abs($0-b.depth) < 0.001 }, "Uniform depth")
            for inset in [0.45,b.depth/2,b.depth-0.4,b.depth+1] {
                let points = [CGPoint(x:r.minX+inset,y:r.midY),CGPoint(x:r.maxX-inset,y:r.midY),
                              CGPoint(x:r.midX,y:r.minY+inset),CGPoint(x:r.midX,y:r.maxY-inset)]
                for p in points {
                    let lit = b.hoverOuter.contains(p) && !b.hoverInner.contains(p)
                    expect(lit == (inset == b.depth/2), "Only middle band can move")
                }
            }
        }
    }
}
for length in [25.0,45,80,172,874,1750] {
    for pitch in [4.5,5,6,7,9] {
        let n = Brick.count(length:length,pitch:pitch)
        let step = length/Double(n)
        expect(abs(step*Double(n)-length)<0.001,"Whole bricks fill the run")
        expect(abs(step/pitch-1)<0.2,"Bricks stay square")
    }
}

for span in [44.0,48,52,64,72,80,92,108,128] {
    let pitch = Brick.pitch(span)
    for center in [CGPoint(x:span/2,y:10),CGPoint(x:15,y:span/3)] {
        let block = Brick.square(center,pitch:pitch)
        expect((12...16).contains(block.width) && block.width == block.height, "Uniform wall and button squares")
        expect(block.midX == center.x && block.midY == center.y, "Control centre")
        expect(pitch - block.width == 4, "Grout width")
    }
}
