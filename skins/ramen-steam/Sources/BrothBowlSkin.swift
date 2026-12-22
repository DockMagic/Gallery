import DockMagicKit
import SwiftUI

func soup(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255,
          blue: Double(hex & 255)/255, opacity: alpha)
}

struct BrothBowlSkin: DockSkin {
    let id = "broth-bowl"
    let name = "Broth Bowl"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: soup(0xffab40,0.1),
                   text: soup(0xfff6d9), secondaryText: soup(0xffe5b7), separator: soup(0xffefbf))
    }
    func background(_ c: SkinContext) -> some View {
        let scene = Bowl(c: c)
        return ZStack {
            Canvas { g,_ in scene.draw(&g) }
            DMAnimation(c, fps: 9) { t in
                Canvas { g,_ in scene.animate(&g, t) }
            }
        }
    }
}

// Candidate rectangles grow from the actual edges of the controls and tiles.
func spaces(_ bounds: CGRect, _ occupied: [CGRect]) -> [CGRect] {
    var free = [bounds]
    for obstacle in occupied {
        var next = [CGRect]()
        for r in free {
            let i = r.intersection(obstacle)
            if i.isNull { next.append(r); continue }
            let pieces = [
                CGRect(x:r.minX,y:r.minY,width:i.minX-r.minX,height:r.height),
                CGRect(x:i.maxX,y:r.minY,width:r.maxX-i.maxX,height:r.height),
                CGRect(x:r.minX,y:r.minY,width:r.width,height:i.minY-r.minY),
                CGRect(x:r.minX,y:i.maxY,width:r.width,height:r.maxY-i.maxY)]
            next += pieces.filter { min($0.width,$0.height) >= 6 }
        }
        free = next
    }
    return free
}

func cycle(_ t: Double, _ duration: Double) -> Double {
    let a = t/duration
    return a - floor(a)
}

