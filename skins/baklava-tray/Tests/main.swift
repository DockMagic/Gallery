import Foundation

for base in [28, 42, 64, 96] {
    for factor in 1...5 {
        for vertical in [true, false] {
            let width = vertical ? base : base * factor
            let height = vertical ? base * factor : base
            let r = CGRect(x:13, y:23, width:width, height:height)
            let rows = (0..<4).map { Cut.row(r,side:$0) }
            expect(rows.allSatisfy { !$0.isEmpty }, "Four decorated sides")
            expectEqual(rows[0].count, rows[2].count)
            expectEqual(rows[1].count, rows[3].count)
            let flow = SyrupFlow(r:r)
            for i in 0...100 {
                let t = Double(i)/100
                let pt = flow.position(t)
                expect(r.contains(pt), "Bead stays on tile")
                expect(!r.insetBy(dx:3.5,dy:3.5).contains(pt), "Bead follows border")
                let next = flow.position(t+1)
                expect(hypot(pt.x-next.x,pt.y-next.y)<0.001, "Continuous loop")
            }
            for row in rows {
                for (a,b) in zip(row,row.dropFirst()) {
                    let spacing = hypot(a.center.x-b.center.x,a.center.y-b.center.y)
                    expect(spacing-a.half-b.half > 1.4,"Dark gap between pastries")
                }
            }
            var previous = 0.0
            for cut in rows.joined() {
                expect(cut.phase > previous && cut.phase < 1, "Clockwise order")
                previous = cut.phase
                let bead = flow.position(cut.phase)
                expect(hypot(bead.x-cut.center.x,bead.y-cut.center.y)<1.1,"Wave alignment")
                expect(cut.heat(cut.phase-0.02)==0,"Bead leads gold")
                expect(cut.heat(cut.phase+0.04)>0.8,"Gold follows bead")
                expect(r.insetBy(dx:-1,dy:-1).contains(cut.diamond().boundingRect), "Inside rim")
                let clear = r.insetBy(dx:6.7,dy:6.7)
                for level in 0...3 {
                    let sheet = cut.diamond(cut.depth * CGFloat(level)/3).boundingRect
                    expect(!clear.intersects(sheet), "Layer clears content")
                    expect(r.insetBy(dx:-1,dy:-1).contains(sheet), "Layer inside rim")
                }
                expect(abs(cut.heat(cut.phase + 1) - 1) < 0.00001, "Wave repeats")
                expect(cut.heat(cut.phase + 0.5) == 0, "Opposite side cools")
            }
        }
    }
}
expect(Cut.row(.zero,side:0).isEmpty, "Empty frame")

func luminance(_ rgb: [Double]) -> Double {
    let values = rgb.map { pow(($0/255 + 0.055)/1.055, 2.4) }
    return values[0]*0.2126 + values[1]*0.7152 + values[2]*0.0722
}
// Upper bound on the glaze with shimmer, selection and hover together.
let background = luminance([135,72,25])
for ink in [[255.0,246,220],[255.0,223,173]] {
    let ratio = (luminance(ink)+0.05)/(background+0.05)
    print("Glaze contrast",ratio)
    expect(ratio > 4.5,"Cream text contrast")
}
