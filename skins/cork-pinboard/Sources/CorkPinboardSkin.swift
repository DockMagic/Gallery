import DockMagicKit
import SwiftUI

func ink(_ value: Int) -> Color {
    Color(red: Double(value >> 16)/255, green: Double(value >> 8 & 255)/255, blue: Double(value & 255)/255)
}

struct CorkPinboardSkin: DockSkin {
    let id = "cork-pinboard"
    let name = "Cork Pinboard"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: ink(0x008989).opacity(0.12),
                   text: ink(0x192530), secondaryText: ink(0x42434a), separator: ink(0x593016))
    }
    func background(_ c: SkinContext) -> some View { Board(c: c) }
}

enum Paper {
    static let pigments = [0xc92526,0x008b91,0xffae10,0x365abb,0xd63646,0x268358]
    static func pin(_ r: CGRect) -> CGPoint { CGPoint(x:r.midX, y:r.minY+2) }
    static func amplitude(_ r: CGRect) -> Double { min(2, 290.0/max(1.0,Double(r.width))) }
    static func breeze(_ time: Double, _ count: Int) -> (Int,Double) {
        let t = max(0,time)
        let phase = t.truncatingRemainder(dividingBy: 9)
        let wave = sin(.pi * min(phase/1.8,1))
        return (Int(t/9) % max(count,1), phase >= 1.8 ? 0 : wave*wave)
    }
}

