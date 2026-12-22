import Foundation

for i in 0...192 {
    let t = Double(i)/2
    expect(abs(Concrete.sun(t)) <= 0.52, "daylight range")
    expect(abs(Concrete.sun(t)-Concrete.sun(t+96)) < 0.00001, "smooth loop")
    expect(abs(Concrete.sun(t+0.5)-Concrete.sun(t)) < 0.018, "slow steps")
}
expect(Concrete.sun(24) - Concrete.sun(72) > 1, "light travels")
for depth: CGFloat in [32,50,58,100] {
    for length: CGFloat in [75,150,425,874,1850] {
        let n = Concrete.panels(length,depth)
        expect(n >= 1 && length/CGFloat(n) >= 70, "whole panels")
    }
}
let frames = [CGRect(x:0,y:0,width:50,height:50), CGRect(x:54,y:64,width:50,height:50)]
expectEqual(Concrete.seam(72,150,false,frames),52)
expectEqual(Concrete.seam(72,150,true,frames),57)
expectEqual(Concrete.seam(150,150,true,[]),150)
// Darkest base channel, maximum board shading, tile wash and daylight shadow.
let cement = 0.72 * (1 - 0.073)
let plate = cement * 0.78 + 0.22
for state in [0.0, 0.16, 0.21] {
    let channel = plate * (1-state) * 0.91
    let luminance = pow((channel+0.055)/1.055,2.4)
    expect((luminance+0.05)/0.05 >= 4.5, "black on tile floor")
}
