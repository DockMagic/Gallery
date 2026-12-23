for width: CGFloat in [40, 50, 171, 222, 350, 550] {
    let ends = CGFloat(600)...(600+width)
    for d in stride(from: CGFloat(0), through: 150, by: 1) {
        for x in [ends.lowerBound-d, ends.upperBound+d] {
            let distance = Breeze.distance(x, ends)
            expect(distance == d, "wave begins at both ends")
            let peak = Breeze.lift(distance, 0.32+d/190)
            expect(peak >= 0 && peak <= 6, "bounded lift")
            if d <= 86 { expect(peak > 5.99, "full wave") }
            if d == 100 { expect(peak > 2, "visible at 100 points") }
            if d >= Breeze.reach { expect(peak == 0, "short reach") }
            if peak > 0 { expect(distance + 25 < Breeze.patchRadius, "patch covers butt and shadow") }
            expect(Breeze.lift(distance, 0) == 0, "resting start")
            expect(Breeze.lift(distance, 1.36-0.08) == 0, "last course settles")
        }
    }
}
for side in [false,true] {
    for length: CGFloat in [40, 45, 50, 70, 171, 222] {
        let rect = CGRect(x:10,y:10,width:side ? 50 : length,height:side ? length : 40)
        let base = HatchFit(rect,side:side,control:false,amount:0)
        for step in -12...25 {
            let f = HatchFit(rect,side:side,control:false,amount:CGFloat(step)/25)
            expect(f.face == base.face, "stationary content area")
            expect(f.rim + min(0,f.flare) > 0, "flashing stays outside")
            if length == 40 { expect(f.face.contains(rect.insetBy(dx:side ? 2 : 0,dy:0)), "compact clearance") }
            if step > 0 {
                expect(f.shadow > base.shadow && f.lip > base.lip, "longer shadow and thicker edge")
            }
        }
    }
}
func luminance(_ n: Int) -> Double {
    func channel(_ x: Int) -> Double {
        let c = Double(x & 255)/255
        return c < 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4)
    }
    return 0.2126*channel(n>>16)+0.7152*channel(n>>8)+0.0722*channel(n)
}
for color in [0xfff6df,0xf3dfc5] {
    expect((luminance(color)+0.05)/(luminance(0x192023)+0.05) > 12, "high contrast")
}

let darkness = 1 - ButtShadow.alphas.reduce(1.0) { $0 * (1 - $1) }
expect((0.40...0.48).contains(darkness), "soft cedar contact shadow")
expect(ButtShadow.reach(6) < 4.4, "shadow leaves the next course visible")
for width: CGFloat in [90,171,222,550] {
    let tile = CGRect(x:10,y:4,width:width,height:40)
    let fit = HatchFit(tile,side:false,control:false,amount:1)
    expect(fit.taper + fit.flare >= 3.8, "clear trapezoid")
    expect(fit.rim - fit.taper >= 0.95, "top stays outside face")
    expect(fit.shadow >= 6, "extended soft shadow")
    expect(fit.face.maxY + fit.rim + fit.lip + fit.shadow + 0.25 <= 48, "shadow fits bottom margin")
}
