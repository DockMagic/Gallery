import Foundation

for side in [true,false] {
    for count in [1,2,6,30] {
        let tiles = (0..<count).map { i -> CGRect in
            let u = CGFloat(i)*56+18
            return side ? CGRect(x:2,y:u,width:52,height:52) : CGRect(x:u,y:4,width:52,height:40)
        }
        let gaps = Leather.gaps(tiles,side:side)
        expectEqual(gaps.count,count-1)
        for gap in gaps {
            expect(!tiles.contains(where: { $0.intersects(gap) }),"Clear tooling")
        }
        for r in tiles {
            let mark = Leather.outline(r.insetBy(dx:0.8,dy:0.8)).boundingRect
            expect(mark.width > r.width*0.9 && mark.height > r.height*0.9,"Full impression")
        }
    }
}
expect(Leather.gaps([CGRect(x:0,y:0,width:20,height:40),CGRect(x:22,y:0,width:20,height:40)],side:false).isEmpty,"Skip narrow gaps")
expect(Leather.settle > 0.1 && Leather.release > Leather.settle && Leather.release < 0.5,"Gentle return")
func luminance(_ rgb:[Double]) -> Double {
    func linear(_ x:Double) -> Double { pow((x/255.0+0.055)/1.055,2.4) }
    return linear(rgb[0])*0.2126 + linear(rgb[1])*0.7152 + linear(rgb[2])*0.0722
}
let plate = zip([229.0,152,80],[48.0,16,0]).map { $0.0*0.47+$0.1*0.53 }
for cream in [[255.0,246,220],[255.0,229,189]] {
    let ratio = (luminance(cream)+0.05)/(luminance(plate)+0.05)
    print(ratio)
    expect(ratio >= 4.5,"Cream contrast")
}

for length: CGFloat in [120,420,872,1800] {
    expect(Leather.sheen(0,length:length)! < 0,"Start off strap")
    expect(abs(Leather.sheen(6,length:length)! - length/2) < 0.001,"Centre of sweep")
    expect(Leather.sheen(11.9,length:length)! > length,"Exit")
    expect(Leather.sheen(12,length:length) == nil && Leather.sheen(31.9,length:length) == nil,"Rest")
    expectEqual(Leather.sheen(32,length:length),Leather.sheen(0,length:length))
    for side in [true,false] {
        let bounds = CGRect(x:0,y:0,width:side ? 56 : length,height:side ? length : 48)
        let first = side ? CGRect(x:2,y:18,width:52,height:72) : CGRect(x:8,y:4,width:76,height:40)
        let box = Leather.buckle(bounds,side:side,occupied:[first])
        expect(bounds.contains(box) && !box.intersects(first),"Buckle clearance")
        expect(side ? box.width >= bounds.width*0.85 : box.height >= bounds.height*0.85,"Full strap")
        if side {
            let pin = CGRect(x:22,y:3,width:12,height:12)
            let margin = Leather.railWidth(box,pin:pin)+0.5
            expect(box.insetBy(dx:margin,dy:margin).contains(pin),"Clear pin")
        }
    }
}
let lit = zip([229.0,152,80],[255.0,223,158]).map { $0.0*0.83+$0.1*0.17 }
let litPlate = zip(lit,[48.0,16,0]).map { $0.0*0.47+$0.1*0.53 }
expect((luminance([255,229,189])+0.05)/(luminance(litPlate)+0.05) >= 4.5,"Secondary text in sheen")
