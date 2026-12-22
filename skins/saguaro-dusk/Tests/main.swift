import Foundation
for i in 0...360 {
    let t = Double(i)/6
    let a = Dusk.light(t)
    expect(a >= 0.64 && a <= 1 && abs(a-Dusk.light(t+6)) < 0.00001, "Six second twinkle")
}
expect(Dusk.light(0) > Dusk.light(3), "Visible variation")
for side in [false,true] {
    for n in [0,1,2,6,50] {
        for gap in [2,4,8,15] {
            var tiles = [CGRect]()
            for i in 0..<n {
                let x = CGFloat((60+gap)*i)
                tiles.append(side ? CGRect(x:3,y:x,width:42,height:60) : CGRect(x:x,y:3,width:60,height:42))
            }
            let length = CGFloat(max(0,n*(60+gap)-gap))
            let size = side ? CGSize(width:48,height:length) : CGSize(width:length,height:48)
            let plants = Dusk.plants(size:size,tiles:tiles,obstacles:[],side:side)
            expect(plants.isEmpty == (n<2 || gap<15 || side), "Skip tight spaces")
            expect(plants.count <= 4, "Sparse landscape")
            for p in plants {
                expect(!tiles.contains { p.intersects($0) }, "Clear tiles")
                expect(!Dusk.plants(size:size,tiles:tiles,obstacles:[p],side:side).contains { $0.intersects(p) }, "Skip controls")
            }
        }
    }
}
for side in [true,false] {
    for n in [1,6,50] {
        let length = CGFloat(n*64)
        let size = side ? CGSize(width:72,height:length+72) : CGSize(width:length+84,height:64)
        let tiles = (0..<n).map { i -> CGRect in
            let offset = CGFloat(i*64)
            return side ? CGRect(x:4,y:26+offset,width:64,height:60) : CGRect(x:8+offset,y:4,width:60,height:56)
        }
        let controls = side
            ? [CGRect(x:28,y:4,width:16,height:16),CGRect(x:14,y:length+36,width:44,height:22)]
            : [CGRect(x:length+16,y:12,width:2,height:40),CGRect(x:length+46,y:4,width:20,height:56)]
        let plants = Dusk.plants(size:size,tiles:tiles,obstacles:controls,side:side)
        expect(plants.count >= 2, "Use open space by controls")
        for p in plants {
            expect(p.height >= 1.64*p.width && p.width >= 9, "Upright and substantial")
            expect(CGRect(origin:.zero,size:size).contains(p), "Inside Dock")
            expect(!(tiles+controls).contains { $0.intersects(p) }, "Clear every occupied frame")
            expect(plants.filter { $0.intersects(p) }.count == 1, "Distinct plants")
        }
    }
}
func channels(_ hex:Int) -> [Double] {
    [16,8,0].map { Double((hex >> $0)&255)/255 }
}
func mix(_ base:[Double], _ color:Int, _ alpha:Double) -> [Double] {
    zip(base,channels(color)).map { $0*(1-alpha)+$1*alpha }
}
func luminance(_ rgb:[Double]) -> Double {
    func linear(_ x: Double) -> Double {
        if x <= 0.04045 { return x/12.92 }
        return pow((x+0.055)/1.055,2.4)
    }
    return 0.2126*linear(rgb[0])+0.7152*linear(rgb[1])+0.0722*linear(rgb[2])
}
var minimum = 100.0
for band in Dusk.sky {
    let plate = mix(channels(band),0x210F29,Dusk.veil)
    let hot = mix(mix(plate,0xFFB344,Dusk.heat),0xFFB344,0.07)
    for label in [0xFFF9EB,0xFFE5D7] {
        minimum = min(minimum,(luminance(channels(label))+0.05)/(luminance(hot)+0.05))
    }
}
print("Minimum modeled contrast",minimum)
expect(minimum >= 4.5,"Contrast on selected and hovered tile")
