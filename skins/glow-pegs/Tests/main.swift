import Foundation
for width in [38,80,270,600] {
    for vertical in [true,false] {
        let rect = CGRect(x:3,y:3,width:vertical ? 50 : width,height:vertical ? width : 50)
        let dots = Pegs.ring(rect)
        var valid = true
        for (i,p) in dots.enumerated() {
            let next = dots[(i+1)%dots.count]
            let distance = hypot(p.x-next.x,p.y-next.y)
            valid = valid && distance > 5 && distance < 7 && rect.insetBy(dx:-0.01,dy:-0.01).contains(p)
        }
        expect(valid,"Regular spacing inside frame")
        expect(dots.map{$0.x}.max()! - dots.map{$0.x}.min()! > rect.width-1,"Full width")
        expect(dots.map{$0.y}.max()! - dots.map{$0.y}.min()! > rect.height-1,"Full height")
        expect(Pegs.brightness(0.1,0,dots.count,false) > Pegs.brightness(0.1,4,dots.count,false),"Sequential lighting")
        expectEqual(Pegs.brightness(1.8,dots.count-1,dots.count,false),1,"Ring completes")
    }
}
expectEqual(Pegs.brightness(0.325,0,30,true),0.5,"Half fade")
expectEqual(Pegs.brightness(0.7,0,30,true),0,"Off")
for i in 0..<10 {
    let values = (0...200).map { Pegs.level(Double($0)/10,i,3) }
    expect(values.min()! >= 0.739 && values.max()! > 0.99 && values.max()! <= 1,"Visible throughout cycle")
}
expectEqual(Pegs.lights.count,4,"Four peg colours")
for bottom in [true,false] {
    for count in [1,6,20] {
        for gap in [5,10,32] {
            let length = CGFloat(count*(70+gap))
            let size = bottom ? CGSize(width:length+90,height:77) : CGSize(width:90,height:length+75)
            let tiles = (0..<count).map { i -> CGRect in
                let offset = CGFloat(i*(70+gap))
                return bottom ? CGRect(x:12+offset,y:6,width:70,height:65)
                              : CGRect(x:3,y:24+offset,width:84,height:70)
            }
            let pin = bottom ? nil : CGRect(x:38,y:5,width:14,height:16)
            let add = bottom ? CGRect(x:length+36,y:6,width:30,height:30)
                             : CGRect(x:18,y:length+44,width:22,height:22)
            let gear = add.offsetBy(dx:bottom ? 0 : 32,dy:bottom ? 35 : 0)
            let divider = bottom ? CGRect(x:length+24,y:15,width:1,height:46)
                                 : CGRect(x:16,y:length+32,width:58,height:1)
            let controls = [pin,add,gear,divider].compactMap { $0 }
            let pics = Pegs.pictures(size:size,bottom:bottom,tiles:tiles,controls:controls,pin:pin,add:add,settings:gear)
            expect(pics.contains{$0.kind == 0} && pics.contains{$0.kind == 1},"End designs")
            if !bottom || (count > 1 && gap == 10) { expect(pics.contains{$0.kind == 2},"Teal arrow") }
            for pic in pics {
                expect(!(tiles+controls).contains{$0.intersects(pic.area)},"Clear of controls and plates")
                let radius = pic.diameter/2
                let safe = pic.area.insetBy(dx:radius,dy:radius)
                expect(pic.diameter >= 2.44 && pic.points.allSatisfy{safe.contains($0)},"Whole pegs")
                for (i,p) in pic.points.enumerated() {
                    expect(pic.points.dropFirst(i+1).allSatisfy{hypot(p.x-$0.x,p.y-$0.y)>pic.diameter+0.65},"Separate pegs")
                }
            }
        }
    }
}
