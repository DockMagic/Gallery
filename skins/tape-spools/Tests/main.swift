import SwiftUI
import DockMagicKit

var low = 1.0, high = -1.0
for i in 0...800 {
    let t = Double(i)/8
    low = min(low,needle(t))
    high = max(high,needle(t))
}
expect(low > -0.74 && high < 0.74 && high-low > 0.75, "Needle moves within scale")
for take in [false,true] {
    let speed = angle(0,take)-angle(1,take)
    expect(speed > 0.3 && speed < 0.4, "Slow forward rotation")
}
let peak = 0.35*(1.0-0.52)
expect(1.05/(pow((peak+0.055)/1.055,2.4)+0.05) > 7, "White over plated chrome")
for edge in [SkinContext(size:.zero,edge:.bottom,tiles:[],hoveredIndex:nil,pressedIndex:nil).edge,.left,.right] {
    let side = edge != .bottom
    for n in [1,2,6,24] {
        let tiles = (0..<n).map { i -> CGRect in
            let u = CGFloat(i)*46
            return side ? CGRect(x:3,y:18+u,width:50,height:42) : CGRect(x:8+u,y:4,width:42,height:40)
        }
        let length = CGFloat(n)*46+60
        let size = side ? CGSize(width:56,height:length) : CGSize(width:length,height:48)
        var c = SkinContext(size:size,edge:edge,tiles:tiles,hoveredIndex:0,pressedIndex:nil)
        c.addButton = side ? CGRect(x:10,y:length-24,width:16,height:16) : CGRect(x:length-25,y:4,width:18,height:18)
        c.pinButton = side ? CGRect(x:22,y:3,width:12,height:12) : nil
        c.separator = side ? CGRect(x:10,y:length-36,width:36,height:1) : CGRect(x:length-43,y:8,width:1,height:32)
        let d = Deck(c)
        for (i,r) in d.hardware.frames.enumerated() {
            expect(d.bounds.contains(r),"Part stays whole")
            expect(!d.hardware.blocked.contains(where:{$0.intersects(r)}),"No overlap with content")
            expect(!d.hardware.frames.prefix(i).contains(where:{$0.intersects(r)}),"Separate parts")
        }
        expect(d.active == tiles.first,"First tile hover")
        let p = d.lampCenter(tiles[0])
        let lamp = box(p.x,p.y,11,11)
        expect(c.pinButton?.intersects(lamp) != true,"Lamp clear")
        for (w,h) in [(30,32),(35,23),(49,31),(53,54),(63,65),(81,67),(95,75),(117,120)] {
            let size = CGSize(width:w,height:h)
            let m = Mechanism(size:size,side:side,right:edge == .right)
            let frame = CGRect(origin:.zero,size:size)
            let reel = box(m.center.x,m.center.y,m.diameter,m.diameter)
            let dial = box(m.center.x,m.center.y,m.dialWidth,m.dialWidth*31/46)
            expect(frame.contains(reel) && m.diameter >= 18,"Complete silver flange")
            expect(frame.contains(dial) && dial.width >= 24,"Complete meter")
        }
    }
}

let app = WidgetsApp()
expect(app.widgets.isEmpty,"No companion Widgets")
expect(app.skins.count == 1 && app.skins.first?.id == "reel-to-reel","Exactly one Dock look")
