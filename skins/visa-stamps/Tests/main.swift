for i in 0...200 {
    let t = Double(i)/100
    let p = StampPhase(active: true, elapsed: t)
    let q = StampPhase(active: false, elapsed: t)
    for v in [p.strength, p.gloss, Double(p.lift), q.strength] {
        expect(v >= 0 && v <= 1, "bounded phase")
    }
    if t >= 0.39 { expect(p.lift < 0.0001, "settled") }
    if t >= 1.30 { expect(p.gloss == 0 && p.strength > 0.8, "absorbed") }
    if t >= 0.64 { expect(q.strength == 0, "worn") }
}
let landing = StampPhase(active: true, elapsed: 0.17)
expect(landing.gloss == 1 && landing.strength == 1 && landing.lift == 0, "wet on impact")
expect(StampPhase(active: true, elapsed: 0.28).lift > 0.2, "brief rebound")
for side in [false,true] {
    for i in 0..<6 {
        for ratio in 1...5 {
            for size: CGFloat in [32,40,45,55,80] {
                let length = CGFloat(ratio)*size
                let r = CGRect(x: 4, y: 4, width: side ? size : length, height: side ? length : size)
                let m = StampLayout(tile:r, side:side,index:i)
                expect(m.outer.contains(m.inner) && !m.inner.isEmpty, "two distinct outlines")
                let drift = abs(m.angle)*max(r.width,r.height)/2
                expect(drift < 0.80 && drift > 0, "limited tilt")
                if !side {
                    expect(m.inner.minX + drift + 0.585*m.scale < r.minX+4, "left clearance")
                    expect(m.inner.maxX - drift - 0.585*m.scale - 0.53 > r.maxX-4, "right clearance while wet")
                }
            }
        }
    }
}
