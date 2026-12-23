import DockMagicKit
import SwiftUI

private func pigment(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct ImpastoSwirlSkin: DockSkin {
    let id = "impasto-swirl"
    let name = "Impasto Swirl"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: pigment(0xcc8717).opacity(0.12),
                   text: pigment(0x102652), secondaryText: pigment(0x314564), separator: pigment(0xffecae))
    }

    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let slabs = c.tiles.enumerated().map { i, r in
            Slab(r, hot: c.hoveredIndex == i, down: c.pressedIndex == i)
        }
        let gleams = slabs.map { $0.contour($0.lip*0.39) }
        return ZStack {
            Ground(side: side, dimensions: c.size).equatable()
            Canvas { g, _ in
                for slab in slabs { slab.draw(&g) }
                let buttons = [c.addButton,c.settingsButton].compactMap { $0 }
                if let first = buttons.first {
                    let patch = buttons.reduce(first) { $0.union($1) }
                    Slab(patch.insetBy(dx:-2,dy:-2),hot:false,down:false,small:true).draw(&g)
                    func tint(_ frame: CGRect?, _ hot: Bool, _ down: Bool) {
                        guard let r = frame, hot || down else { return }
                        let fill = down ? pigment(0xf3cd82) : Color.white
                        g.fill(paintEdge(r.insetBy(dx:1,dy:1),4,0.4),with:.color(fill.opacity(0.85)))
                    }
                    tint(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                    tint(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                }
                if let r = c.pinButton {
                    Slab(r, hot: c.hoveredControl == .pin, down: c.pressedControl == .pin, small: true).draw(&g)
                }
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g, size in
                    let x = glint(t, side ? size.height : size.width)
                    let light = GraphicsContext.Shading.linearGradient(
                        Gradient(colors: [.clear, .white.opacity(0.78), .clear]),
                        startPoint: side ? CGPoint(x: 0,y: x-48) : CGPoint(x: x-48,y: 0),
                        endPoint: side ? CGPoint(x: 0,y: x+48) : CGPoint(x: x+48,y: 0))
                    for p in gleams {
                        let b = p.boundingRect
                        if abs(x - (side ? b.midY : b.midX)) < 48 + (side ? b.height : b.width)/2 {
                            g.stroke(p, with: light, lineWidth: 1.35)
                        }
                    }
                }
            }
        }
    }
}

func glint(_ time: Double, _ length: CGFloat) -> CGFloat {
    CGFloat(time * 14).truncatingRemainder(dividingBy: length + 96) - 48
}

// Sample straight runs at constant spacing so long knife edges retain their grain.
func paintEdge(_ r: CGRect, _ radius: CGFloat, _ amplitude: CGFloat, phase: CGFloat = 0) -> Path {
    let d = min(radius, min(r.width,r.height)*0.4)
    let inner = r.insetBy(dx: d, dy: d)
    var p = Path()
    func point(_ x: CGFloat, _ y: CGFloat, _ angle: CGFloat) -> CGPoint {
        let s = x + y * 1.27 + phase
        let ripple = 0.55*sin(s*0.15) + 0.31*sin(s*0.33) + 0.14*cos(s*0.64)
        let buildup = amplitude > 1.5 ? 0.48*cos(0.51*s+sin(s*0.32)) : 0
        let h = d + amplitude*max(-1,min(1,ripple+buildup))
        return CGPoint(x: x + cos(angle)*h, y: y + sin(angle)*h)
    }
    let corners = [CGPoint(x: inner.minX,y: inner.minY), CGPoint(x: inner.maxX,y: inner.minY),
                   CGPoint(x: inner.maxX,y: inner.maxY), CGPoint(x: inner.minX,y: inner.maxY)]
    for i in 0..<4 {
        let a = corners[i], b = corners[(i+1)%4]
        let theta = CGFloat(i-1) * .pi/2
        for j in 0..<7 {
            let q = point(a.x,a.y,theta - CGFloat(7-j)*CGFloat.pi/14)
            if p.isEmpty { p.move(to: q) } else { p.addLine(to: q) }
        }
        let count = max(1,Int(hypot(b.x-a.x,b.y-a.y)/1.4))
        for j in 0...count {
            let t = CGFloat(j)/CGFloat(count)
            p.addLine(to: point(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t,theta))
        }
    }
    p.closeSubpath()
    return p
}

struct Slab {
    let rect: CGRect
    let raised, down, small: Bool

    init(_ frame: CGRect, hot: Bool, down: Bool, small: Bool = false) {
        self.small = small
        self.down = down
        raised = hot && !down
        let inset: CGFloat = small ? 0.9 : down ? 2.8 : hot ? -1.0 : 2.25
        rect = frame.insetBy(dx: inset, dy: inset).offsetBy(dx: 0, dy: down ? 0.7 : 0)
    }

