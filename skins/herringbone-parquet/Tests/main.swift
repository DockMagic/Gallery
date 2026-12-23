import Foundation

var cells = Set<String>()
for i in -12...12 {
    for j in -30...30 {
        for plank in Bond.pair(i,j) {
            for x in Int(plank.minX)..<Int(plank.maxX) {
                for y in Int(plank.minY)..<Int(plank.maxY) {
                    expect(cells.insert("\(x),\(y)").inserted, "No overlap")
                }
            }
        }
    }
}
for x in -24...24 {
    for y in -24...24 {
        expect(cells.contains("\(x),\(y)"), "No gaps")
    }
}
for side in [false,true] {
    for size in [32,40,45,51,80,110] {
        for n in 1...5 {
            let r = CGRect(x:0,y:0,width:side ? size : n*size,height:side ? n*size : size)
            let cut = Joinery(r,side:side)
            expect(cut.outer.contains(cut.panel), "Nested frames")
            expect(cut.panel.width > 0 && cut.panel.height > 0,"Positive face")
            let dx = cut.panel.minX-cut.outer.minX
            let dy = cut.panel.minY-cut.outer.minY
            expect(dx > 0 && dy > 0, "Four distinct mitred strips")
            if side {
                expect(r.contains(cut.outer) && abs(dx-dy)<0.001, "Equal side rails with 45 degree mitres")
            } else {
                expect(dx <= 1.351, "Thin bottom ends")
                expect(cut.panel.minX <= r.minX && cut.panel.maxX >= r.maxX, "Full four-point label margins")
            }
            let face = cut.panel.size
            for t: CGFloat in [0,0.5,1] {
                let line = Sweep(face,progress:t)
                let vx = line.b.x-line.a.x, vy = line.b.y-line.a.y
                func projection(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
                    ((x-line.a.x)*vx+(y-line.a.y)*vy)/(vx*vx+vy*vy)
                }
                if t == 0 { expect(projection(0,0)>1, "Starts outside") }
                if t == 1 { expect(projection(face.width,face.height)<0, "Ends outside") }
                if t == 0.5 { expect(abs(projection(face.width/2,face.height/2)-0.5)<0.001, "Crosses centre") }
            }
        }
    }
}
