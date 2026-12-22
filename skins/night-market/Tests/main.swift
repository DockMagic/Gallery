import DockMagicKit
import SwiftUI

func example(_ edge: DockEdge, _ count: Int, _ breadth: CGFloat) -> SkinContext {
    let side = edge != .bottom
    var start: CGFloat = side ? 24 : 12
    var tiles: [CGRect] = []
    for i in 0..<count {
        let length = max(30, (breadth-12) * [1.0,1.5,0.82,2.6][i%4])
        let tile = side ? CGRect(x:3,y:start,width:breadth-6,height:length)
                        : CGRect(x:start,y:6,width:length,height:breadth-12)
        tiles.append(tile)
        start += length + (side ? 5 : 10)
    }
    let size = side ? CGSize(width:breadth,height:start+44) : CGSize(width:start+86,height:breadth)
    var c = SkinContext(size:size,edge:edge,tiles:tiles,hoveredIndex:count/2)
    if side {
        let b = min(22,(breadth-20)/2)
        c.pinButton = CGRect(x:breadth/2-8,y:4,width:16,height:16)
        c.separator = CGRect(x:9,y:start+2,width:breadth-18,height:1)
        c.addButton = CGRect(x:breadth/2-2-b,y:start+14,width:b,height:b)
        c.settingsButton = c.addButton?.offsetBy(dx:b+4,dy:0)
    } else {
        let b = (breadth-16)/2
        c.separator = CGRect(x:start+4,y:12,width:1,height:breadth-24)
        c.addButton = CGRect(x:start+34,y:6,width:b,height:b)
        c.settingsButton = c.addButton?.offsetBy(dx:0,dy:b+4)
    }
    return c
}

for edge: DockEdge in [.bottom,.left,.right] {
    for n in [1,2,6,19] {
        for breadth: CGFloat in [44,60,77,96] {
            let c = example(edge,n,breadth)
            let layout = Street(c)
            let blocked = c.tiles + layout.controls + [c.separator!]
            expectEqual(layout.stalls.count,n,"one stall per tile")
            expectEqual(layout.stalls.filter { $0.hot }.map(\.index),[n/2],"only pointer stall is lit")
            expectEqual(layout.signs.count,2,"signs at both ends")
            expect(!layout.mist.isEmpty,"steam even on short Docks")
            let rects = layout.signs.map(\.space) + layout.mist.map(\.area) + [layout.endCanopy].compactMap{$0}
            let clear = rects.allSatisfy { r in
                !blocked.contains { r.insetBy(dx:0.01,dy:0.01).intersects($0) }
            }
            expect(clear,"clear of controls, divider and tile contents")
            for s in layout.signs {
                let dx = s.width*0.5 + s.height*sin(s.maxSwing)
                expect(s.height + sin(s.maxSwing)*s.width/2 + 1 <= s.space.height,"rod clears next awning")
                expect(dx <= s.space.width/2,"swing clears nearest button")
                expect(s.angle(0) != s.angle(1),"sign swings")
            }
            for stall in layout.stalls {
                expectEqual(stall.frame,c.tiles[stall.index],"full stall footprint")
                expect(stall.panels >= 3 && stall.panels%2 == 1,"alternating cloth")
                expect(stall.top >= 0 && stall.top >= stall.frame.minY-stall.clearance,"awning fits")
                expect(stall.lights >= 2,"light string fits")
                expect(stall.cord(0,1) == stall.cord(0,2),"fixed anchor")
                expect(stall.cord(0.5,1) != stall.cord(0.5,2),"sway")
                expect((stall.flap(0.3,0) != stall.flap(0.3,0.4)) == stall.hot,"only hover flaps")
            }
        }
    }
}
let plume = Steam(area:CGRect(x:25,y:20,width:10,height:45))
expect(abs(plume.progress(0,trail:0)-plume.progress(4.8,trail:0)) < 0.0001,"steam cycle")
expect(abs(abs(plume.progress(1,trail:1)-plume.progress(1,trail:0))-0.5)<0.0001,"offset plumes")
var pressed = example(.right,3,77)
pressed.pressedIndex = 2
let touched = Street(pressed)
expect(touched.stalls[2].hot && touched.stalls[2].down && !touched.stalls[1].hot,"press wins")
func luminance(_ hex: Int) -> Double {
    let components: [Double] = [16,8,0].map { shift in
        let c = Double((hex >> shift) & 255)/255
        return c <= 0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4)
    }
    return components[0]*0.2126 + components[1]*0.7152 + components[2]*0.0722
}
for text in [0xFFFFFF,0xE0EDFF] {
    for backdrop in [0x080F28,0x27142C,0x414480,0x723821] {
        expect((luminance(text)+0.05)/(luminance(backdrop)+0.05) >= 4.5,"text against night, hot stall and controls")
    }
}
