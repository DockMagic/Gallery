import DockMagicKit
import SwiftUI

func plastic(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

struct BeigeConsoleSkin: DockSkin {
    let id = "beige-console"
    let name = "Beige Console"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: plastic(0x88521d).opacity(0.08),
                   text: plastic(0x252421), secondaryText: plastic(0x49443b), separator: plastic(0x756853))
    }
    func background(_ c: SkinContext) -> some View { Console(c: c) }
}

enum Mechanics {
    static func power(_ t: Double) -> Double { 0.58 - 0.37*cos(t * .pi / 3) }
    static func travel(_ height: CGFloat, _ hot: Bool, _ down: Bool) -> CGFloat {
        min(height/9, down ? 3 : hot ? 2 : 0)
    }

    // Find the clear horizontal span beside a control, including nearby keys.
    static func bay(_ size: CGSize, _ obstacles: [CGRect], y: CGFloat, height: CGFloat, trailing: Bool) -> CGRect {
        let top = y-height/2
        let hits = obstacles.filter { $0.maxY > top && $0.minY < top+height }
        let left = trailing ? (hits.map(\.maxX).max() ?? size.width/2) : 0
        let right = trailing ? size.width : (hits.map(\.minX).min() ?? size.width/2)
        return CGRect(x:left+1, y:top, width:max(0,right-left-2), height:height)
    }
}

struct Console: View {
    let c: SkinContext
    var body: some View {
        let s = c.size
        let side = c.edge != .bottom
        let stops = c.occupied + [c.separator].compactMap { $0 }
        let topY = c.pinButton?.midY ?? 9
        let endY = c.settingsButton?.midY ?? s.height-12
        let start = Mechanics.bay(s, stops, y: side ? topY : s.height/2,
                                  height: side ? 10 : min(32,s.height*0.72), trailing:false)
        let end = Mechanics.bay(s, stops, y:side ? endY : s.height/2,
                                height:side ? 10 : min(32,s.height*0.72), trailing:true)
        let lampBay = Mechanics.bay(s, stops, y:topY, height:9, trailing:true)
        let lamp = side ? CGPoint(x:lampBay.midX,y:topY) : CGPoint(x:end.midX,y:end.minY+4)
        let diameter = min(8, side ? lampBay.width : end.width)
        ZStack(alignment:.topLeading) {
            Canvas { g, size in
                let bounds = CGRect(origin:.zero,size:size)
                g.shade(bounds,5,[0xfff5d6,0xe0cda5,0xcfbb94,0xb09973])
                g.shade(bounds.insetBy(dx:1,dy:1),4,[0xf3e4c1,0xdbc69c,0xd0bb93])
                // Fine, stationary stipple in the resin.
                var seed: UInt32 = 915
                func sample() -> CGFloat {
                    seed = seed &* 1664525 &+ 1013904223
                    return CGFloat(seed)/4294967296
                }
                var flecks = Path()
                for _ in 0..<Int(size.width*size.height/5) {
                    flecks.addRect(CGRect(x:sample()*size.width,y:sample()*size.height,width:0.65,height:0.65))
                }
                g.fill(flecks,with:.color(plastic(0x654425).opacity(0.16)))
                let length = side ? size.height : size.width
                let edges: [CGFloat] = [5,length*0.32,length*0.62,length-5]
                for (i,ink) in [0xb33720,0xe47b23,0x217677].enumerated() {
                    let run = max(0,edges[i+1]-edges[i])
                    let strip = side
                        ? CGRect(x:c.edge == .left ? size.width-2 : 0,y:edges[i],width:2,height:run)
                        : CGRect(x:edges[i],y:1,width:run,height:2.5)
                    g.fill(Path(strip),with:.color(plastic(ink)))
                }
                for (i,r) in c.tiles.enumerated() {
                    g.key(r,c.hoveredIndex == i,c.pressedIndex == i)
                }
                if let r = c.addButton { g.key(r,c.hoveredControl == .add,c.pressedControl == .add,true) }
                if let r = c.settingsButton { g.key(r,c.hoveredControl == .settings,c.pressedControl == .settings,true) }
                if let r = c.pinButton { g.key(r,c.hoveredControl == .pin,c.pressedControl == .pin,true) }
                g.vents(start,side)
                var lower = end
                if !side { lower.origin.y += 11; lower.size.height -= 11 }
                g.vents(lower,side)
                if side { g.vents(Mechanics.bay(s,stops,y:endY,height:10,trailing:false),true) }
            }
            if diameter >= 5 {
                ZStack {
                    Circle().fill(LinearGradient(colors:[plastic(0x423123),plastic(0xffefc8)],startPoint:.top,endPoint:.bottom))
                    Circle().fill(plastic(0x790d08)).padding(1)
                    DMAnimation(c, fps:6) { t in
                        Circle().fill(RadialGradient(colors:[plastic(0xffdb99),plastic(0xff3617),plastic(0xec0904)],center:.center,startRadius:0,endRadius:diameter*0.45))
                            .padding(1).shadow(color:.red,radius:2).opacity(Mechanics.power(t))
                    }
                }.frame(width:diameter,height:diameter).position(lamp)
            }
        }.frame(width:s.width,height:s.height)
    }
}

