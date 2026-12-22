import Foundation

for side in [true,false] {
    for length in [110.0, 420, 1800] {
        for depth in [36.0,50,74] {
            let size = side ? CGSize(width:depth,height:length) : CGSize(width:length,height:depth)
            let divider = side ? CGRect(x:6,y:length-32,width:depth-12,height:1) : CGRect(x:length-46,y:6,width:1,height:depth-12)
            var obstacles = [divider]
            if side { obstacles.append(CGRect(x:0,y:0,width:depth,height:18)) }
            if !side {
                obstacles.append(CGRect(x:length-32,y:depth-22,width:18,height:18))
            }
            let tile = side ? CGRect(x:3,y:18,width:depth-6,height:length-58) :
                              CGRect(x:6,y:4,width:length-62,height:depth-8)
            let field = Meadow(size:size,side:side,obstacles:obstacles,divider:divider,tiles:[tile])
            expect(field.ears.contains { $0.distant } && field.ears.contains { !$0.distant },"Two layers")
            if !side {
                expect(field.ears.contains { $0.root.x > divider.maxX },"Beyond divider")
                expect(field.limit == length,"Full horizon")
            }
            expect(!field.ears.isEmpty,"Wheat on short and long bars")
            for ear in field.ears {
                expect(abs(ear.angle(0,1)-ear.angle(0,0)) > 0.12,"Hover bows")
                var last = ear.angle(0,0)
                var movement = 0.0
                for frame in 1...96 {
                    let a = ear.angle(Double(frame)/8,0)
                    movement += abs(a-last)
                    expect(abs(a-last)<0.018,"Small sway per frame")
                    last = a
                }
                expect(movement>0.12,"Live breeze")
                expect((side ? ear.root.y : ear.root.x) < field.limit,"Inside bar")
                expect(!obstacles.contains { $0.contains(ear.root) },"Roots clear of controls")
                if side { expect(field.soil.contains(ear.root),"Side plant rooted") }
            }
        }
    }
}
func luminance(_ rgb:Int) -> Double {
    func channel(_ shift:Int) -> Double {
        let x = Double((rgb >> shift) & 255)/255
        return x < 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for ink in [0x311609,0x502608] {
    for honey in [0xffe6a1,0xffb613,0xe79743] {
        expect((luminance(honey)+0.05)/(luminance(ink)+0.05) > 4.5,"Text contrast")
    }
}