    func contour(_ depth: CGFloat) -> Path {
        paintEdge(rect.insetBy(dx: depth, dy: depth), max(1, (small ? 4 : 7)-depth),
                  small ? 0.38 : raised ? 0.96 : 1.12, phase: small ? 0 : 11*depth/lip)
    }

    var lip: CGFloat { (small ? 0.43 : 1) * (raised ? 7.15 : down ? 2.1 : 3.65) }

    func draw(_ g: inout GraphicsContext) {
        guard rect.width > 5, rect.height > 5 else { return }
        let edge = contour(0)
        let h = lip
        // Offset sections of the raised bead towards the light. The outer
        // slope casts down and right, the inner slope into the cream.
        func layer(_ depth: CGFloat, _ shift: CGFloat, _ color: Int, _ alpha: Double = 1) {
            let path = contour(depth*h).offsetBy(dx: shift*h*0.77, dy: shift*h)
            g.fill(path,with: .color(pigment(color).opacity(alpha)))
        }
        // Feather the contact shadow with progressively shorter offsets.
        for i in (1...5).reversed() {
            let distance = CGFloat(i)*h*0.105
            g.fill(edge.offsetBy(dx: distance*0.74,dy:distance),
                   with:.color(pigment(0x080e37).opacity(raised ? 0.24 : 0.17)))
        }
        layer(0,0,raised ? 0x747180 : 0xbcb5ae)
        layer(0.14,-0.11,raised ? 0xb1aeb4 : 0xdad0ba)
        layer(0.28,-0.21,raised ? 0xd6cebd : 0xf3e3c2)
        layer(0.4,-0.28,0xfff5d9)
        layer(0.46,-0.25,0xffffff)
        layer(0.64,-0.07,raised ? 0xffffff : 0xfffae7)
        layer(0.69,-0.03,0xffefc9)
        layer(0.76,0.02,raised ? 0xbdb7b0 : 0xe4d7bc)
        layer(0.88,0.03,raised ? 0xe9dcc2 : 0xf4e6c9)
        let face = contour(h)
        let tones = down ? [0xe7be80,0xffe7b8] :
            (raised ? [0xffe6af,0xfff2ce,0xffedbc] : [0xffeac0,0xfff5dc,0xffefc8,0xfff7dc])
        g.fill(face,with: .linearGradient(Gradient(colors: tones.map(pigment)),
            startPoint: CGPoint(x: rect.midX,y: rect.minY),endPoint: CGPoint(x: rect.midX,y: rect.maxY)))
        guard !small else { return }
        // Knife facets are clipped to the shoulder of the bead.
        var shoulder = edge
        shoulder.addPath(face)
        var knife = g
        knife.clip(to: shoulder, style: FillStyle(eoFill: true))
        for i in 0..<4 {
            let across = i%2 == 0
            let length = across ? rect.width : rect.height
            let u = length * (0.08 + 0.22*(1+sin(rect.midX+CGFloat(i)*3.7)))
            let span = min(length-u-2, length*0.54)
            func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                let a = i < 2 ? u+x*span : length-u-x*span
                let b = i < 2 ? y*h : (across ? rect.height : rect.width)-y*h
                return CGPoint(x: rect.minX+(across ? a : b),y: rect.minY+(across ? b : a))
            }
            var swipe = Path()
            swipe.move(to: point(0,0.78))
            swipe.addQuadCurve(to: point(1,0.23),control: point(0.68,0.06))
            swipe.addLine(to: point(0.91,0.84))
            swipe.addQuadCurve(to: point(0,0.59),control: point(0.37,0.54))
            let lift = i < 2 ? 0.16*h : 0.09*h
            knife.fill(swipe.offsetBy(dx:lift*0.7,dy:lift),with:.color(pigment(0x787187).opacity(0.24)))
            knife.fill(swipe,with: .color(.white.opacity(i < 2 ? 0.98 : 0.64)))
            knife.fill(swipe.offsetBy(dx:-lift,dy:-lift),with:.color(.white.opacity(0.45)))
        }
    }
}

struct PaintMix {
    mutating func width() -> CGFloat { 6+2*sample() }
    var state: UInt64 = 721
    mutating func sample() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1
        return CGFloat(state >> 40)/16777216
    }
}

