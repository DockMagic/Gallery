import Foundation

expectEqual(Firing.heat(0),1)
expectEqual(Firing.heat(0.825),0.5)
expectEqual(Firing.heat(1.65),0)
expectEqual(Firing.heat(10),0)
for i in 1...165 {
    let t = Double(i)/100
    expect(Firing.heat(t) < Firing.heat(t-0.01),"continuous cooling")
}
expect(abs(Firing.shift(8.5)-27)<0.001,"warm limit")
expect(abs(Firing.shift(25.5)+27)<0.001,"cool limit")
expect(abs(Firing.shift(34))<0.001,"loop")
for i in 0...204 {
    let t = Double(i)/6
    expect(abs(Firing.shift(t)-Firing.shift(t+1/6))<0.84,"gentle hue steps")
}
expectEqual(Firing.glaze(3).x,255)
expectEqual(Firing.glaze(5).z,140)
expectEqual(Firing.glaze(8).y,236)
for length in [110,1450] {
    for size in [CGSize(width:length,height:48),CGSize(width:48,height:length)] {
        let images = Firing.texture(size)
        expectEqual(images.count,2)
        for image in images {
            expectEqual(image.width,Int(size.width*2))
            expectEqual(image.height,Int(size.height*2))
        }
    }
}
