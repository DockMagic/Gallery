for depth in [CGFloat(26), 40, 51, 90] {
    for length in stride(from: CGFloat(15), through: 1800, by: 3) {
        let n = Kiln.count(length,depth)
        let pitch = length/CGFloat(n)
        expect(n >= 1 && abs(pitch*CGFloat(n)-length) < 0.001,"Full coverage")
        expect(min(pitch,depth) >= 15,"Whole flower fits")
    }
}
expect(Kiln.flip(0) == 1 && Kiln.flip(0.5) < 0.001 && Kiln.flip(1) == 1,"Two faces and narrow midpoint")
expect(Kiln.sun(0) == 0 && Kiln.sun(1.8) == 0.5 && Kiln.sun(3.61) == nil && Kiln.sun(8) == 0,"Sweep and rest")
func luminance(_ r:Double,_ g:Double,_ b:Double) -> Double {
    func linear(_ x:Double) -> Double { x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4) }
    return 0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
}
let ink = luminance(0.09,0.2,0.37)
let ground = luminance(0.68,0.86,1)
let blue = luminance(0.015,0.18,0.65)
print("Contrast on reverse", (ground+0.05)/(ink+0.05))
expect((ground+0.05)/(ink+0.05) > 4.5 && blue < ground,"Navy on glaze")
func darkest(_ ground:Double,_ pigment:Double,_ press:Double) -> Double {
    let mixed = ground*(1-0.24)+pigment*0.24
    return mixed*0.91+press*0.09
}
let pressed = luminance(darkest(0.68,0.015,0.13),darkest(0.86,0.18,0.48),darkest(1,0.65,0.83))
print("Secondary on pressed pigment",(pressed+0.05)/(ink+0.05))
expect((pressed+0.05)/(ink+0.05) >= 4.5,"Painted contrast")
expect(Kiln.impressions(78,41,side:true) == 1,"One centered side weather motif")
expect(Kiln.impressions(170,35,side:false) == 5,"Wide horizontal face")
for depth in stride(from: CGFloat(24),through:140,by:1) {
    let band = Kiln.band(depth)
    let middle = depth-2*band
    expect(band >= 3 && middle >= depth*0.72,"Border leaves room for content")
    for side in [false,true] {
        for length in stride(from: CGFloat(20),through:1200,by:17) {
            let n = Kiln.impressions(length,middle,side:side)
            expect(min(length/CGFloat(n),middle) >= 11,"Motifs fit short and long faces")
        }
    }
}