private func brushwork(_ g: inout GraphicsContext, _ size: CGSize, _ side: Bool) {
    let length = side ? size.height : size.width
    let breadth = side ? size.width : size.height
    var mix = PaintMix()
    let colors = [0x18277c,0x154ab3,0x206dc6,0x78bde4,0xf59309,0xffce25]
    func xy(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
        side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
    }
    // Each paint load is broad through its belly, then pulls away to a tip.
    func dab(_ a: CGPoint, _ c: CGPoint, _ bend: CGFloat, _ index: Int) {
        let dx = c.x-a.x, dy = c.y-a.y
        let distance = max(0.01,hypot(dx,dy))
        let nx = -dy/distance, ny = dx/distance
        let width = mix.width()
        func at(_ t: CGFloat, _ d: CGFloat) -> CGPoint {
            CGPoint(x:a.x+dx*t+nx*d,y:a.y+dy*t+ny*d)
        }
        var load = Path()
        load.move(to:at(0,-width*0.27))
        load.addQuadCurve(to:at(1,0),control:at(0.44,bend-width*0.94))
        load.addQuadCurve(to:at(0,width*0.31),control:at(0.51,bend+width*0.78))
        load.addQuadCurve(to:at(0,-width*0.27),control:at(-0.22,0))
        g.fill(load.offsetBy(dx:0.6,dy:0.95),with:.color(pigment(0x070e36).opacity(0.8)))
        g.fill(load,with:.color(pigment(colors[index])))
        let light = index >= 4 ? pigment(0xfff7a5) : pigment(0xc5edff)
        for k in -1...1 {
            let d = CGFloat(k)*width*0.195
            var ridge = Path()
            ridge.move(to:at(0.04,d+0.075*bend))
            ridge.addQuadCurve(to:at(0.73+mix.sample()*0.06,d*0.5+bend*0.35),control:at(0.40,bend*0.73+d*1.22))
            g.stroke(ridge.offsetBy(dx:0.38,dy:0.48),with:.color(pigment(0x110e36).opacity(0.48)),lineWidth:0.98)
            g.stroke(ridge.offsetBy(dx:-0.26,dy:-0.39),with:.color(light.opacity(k == 0 ? 0.78 : 0.41)),lineWidth:k == 0 ? 1.1 : 0.74)
        }
    }
    for lane in -2...Int(breadth/5)+2 {
        let y = CGFloat(lane)*5
        var x = -12*mix.sample()
        func flow(_ u: CGFloat) -> CGFloat {
            y + 5*sin(u*0.041+y*0.07) + 3*cos(u*0.079-y*0.04)
        }
        while x < length {
            let end = x+9+mix.sample()*7
            let tone = mix.sample()
            let gold = sin(x*0.066+y*0.31)+cos(y*0.46-x*0.025) > 0.86
            let ink = gold ? (tone > 0.47 ? 4 : 5) : Int(tone*3.55)
            let turn: CGFloat = sin(x*0.052+y*0.15)>0 ? 1 : -1
            dab(xy(x,flow(x)),xy(end,flow(end)),turn*(4+mix.sample()*3),ink)
            x = end-3.5
        }
    }
    // Advance by brush length along contracting spirals. Leave the controls quiet.
    var x: CGFloat = 14
    var upper = true
    while x < length-56 {
        let radius = min(breadth*0.58,12+mix.sample()*22)
        let y = upper ? 5+mix.sample()*4 : breadth-5-mix.sample()*4
        let sign: CGFloat = mix.sample()<0.5 ? -1 : 1
        let phase = mix.sample()*6.28
        for arm in 0..<2 {
            var t: CGFloat = 0
            func point(_ f: CGFloat) -> CGPoint {
                let angle = phase+sign*f*7.45+CGFloat(arm)*3.07
                let r = radius*(1-f*0.91)
                return xy(x+1.42*r*cos(angle),y+r*sin(angle))
            }
            while t < 0.94 {
                let delta = (9+5*mix.sample())/(7.45*radius*(1-0.91*t))
                let next = min(1,t+delta)
                let tone = mix.sample()
                let warm = arm == 0 && sin(phase+5*t) > -0.22
                let ink = warm ? 4+Int(tone*2) : (arm == 0 ? 2 : 0)+Int(tone*2)
                let bend = (side ? sign : -sign)*(3.8+mix.sample()*2.2)
                dab(point(t),point(next),bend,ink)
                t += delta*0.82
            }
        }
        upper.toggle()
        x += 76+mix.sample()*70
    }
}

func rim(_ size: CGSize) -> Path {
    paintEdge(CGRect(origin: .zero,size:size).insetBy(dx:1.66,dy:1.66),6,1.65)
}

private struct Ground: View, Equatable {
    let side: Bool
    let dimensions: CGSize
    var body: some View {
        Canvas { g, size in
            let outline = rim(size)
            g.clip(to: outline)
            g.fill(outline, with: .color(pigment(0x102968)))
            brushwork(&g, size, side)
            g.stroke(outline,with:.color(pigment(0xffedbc).opacity(0.55)),lineWidth:1.1)
        }
    }
}
