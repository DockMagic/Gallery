import SwiftUI
expectEqual(Linen.swatch.width,512)
expectEqual(Linen.swatch.height,512)
var peak = 0.0
for tick in 0...1800 {
    let t = Double(tick)/3
    let x = Linen.drift(t)
    peak = max(peak,abs(x))
    expect(abs(x) <= 26,"bounded sunlight")
    expect(abs(x-Linen.drift(t+1.0/3)) < 0.62,"gentle steps")
}
expect(peak > 20,"light travels")
func luminance(_ color:Color) -> Double {
    let c = color.resolve(in:EnvironmentValues())
    return Double(c.linearRed)*0.2126 + Double(c.linearGreen)*0.7152 + Double(c.linearBlue)*0.0722
}
for color in [Linen.ink,Linen.secondary] {
    let contrast = (luminance(Color(red:0.76,green:0.68,blue:0.57))+0.05)/(luminance(color)+0.05)
    print(contrast)
    expect(contrast >= 4.5,"shadow contrast")
}
MainActor.assumeIsolated {
for length in [124.0, 1650.0] {
    for side in [true,false] {
        let size = side ? CGSize(width:48,height:length) : CGSize(width:length,height:48)
        let canvas = Canvas { g,s in
            Linen.fabric(&g,s,side,side ? CGRect(x:18,y:4,width:12,height:12) : nil)
            Linen.sun(&g,s,21)
            Linen.press(&g,CGRect(x:5,y:7,width:38,height:38),true,false)
        }.frame(width:size.width,height:size.height)
        let renderer = ImageRenderer(content:canvas)
        let img = renderer.cgImage
        expect(img?.width == Int(size.width) && img?.height == Int(size.height),"cloth size")
    }
}
}