extension GraphicsContext {
    mutating func shade(_ r:CGRect,_ corner:CGFloat,_ inks:[Int],_ alpha:Double = 1) {
        let p = Path(roundedRect:r,cornerRadius:corner)
        fill(p,with:.linearGradient(Gradient(colors:inks.map { plastic($0).opacity(alpha) }),
                                    startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
    }
    mutating func vents(_ bay:CGRect,_ side:Bool) {
        guard bay.width >= 4, bay.height >= 6 else { return }
        let w = min(side ? max(4,bay.width-3) : bay.width,16)
        let count = max(2,Int((bay.height+2)/4))
        let pitch = bay.height/CGFloat(count)
        for i in 0..<count {
            let slot = CGRect(x:bay.midX-w/2,y:bay.minY+CGFloat(i)*pitch,width:w,height:pitch*0.6)
            shade(slot.offsetBy(dx:0,dy:0.8),1,[0x89785b,0xffedc6])
            shade(slot,1,[0x332d25,0x78694e])
        }
    }
    mutating func key(_ r:CGRect,_ hot:Bool,_ down:Bool,_ small:Bool = false) {
        let active = hot || down
        let radius:CGFloat = small ? 3 : 5
        let well = r.insetBy(dx:-0.6,dy:-0.5)
        let drop = min(small ? 1.6 : 3, Mechanics.travel(r.height,hot,down))
        let cap = r.insetBy(dx:small ? 0.8 : 1,dy:0.6)
        let thickness:CGFloat = small ? 1.6 : 3
        let face = CGRect(x:cap.minX,y:cap.minY+drop,width:cap.width,height:cap.height-thickness)
        let inner = face.insetBy(dx:active ? 1.6 : 1,dy:active ? 1.4 : 1)
        // Cut the key face out of the bevel layers so resin shows through.
        var rim = self
        var mask = Path(well)
        mask.addPath(Path(roundedRect:inner,cornerRadius:radius-2))
        rim.clip(to:mask,style:FillStyle(eoFill:true))
        rim.shade(well,radius,[0x534739,0x968366,0xffedc4],0.88)
        rim.shade(cap,radius-1,active ? [0x503524,0x96633a] : [0xf9ebce,0xc7b591,0x968364],0.85)
        rim.shade(face,radius-1,active ? [0xbd5526,0xd27a32,0xa94c20] : [0xfffbed,0xf7edd5,0xd3c19e],0.86)
        let inks = down ? [0xe6ad65,0xffcf87] : hot ? [0xf4c37d,0xffdf9e,0xffebb8] : [0xfff4da,0xf4e6c6,0xfff2d6]
        shade(inner,radius-2,inks,active ? 0.9 : 0.72)
    }
}