struct Bowl {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var box: CGRect { CGRect(origin:.zero,size:c.size) }
    var depth: CGFloat { side ? box.width : box.height }
    func point(_ along: CGFloat,_ across: CGFloat) -> CGPoint {
        side ? CGPoint(x:across,y:along) : CGPoint(x:along,y:across)
    }
    func active(_ r: CGRect) -> Bool {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i), c.tiles[i] == r { return true }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return r == c.addButton
        case .settings: return r == c.settingsButton
        case .pin: return r == c.pinButton
        default: return false
        }
    }
    func draw(_ g: inout GraphicsContext) {
        let length = side ? box.height : box.width
        let rim = Path(roundedRect:box.insetBy(dx:1.6,dy:1.6),cornerRadius:6)
        g.fill(Path(box),with:.linearGradient(Gradient(colors:[soup(0x8b320e),soup(0xffb02c),soup(0xca5c0e),soup(0x913508)]),startPoint:point(0,0),endPoint:point(0,depth)))
        // Folded bundles of noodles, with caramel shadows and a lit edge.
        for band in 0..<2 {
            for strand in 0..<3 {
                var p = Path()
                let base = depth * (band == 0 ? 0.23 : 0.69) + Double(strand-1)*4.4
                for n in 0...Int(length/2+1) {
                    let x = Double(n)*2
                    let a = x/14 + Double(band)*3.6
                    let y = base + depth*(0.132*sin(a) + 0.055*sin(x/6.7+Double(strand)*0.3))
                    let v = point(x,y)
                    if n == 0 { p.move(to:v) } else { p.addLine(to:v) }
                }
                g.stroke(p,with:.color(soup(0x983709,0.82)),lineWidth:4.6)
                g.stroke(p,with:.color(soup(0xffbc40)),lineWidth:3.4)
                g.stroke(p,with:.color(soup(0xffe394)),lineWidth:1.4)
            }
        }
        for i in 0...Int(length/11) {
            let p = point(Double(i)*11+6,depth*(0.15+0.7*cycle(Double(i)*0.382+0.21,1)))
            let d = Double([7,4,5,9,4][i%5])
            let r = CGRect(x:p.x-d/2,y:p.y-d/2,width:d,height:d)
            if box.insetBy(dx:3,dy:3).contains(r) {
                g.fill(Path(ellipseIn:r),with:.color(soup(0xd76404,0.83)))
                g.stroke(Path(ellipseIn:r),with:.color(soup(0xffda62)),lineWidth:1)
                g.fill(Path(ellipseIn:CGRect(x:r.minX+1,y:r.minY+1,width:d*0.35,height:d*0.27)),with:.color(soup(0xfff4a4)))
            }
        }
        g.stroke(rim,with:.color(soup(0x133c79)),lineWidth:4.6)
        g.stroke(rim,with:.color(soup(0xbcecff)),style:StrokeStyle(lineWidth:2.2,dash:[6,3,2,3]))
        g.stroke(Path(roundedRect:box.insetBy(dx:3.7,dy:3.7),cornerRadius:4),with:.color(soup(0xfff7df)),lineWidth:0.9)
        let obstacles = c.occupied + [c.separator].compactMap{$0}
        for r in obstacles {
            let hot = active(r)
            let plate = Path(roundedRect:r,cornerRadius:min(8,min(r.width,r.height)*0.2))
            g.fill(plate,with:.linearGradient(Gradient(colors:[soup(hot ? 0x681f06 : 0x370e05,0.79),soup(0x260804,0.81)]),startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
            if r != c.separator {
                g.stroke(plate,with:.color(soup(hot ? 0xffed80 : 0xffb949,hot ? 1 : 0.58)),lineWidth:hot ? 2.9 : 0.85)
            }
        }
        garnish(&g, obstacles)
    }

    func garnish(_ g: inout GraphicsContext,_ obstacles:[CGRect]) {
        let inner = box.insetBy(dx:4,dy:4)
        var taken = obstacles
        func size(_ r:CGRect) -> CGFloat { min(r.width,r.height,depth*0.78) }
        if let r = spaces(inner,taken).max(by:{size($0)<size($1)}), size(r)>=11 {
            let w = min(r.width,size(r)*1.26)
            let h = min(r.height,size(r)*1.36)
            let egg = CGRect(x:r.midX-w/2,y:r.midY-h/2,width:w,height:h).insetBy(dx:0.6,dy:0.6)
            taken.append(egg.insetBy(dx:-1,dy:-1))
            g.fill(Path(ellipseIn:egg),with:.linearGradient(Gradient(colors:[soup(0xfffef2),soup(0xffe4a0)]),startPoint:egg.origin,endPoint:CGPoint(x:egg.midX,y:egg.maxY)))
            g.stroke(Path(ellipseIn:egg),with:.color(soup(0x9c4006)),lineWidth:1)
            let d = min(egg.width,egg.height)*0.67
            let yolk = CGRect(x:egg.midX-d*0.53,y:egg.midY-d*0.4,width:d,height:d)
            g.fill(Path(ellipseIn:yolk),with:.radialGradient(Gradient(colors:[soup(0xffbd08),soup(0xed5503)]),center:CGPoint(x:yolk.midX,y:yolk.midY),startRadius:0,endRadius:d/2))
            g.fill(Path(ellipseIn:CGRect(x:yolk.minX+d*0.18,y:yolk.minY+d*0.14,width:d*0.36,height:d*0.22)),with:.color(soup(0xffef98)))
        }
        for i in 0..<8 {
            guard let r = spaces(inner,taken).max(by:{size($0)<size($1)}), size(r)>=6 else {break}
            let d = min(12,size(r))
            var onion = g
            onion.translateBy(x:r.midX,y:r.midY)
            onion.rotate(by:.degrees(i%2==0 ? -32 : 39))
            let ring = Path(ellipseIn:CGRect(x:-d*0.38,y:-d*0.26,width:d*0.76,height:d*0.52))
            onion.stroke(ring,with:.color(soup(0x176231)),lineWidth:d*0.25)
            onion.stroke(ring,with:.color(soup(i%2==0 ? 0xbbee54 : 0x79dc48)),lineWidth:d*0.16)
            taken.append(CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d))
        }
    }

    func animate(_ g: inout GraphicsContext,_ t:Double) {
        for (index,r) in c.tiles.enumerated() {
            let hot = active(r)
            if !hot && (index%2 == 0 || c.tiles.count < 3) {
                let phase = cycle(t+Double(index)*1.31,5.6)
                let h = min(34,r.height*0.77)
                let x = r.minX+r.width*0.26
                var mist = Path()
                for j in 0...20 {
                    let f = Double(j)/20
                    let a = f*7-phase*6.2831853
                    let p = CGPoint(x:x+sin(a)*(2+f*2),y:r.midY+h*(0.5-f))
                    if j==0 { mist.move(to:p) } else { mist.addLine(to:p) }
                }
                let fade = Gradient(colors:[.clear,soup(0xfff5db,0.31),.clear])
                g.stroke(mist,with:.linearGradient(fade,startPoint:CGPoint(x:x,y:r.midY+h/2),endPoint:CGPoint(x:x,y:r.midY-h/2)),lineWidth:3.6)
            }
            if hot {
                let s = min(1,r.width/44,r.height/40)
                var ink = g
                ink.translateBy(x:r.maxX-6*s,y:r.minY)
                ink.scaleBy(x:s,y:s)
                let dip = 2.5*sin(t*2.6)
                for k in 0...1 {
                    let f = cycle(t+0.35+Double(k)*1.2,2.4)
                    let w = 4+9*f
                    let wave = CGRect(x:-1.5*w+2,y:27-w*0.36,width:w*1.5+2,height:w*0.72)
                    ink.stroke(Path(ellipseIn:wave),with:.color(soup(0xffdd7a,0.92*(1-f*f))),lineWidth:1.5)
                }
                for k in 0...1 {
                    let x = Double(k)*7-9
                    let tip = Double(k)*4-1
                    let y = 27+dip
                    var stick = Path()
                    stick.move(to:CGPoint(x:x-2,y:1))
                    stick.addLine(to:CGPoint(x:x+2,y:1))
                    stick.addLine(to:CGPoint(x:tip+1,y:y))
                    stick.addLine(to:CGPoint(x:tip-1,y:y))
                    stick.closeSubpath()
                    ink.stroke(stick,with:.color(soup(0x431008)),lineWidth:1.6)
                    ink.fill(stick,with:.linearGradient(Gradient(stops:[
                        .init(color:soup(0xe43c19),location:0),.init(color:soup(0xab180c),location:0.23),
                        .init(color:soup(0xffee82),location:0.24),.init(color:soup(0xffee82),location:0.32),
                        .init(color:soup(0xe29338),location:0.33),.init(color:soup(0xffdf96),location:1)
                    ]),startPoint:CGPoint(x:0,y:1),endPoint:CGPoint(x:0,y:y)))
                }
            }
        }
    }
}