struct Board: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                substrate(&g,size)
                for (button,rect) in [(SkinControl.add,c.addButton),(.settings,c.settingsButton),(.pin,c.pinButton)] {
                    if let r = rect {
                        let lit = c.hoveredControl == button || c.pressedControl == button
                        let p = Path(roundedRect:r.insetBy(dx:0.6,dy:0.6),cornerRadius:3)
                        g.fill(p,with:.color(lit ? ink(0xffe48a) : Color.white.opacity(0.82)))
                        g.stroke(p,with:.color(lit ? ink(0x086763) : ink(0x724221)),lineWidth:lit ? 1.7 : 0.6)
                    }
                }
            }
            forCards
            Canvas { g,_ in thread(&g) }
                .zIndex(2)
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                let center = Paper.pin(r)
                let space = c.pinButton.map { $0.maxY <= r.minY ? center.y-$0.maxY : center.y } ?? center.y
                let d = max(0,min(12,r.height*0.3,r.width*0.34,2*space-1))
                let color = ink(Paper.pigments[i % Paper.pigments.count])
                Circle()
                    .fill(RadialGradient(colors:[.white,color,color,ink(0x391615)],center:UnitPoint(x:0.32,y:0.24),startRadius:0,endRadius:d*0.76))
                    .overlay(Circle().stroke(.black.opacity(0.4),lineWidth:0.7))
                    .frame(width:d,height:d)
                    .shadow(color:.black.opacity(0.55),radius:0.9,x:0.8,y:1.5)
                    .position(center)
                    .zIndex(3)
            }
            if !reduced && !c.tiles.isEmpty {
                DMAnimation(c,fps:8) { time in
                    Canvas { g,_ in
                        let (i,lift) = Paper.breeze(time,c.tiles.count)
                        if lift > 0, c.tiles.indices.contains(i), i != c.hoveredIndex, i != c.pressedIndex {
                            let r = c.tiles[i]
                            let x = r.maxX-1.5, y = r.maxY-1.5
                            let d = min(12,r.width*0.28,r.height*0.28)*lift
                            var exposed = Path()
                            exposed.move(to:.init(x:x-d,y:y))
                            exposed.addLine(to:.init(x:x,y:y-d))
                            exposed.addLine(to:.init(x:x,y:y))
                            exposed.closeSubpath()
                            g.fill(exposed,with:.linearGradient(Gradient(colors:[ink(0x663416),ink(0xd39557)]),startPoint:.init(x:x-d/2,y:y-d/2),endPoint:.init(x:x,y:y)))
                            var p = Path()
                            p.move(to:.init(x:x-d,y:y))
                            p.addQuadCurve(to:.init(x:x-d*0.77,y:y-d*0.86),control:.init(x:x-d*0.67,y:y-d*0.38))
                            p.addLine(to:.init(x:x,y:y-d))
                            p.closeSubpath()
                            g.addFilter(.shadow(color:.black.opacity(0.45),radius:1,x:0.7,y:1))
                            g.fill(p,with:.linearGradient(Gradient(colors:[ink(0xb99676),.white]),startPoint:.init(x:x-d,y:y-d),endPoint:.init(x:x-d*0.4,y:y-d*0.4)))
                        }
                    }
                }
            }
        }
    }

    var forCards: some View {
        ForEach(c.tiles.indices,id:\.self) { i in
            let r = c.tiles[i]
            let active = c.hoveredIndex == i || c.pressedIndex == i
            let pushed = c.pressedIndex == i
            let a = active && !reduced ? Paper.amplitude(r) : 0
            ZStack(alignment:.top) {
                Canvas { g,size in
                    let b = CGRect(origin:.zero,size:size).insetBy(dx:1.5,dy:1.5)
                    let p = Path(roundedRect:b,cornerRadius:1.6)
                    let top = pushed ? ink(0xffcf67) : active ? ink(0xffed9e) : Color.white.opacity(0.9)
                    let base = active ? ink(0xfffae1) : ink(0xfffdf5).opacity(0.81)
                    g.fill(p,with:.linearGradient(Gradient(colors:[top,base]),startPoint:.zero,endPoint:.init(x:0,y:size.height)))
                    for y in stride(from:b.maxY-5,through:b.minY+7,by:-9) {
                        g.fill(Path(CGRect(x:b.minX+1,y:y,width:b.width-2,height:0.55)),with:.color(ink(0x54889e).opacity(0.23)))
                    }
                    g.stroke(p,with:.color(active ? ink(0x007677) : ink(0xfffef8)),lineWidth:active ? 2.4 : 0.65)
                }
                .shadow(color:.black.opacity(active ? 0.8 : 0.46),radius:active ? 2.5 : 0.8,x:active ? 1.6 : 0.4,y:active ? 2.4 : 1)
                .keyframeAnimator(initialValue:0.0,trigger:active) { view,angle in
                    view.rotationEffect(.degrees(angle),anchor:UnitPoint(x:0.5,y:2/max(1,r.height)))
                } keyframes: { _ in
                    CubicKeyframe(a,duration:0.14)
                    CubicKeyframe(-a*0.62,duration:0.23)
                    CubicKeyframe(a*0.31,duration:0.22)
                    CubicKeyframe(-a*0.13,duration:0.2)
                    CubicKeyframe(0,duration:0.19)
                }
            }
            .frame(width:r.width,height:r.height)
            .position(x:r.midX,y:r.midY)
            .zIndex(active ? 1 : 0)
        }
    }

    func thread(_ g: inout GraphicsContext) {
        let side = c.edge != .bottom
        for i in c.tiles.indices where i+1 < c.tiles.count && i%4 != 2 {
            let a = Paper.pin(c.tiles[i]), b = Paper.pin(c.tiles[i+1])
            var p = Path()
            p.move(to:a)
            if side {
                let x = i%2 == 0 ? c.tiles[i].minX+0.3 : c.tiles[i].maxX-0.3
                p.addQuadCurve(to:.init(x:x,y:a.y+5),control:.init(x:x,y:a.y-5))
                p.addQuadCurve(to:.init(x:x,y:b.y-6),control:.init(x:x+(i%2 == 0 ? -2 : 2),y:(a.y+b.y)/2))
                p.addQuadCurve(to:b,control:.init(x:x,y:b.y+1))
            } else {
                let span = b.x-a.x
                p.addCurve(to:b,control1:.init(x:a.x+span*0.32,y:0.8),control2:.init(x:b.x-span*0.28,y:a.y+0.8))
            }
            g.stroke(p,with:.color(ink(0x850e10)),lineWidth:2.1)
            g.stroke(p,with:.color(ink(0xff3531)),lineWidth:1.2)
        }
    }

    func substrate(_ g: inout GraphicsContext,_ size: CGSize) {
        let bounds = CGRect(origin:.zero,size:size)
        g.fill(Path(bounds),with:.color(ink(0xd39557)))
        var seed: UInt64 = 8675
        func random() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 40)/16777216
        }
        for tone in [0x874422,0xffd28c,0x9c5228,0xffbd70,0x57280e] {
            var flakes = Path()
            for _ in 0..<Int(size.width*size.height/16) {
                let x = random()*size.width, y = random()*size.height
                let w = 0.5+random()*2.8, h = 0.5+random()*2
                flakes.move(to:.init(x:x,y:y))
                flakes.addLine(to:.init(x:x+w,y:y-h*0.3))
                flakes.addLine(to:.init(x:x+w*0.7,y:y+h))
                flakes.addLine(to:.init(x:x-w*0.2,y:y+h*0.6))
                flakes.closeSubpath()
            }
            g.fill(flakes,with:.color(ink(tone).opacity(0.54)))
        }
        for (i,tone) in [0x57280e,0xefba74,0xa7602c,0x713415].enumerated() {
            let d = CGFloat(i)*0.77+0.4
            g.stroke(Path(roundedRect:bounds.insetBy(dx:d,dy:d),cornerRadius:5-d),with:.color(ink(tone)),lineWidth:0.92)
        }
        for vertical in [true,false] {
            let length = vertical ? size.height : size.width
            let across = vertical ? size.width : size.height
            for start in stride(from:CGFloat(4),to:length-5,by:8) {
                let end = min(length-4,start+6+random()*21)
                for edge in [CGFloat(1.6),across-1.6] {
                    func point(_ u:CGFloat,_ v:CGFloat) -> CGPoint {
                        vertical ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
                    }
                    var grain = Path()
                    grain.move(to:point(start,edge))
                    grain.addQuadCurve(to:point(end,edge),control:point((start+end)/2,edge+random()*2-1))
                    g.stroke(grain,with:.color(ink(0x6f3516).opacity(0.62)),lineWidth:0.6)
                }
            }
        }
    }
}
