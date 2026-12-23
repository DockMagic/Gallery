import SwiftUI
for (w,h,side) in [(45,45,false),(63,65,false),(196,65,false),(273,65,false),(225,45,false),(353,65,false),(71,53,true),(71,69,true),(71,107,true),(45,60,true)] {
    let rect = CGRect(x:0, y:0, width:w, height:h)
    let stone = Stone.plate(rect,side:side,seed:1)
    let start = stone.site(0,-1,0).p
    let end = stone.site(1,1,0).p
    expect(abs(start.x-stone.box.minX)<0.01 && abs(start.y-rect.midY)<0.01, "left origin")
    expect(abs(end.x-stone.box.maxX)<0.01 && abs(end.y-rect.midY)<0.01, "right end")
    let mid = stone.site(0.5,1,0).p
    expect(abs(mid.x-rect.midX)<0.01 && abs(mid.y-stone.box.maxY)<0.01, "press midpoint")
    var error:CGFloat = 0
    var continuous = true
    let inner = stone.path(stone.metal)
    let reserve = stone.reserve
    for s:CGFloat in [-1,1] {
        var last = start
        for i in 1...360 {
            let p = stone.site(CGFloat(i)/360,s,0).p
            let distance = hypot(p.x-last.x,p.y-last.y)
            error = max(error,abs(distance - stone.half/360))
            last = p
            let lip = stone.site(CGFloat(i)/360,s,0.6).p
            if inner.contains(lip) || reserve.contains(lip) { continuous = false }
        }
    }
    expect(continuous,"continuous bezel outside cream reserve")
    expect(error < 0.002,"even travel at corners")
    if let r = stone.gaugeRadius {
        let dial = w == 63 ? 48.0 : side ? 40.0 : 30
        expect(r - dial/2 >= 8, "gauge padding")
        expect(stone.thin > 2*r, "contained dial")
    } else if !side {
        expect(stone.reserve.boundingRect.minX <= 1.01, "at least 5pt from text inset 6")
    } else if h == 69 {
        expect(16-stone.reserve.boundingRect.minX >= 8, "side time padding")
    }
    var maxDelta:CGFloat = 0
    for i in -720...720 {
        let d = CGFloat(i)/360 * stone.half
        let a = stone.along(d, inset: 1.3)
        let b = stone.along(d-2*stone.half, inset: 1.3)
        maxDelta = max(maxDelta, hypot(a.p.x-b.p.x, a.p.y-b.p.y))
    }
    expect(maxDelta < 0.001, "wraps inclusions at either end")
    let over = stone.along(stone.half + 0.01, inset: -2)
    let under = stone.along(stone.half - 0.01, inset: -2)
    expect(hypot(over.p.x-under.p.x, over.p.y-under.p.y) < 0.03 && cos(over.angle-under.angle) > 0.999, "crossing at right end")
}
func luma(_ r: Double, _ g: Double, _ b: Double) -> Double {
    func linear(_ x: Double) -> Double { pow((x+0.055)/1.055,2.4) }
    return linear(r)*0.2126 + linear(g)*0.7152 + linear(b)*0.0722
}
for text in [luma(0.20,0.14,0.21),luma(0.36,0.28,0.36)] {
    let contrast = (luma(1,250/255,242/255)+0.05)/(text+0.05)
    print("contrast",contrast)
    expect(contrast > 7,"ink on ivory")
}
expect(Fire.allCases == [.green, .blue, .orange], "three fire colours only")
for (i,fire) in Fire.allCases.enumerated() {
    let (colour,energy) = Fire.tilt(CGFloat(i))
    expect(colour == fire && energy == 1, "full fire at each main position")
}

