import Foundation
for side in [true,false] {
    for length in [110, 420, 1600] {
        let size = side ? CGSize(width:56,height:length) : CGSize(width:length,height:56)
        let scene = Landscape(size:size,side:side)
        expect(abs(scene.pitch * CGFloat(scene.rows) - size.height)<0.001,"rows cover bar")
        var bounded = true
        for row in 0..<scene.rows {
            for layer in 0...2 {
                for x in 0...Int(size.width) {
                    let h = scene.height(CGFloat(x),row,layer)
                    bounded = bounded && h >= 0 && h < scene.pitch
                }
            }
        }
        expect(bounded,"ridges stay in scene")
        var calm = true
        for i in 0...500 {
            let t = Double(i)/6
            let x = scene.drift(t,2)
            calm = calm && abs(x)<=scene.unit*0.33 && abs(scene.drift(t+1/6,2)-x)<0.28
            calm = calm && abs(scene.drift(t+2*Double.pi/0.087,2)-x)<0.0001
        }
        expect(calm,"mist loops smoothly every 72 seconds")
    }
}
func luminance(_ rgb:[Double]) -> Double {
    zip(rgb,[0.2126,0.7152,0.0722]).map { pow(($0+0.055)/1.055,2.4)*$1 }.reduce(0,+)
}
let light = [0.986,0.956,0.871]
let dark = [0.065,0.15,0.255]
let red = [0.78,0.17,0.105]
let pressed = (0...2).map { i -> Double in
    let wash = light[i]*0.65 + dark[i]*0.35
    return wash*0.84 + red[i]*0.16
}
for color in [dark,[0.10,0.19,0.28]] {
    for bg in [light,pressed] {
        let ratio = (luminance(bg)+0.05)/(luminance(color)+0.05)
        print(ratio)
        expect(ratio >= 4.5,"paper and pressed contrast")
    }
}

for side in [true,false] {
    for gap in [4,8,14,24] {
        func frame(_ start: Int) -> CGRect {
            side ? CGRect(x:4,y:start,width:48,height:52) : CGRect(x:start,y:4,width:52,height:48)
        }
        let tiles = [frame(5),frame(57+gap),frame(109+gap*2)]
        let length = 166+gap*2
        let size = side ? CGSize(width:56,height:length) : CGSize(width:length,height:56)
        let scene = Landscape(size:size,side:side)
        for tile in tiles {
            let point = scene.stamp(beside:tile,avoiding:tiles)
            let seal = CGRect(x:point.x-6.6,y:point.y-6.6,width:13.2,height:13.2)
            expect(CGRect(origin:.zero,size:size).contains(seal),"stamp clears bar edges")
            expect(!tile.contains(point),"stamp center outside tile")
            expect(!tiles.contains { seal.intersects($0.insetBy(dx:5,dy:5)) },"stamp clears text padding")
        }
    }
}

for side in [true,false] {
    let scene = Landscape(size:side ? CGSize(width:64,height:900) : CGSize(width:900,height:64),side:side)
    for width in [22,54,210] {
        let tile = CGRect(x:0,y:0,width:side ? 54 : width,height:side ? width : 54)
        func coverage(_ x: CGFloat,_ y: CGFloat) -> Double {
            var transmission = 1.0
            for i in 1..<20 {
                let (rect,radius,alpha) = scene.washStep(i,tile)
                let dx = max(0,abs(x-rect.midX)-rect.width/2+radius)
                let dy = max(0,abs(y-rect.midY)-rect.height/2+radius)
                if dx*dx+dy*dy <= radius*radius { transmission *= 1-alpha }
            }
            return 1-transmission
        }
        expect(coverage(tile.midX,tile.midY)>0.65,"paper under content")
        expect(coverage(tile.midX,tile.maxY-5)>=0.65,"label baseline protected")
        expect(coverage(5,tile.maxY-6)>=0.65,"label ends protected")
        let gap = side ? coverage(tile.midX,tile.maxY+4) : coverage(tile.maxX+4,tile.midY)
        expect(gap<0.06,"indigo in gaps")
        expect(coverage(tile.midX,tile.maxY+4)<0.06,"open base")
        var prior = 1.0
        var soft = true
        for d in -8...8 {
            let value = coverage(tile.midX,tile.maxY+CGFloat(d))
            soft = soft && value <= prior && prior-value < 0.32
            prior = value
        }
        expect(soft,"feather fades gradually")
    }
}
