import DockMagicKit
import SwiftUI

struct GlacierCrevasseSkin: DockSkin {
    let id = "glacier-crevasse"
    let name = "Glacier Crevasse"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .cyan.opacity(0.09), text: .white,
                   secondaryText: .white, separator: .white.opacity(0.75))
    }
    func background(_ c: SkinContext) -> some View { IceShelf(c: c) }
}

enum Ice {
    static let face = [0x16477b, 0x082c60, 0x031841]
    static let lit = [0x11507b, 0x053564, 0x005889]
    static func color(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
    }
    static func glint(_ time: Double, _ count: Int) -> (Int, Double)? {
        guard count > 0, time >= 0 else { return nil }
        let phase = time.truncatingRemainder(dividingBy: 9)/2.4
        guard phase < 1 else { return nil }
        return (Int(time/9) % count, phase)
    }
    static func local(_ rect: CGRect, vertical: Bool, left: Bool, width: CGFloat) -> CGRect {
        guard vertical else { return rect }
        return CGRect(x: rect.minY, y: left ? width-rect.maxX : rect.minX,
                      width: rect.height, height: rect.width)
    }
}

struct IceShelf: View {
    let c: SkinContext
    var vertical: Bool { c.edge != .bottom }
    func frame(_ r: CGRect) -> CGRect {
        Ice.local(r, vertical: vertical, left: c.edge == .left, width: c.size.width)
    }
    func orient(_ g: inout GraphicsContext) {
        if vertical {
            let left = c.edge == .left
            g.concatenate(CGAffineTransform(a: 0,b: 1,c: left ? -1 : 1,d: 0,tx: left ? c.size.width : 0,ty: 0))
        }
    }
    var body: some View {
        ZStack {
            Canvas { g, size in
                orient(&g)
                let w = vertical ? size.height : size.width
                let h = vertical ? size.width : size.height
                let field = Path(CGRect(x: 0,y: 0,width: w,height: h))
                g.fill(field, with: .linearGradient(Gradient(stops: [
                    .init(color: .white, location: 0), .init(color: Ice.color(0xb8f6ff), location: 0.09),
                    .init(color: Ice.color(0x43caff), location: 0.27), .init(color: Ice.color(0x096cff), location: 0.64),
                    .init(color: Ice.color(0x002584), location: 1)
                ]), startPoint: .zero, endPoint: CGPoint(x: 0,y: h)))
                var seed: UInt64 = 187
                func rand() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 40)/16777216
                }
                var x: CGFloat = -18
                while x < w {
                    let d = (rand()-0.5)*h
                    let y = h*(0.13+rand()*0.54)
                    let a = CGPoint(x:x,y:0)
                    let b = CGPoint(x:x+d*0.6,y:y)
                    let e = CGPoint(x:x+d*0.36,y:y+0.12*h)
                    let f = CGPoint(x:x+d,y:h)
                    g.fill(polygon([a,b,e,f,CGPoint(x:x+d+6,y:h),CGPoint(x:b.x+3,y:y)]),with:.color(.white.opacity(0.28)))
                    g.fill(polygon([a,b,e,f,CGPoint(x:e.x-3,y:e.y),CGPoint(x:b.x-1,y:y)]),with:.color(Ice.color(0x002269).opacity(0.83)))
                    g.fill(polygon([b,CGPoint(x:b.x+2,y:y),CGPoint(x:x+24,y:0)]),with:.color(.white.opacity(0.75)))
                    g.fill(polygon([f,CGPoint(x:f.x+15,y:h),e]),with:.color(.cyan.opacity(0.34)))
                    for j in 0..<5 {
                        let r = 0.55+rand()*(j == 0 ? 1.65 : 0.7)
                        let cx = x+rand()*19
                        let cy = j < 3 ? h-1-r-rand()*5 : 1+r+rand()*5
                        let ring = Path(ellipseIn: CGRect(x:cx-r,y:cy-r,width:2*r,height:2*r))
                        g.fill(ring,with:.color(Ice.color(0x003692).opacity(0.42)))
                        g.stroke(ring,with:.color(.white.opacity(0.8)),lineWidth:0.55)
                        g.fill(Path(ellipseIn:CGRect(x:cx-r*0.65,y:cy-r*0.8,width:r,height:r*0.7)),with:.color(.white))
                    }
                    x += 18+rand()*31
                }
                for (i,tile) in c.tiles.enumerated() {
                    slab(&g, frame(tile), c.hoveredIndex == i, c.pressedIndex == i)
                }
                if let r = c.addButton { slab(&g,frame(r),c.hoveredControl == .add,c.pressedControl == .add) }
                if let r = c.settingsButton { slab(&g,frame(r),c.hoveredControl == .settings,c.pressedControl == .settings) }
                if let r = c.pinButton { slab(&g,frame(r),c.hoveredControl == .pin,c.pressedControl == .pin) }
            }
            DMAnimation(c, fps: 10) { t in
                Canvas { g, _ in
                    if let (i,p) = Ice.glint(t,c.tiles.count) {
                        orient(&g)
                        let r = frame(c.tiles[i])
                        let x = r.midX+(p-0.5)*r.width*0.74
                        let y = r.minY
                        g.opacity = sin(p * .pi)
                        g.translateBy(x:x,y:y)
                        g.scaleBy(x: min(5,r.width/10),y:1)
                        g.fill(Path(ellipseIn:CGRect(x:-4,y:-4,width:8,height:8)),with:.radialGradient(Gradient(colors:[.white,.cyan.opacity(0.5),.clear]),center:.zero,startRadius:0,endRadius:4))
                        g.fill(polygon([CGPoint(x:-3,y:0),CGPoint(x:0,y:-1.4),CGPoint(x:3,y:0),CGPoint(x:0,y:1.4)]),with:.color(.white))
                    }
                }
            }
        }
    }
    func polygon(_ points:[CGPoint]) -> Path {
        Path { p in p.addLines(points); p.closeSubpath() }
    }
    func slab(_ g: inout GraphicsContext,_ r: CGRect,_ hover: Bool,_ down: Bool) {
        let active = hover || down
        let radius = min(9,min(r.width,r.height)*0.22)
        let plate = Path(roundedRect:r,cornerRadius:radius)
        let top = CGPoint(x:r.midX,y:r.minY)
        let base = CGPoint(x:r.midX,y:r.maxY)
        g.stroke(plate,with:.color(Ice.color(0x001243).opacity(0.9)),lineWidth:3)
        g.fill(plate,with:.linearGradient(Gradient(colors:(active ? Ice.lit : Ice.face).map(Ice.color)),startPoint:top,endPoint:base))
        let rim = active ? [Color.white,.cyan,.white] : [Ice.color(0xe6ffff),Ice.color(0x429ade),Ice.color(0x1464d7)]
        g.stroke(plate,with:.linearGradient(Gradient(colors:rim),startPoint:top,endPoint:base),lineWidth:down ? 2.6 : (active ? 2 : 1))
        // A thin band of frost catches the light inside the cut edge.
        var frost = g
        frost.clip(to:plate)
        frost.fill(Path(CGRect(x:r.minX,y:r.minY,width:r.width,height:4)),
                   with:.linearGradient(Gradient(colors:[.white.opacity(0.33),.clear]),startPoint:top,endPoint:CGPoint(x:r.midX,y:r.minY+4)))
        let w = r.width
        let h = min(r.height*0.20,11)
        let phase = Int(r.minX.rounded()) % 7
        let shift = CGFloat(phase-3)*0.026
        let mirror = phase % 2 == 0
        if w > 30 {
            for j in 0..<4 {
                let a: CGFloat = [1.65,0.85,1.05,0.55][j]
                let offset: CGFloat = [6,10,13,8][j]
                let x = mirror ? r.minX+offset : r.maxX-offset
                let y = r.maxY - [4,6,2.4,8][j]
                let bubble = Path(ellipseIn:CGRect(x:x-a,y:y-a,width:2*a,height:2*a))
                frost.stroke(bubble,with:.color(.cyan.opacity(0.6)),lineWidth:0.55)
                frost.fill(Path(ellipseIn:CGRect(x:x-a*0.6,y:y-a*0.85,width:a,height:a*0.65)),with:.color(.white.opacity(0.8)))
            }
        }
        func point(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
            CGPoint(x:r.minX+w*((mirror ? 1-u : u)+shift),y:r.maxY-h*v)
        }
        if active {
            g.fill(Path(CGRect(x:r.minX,y:r.maxY-h*1.6,width:w,height:h*2)),
                   with:.radialGradient(Gradient(colors:[.cyan,.cyan.opacity(0.38),.clear]),center:base,startRadius:0,endRadius:h*1.6))
        }
        let fissure = polygon([point(0.13,0),point(0.39,0.34),point(0.37,0.17),point(0.57,0.65+CGFloat(phase)*0.022),point(0.52,0.29),point(0.86,0),point(0.51,-0.16),point(0.48,0.07),point(0.33,-0.24)])
        g.fill(fissure,with:.color(active ? .cyan : Ice.color(0x000c30)))
        g.stroke(fissure,with:.color(active ? .white : .cyan.opacity(0.78)),lineWidth:active ? 1 : 0.5)
    }
}
