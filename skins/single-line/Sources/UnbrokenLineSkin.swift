import SwiftUI
import DockMagicKit

struct UnbrokenLineSkin: DockSkin {
    let id = "unbroken-line"
    let name = "Unbroken Line"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: .black,
                   secondaryText: .black, separator: .black.opacity(0.48))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    func background(_ c: SkinContext) -> some View { Paper(c: c) }
}

struct Route {
    var line = Path()
    var loops = [Path]()
    var seats = [(CGRect,Bool,Bool)]()
    var width: CGFloat
    var length: CGFloat = 0
    init(_ c: SkinContext) {
        let vertical = c.edge != .bottom
        self.init(h:vertical ? c.size.width : c.size.height,
                  end:vertical ? c.size.height : c.size.width,
                  vertical:vertical, left:c.edge == .left, tiles:c.tiles)
        if let pin = c.pinButton { seats.append((pin,c.hoveredControl == .pin,c.pressedControl == .pin)) }
        if let add = c.addButton { seats.append((add,c.hoveredControl == .add,c.pressedControl == .add)) }
        if let gear = c.settingsButton { seats.append((gear,c.hoveredControl == .settings,c.pressedControl == .settings)) }
    }

    // Walk the curves once at layout time. Distances keep the dot moving
    // at the same speed around the curls and along the straight runs.
    private var samples: [(CGFloat,CGPoint)] = []
    private mutating func measure() {
        var previous = CGPoint.zero
        line.forEach { element in
            let start = previous
            func record(_ p: CGPoint) {
                length += hypot(p.x-previous.x,p.y-previous.y)
                samples.append((length,p))
                previous = p
            }
            switch element {
            case .move(let p): previous = p; record(p)
            case .line(let p): record(p)
            case .curve(let p,let a,let b):
                for j in 1...16 {
                    let t = CGFloat(j)/16
                    let s = 1-t
                    func blend(_ x: CGFloat,_ y: CGFloat,_ z: CGFloat,_ w: CGFloat) -> CGFloat {
                        s*s*s*x + 3*s*s*t*y + 3*s*t*t*z + t*t*t*w
                    }
                    record(CGPoint(x:blend(start.x,a.x,b.x,p.x),y:blend(start.y,a.y,b.y,p.y)))
                }
            default: break
            }
        }
    }

    func position(_ distance: CGFloat) -> CGPoint {
        var lo = 0
        var hi = samples.count-1
        guard hi > 0 else { return .zero }
        while hi-lo > 1 {
            let mid = (lo+hi)/2
            if samples[mid].0 < distance { lo = mid } else { hi = mid }
        }
        let (a,p) = samples[lo]
        let (b,q) = samples[hi]
        let f = min(1,max(0,(distance-a)/max(0.0001,b-a)))
        return CGPoint(x:p.x+(q.x-p.x)*f,y:p.y+(q.y-p.y)*f)
    }

    // Reflect the seam curls outwards on the two vertical edges.
    init(h:CGFloat,end:CGFloat,vertical:Bool,left:Bool,tiles:[CGRect]) {
        let u = min(1.38,h/48)
        width = 1.3*u
        func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            if !vertical { return CGPoint(x:x,y:y) }
            return CGPoint(x:left ? h-y : y,y:x)
        }
        let top = 3.25*u
        let bottom = h - (vertical ? top : 2.8*u)
        line.move(to:point(0,bottom))
        var last: CGFloat = 0
        for (i,t) in tiles.enumerated() {
            let a = (vertical ? t.minY : t.minX) - (vertical ? 0 : 0.75)
            let b = (vertical ? t.maxY : t.maxX) + (vertical ? 0 : 0.75)
            let r = min((b-a)*0.34,(13.5+CGFloat(i*7%5)*0.55)*u)
            let upper = r*0.64
            let seam = i == 0 ? max(5.6*u,a-3*u) : (last+a)/2
            let k = min(u,seam/5)
            func curl(_ x:CGFloat,_ y:CGFloat) -> CGPoint { point(seam+x*k,bottom-y*k) }
            var loop = Path()
            loop.move(to:curl(max(-5,2-seam/k),0))
            loop.addCurve(to:curl(2.8,5.1),control1:curl(-1,0),control2:curl(2.8,2.8))
            loop.addCurve(to:curl(0,7.9),control1:curl(2.8,6.65),control2:curl(1.55,7.9))
            loop.addCurve(to:curl(-2.8,5.1),control1:curl(-1.55,7.9),control2:curl(-2.8,6.65))
            loop.addCurve(to:curl(5,0),control1:curl(-2.8,2.8),control2:curl(1,0))
            loop.addLine(to:point(b-r,bottom))
            loop.addCurve(to:point(b,bottom-r),control1:point(b-r*0.59,bottom),control2:point(b,bottom-r*0.59))
            loop.addLine(to:point(b,top+upper))
            loop.addCurve(to:point(b-upper,top),control1:point(b,top+upper*0.45),control2:point(b-upper*0.45,top))
            loop.addLine(to:point(a+upper,top))
            loop.addCurve(to:point(a,top+upper),control1:point(a+upper*0.45,top),control2:point(a,top+upper*0.45))
            loop.addLine(to:point(a,bottom-r))
            loop.addCurve(to:point(a+r,bottom),control1:point(a,bottom-r*0.59),control2:point(a+r*0.59,bottom))
            // The outgoing pen follows the exact same ink to the next seam.
            loop.forEach { element in
                switch element {
                case .move(let p), .line(let p): line.addLine(to:p)
                case .curve(let p,let q,let s): line.addCurve(to:p,control1:q,control2:s)
                default: break
                }
            }
            loops.append(loop)
            last = b
        }
        line.addLine(to:point(end,bottom))
        measure()
    }
}

let scarlet = Color(red:0.92,green:0.185,blue:0.055)

struct Paper: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let route = Route(c)
        let w = route.width
        ZStack {
            Canvas { g,size in
                let bounds = CGRect(origin:.zero,size:size)
                let cream = Color(red:1,green:0.975,blue:0.91)
                g.fill(Path(bounds),with:.color(cream))
                for (rect,hot,down) in route.seats {
                    let inset:CGFloat = c.edge == .bottom ? 2.0 : 0.7
                    let seat = Path(ellipseIn:rect.insetBy(dx:inset,dy:inset))
                    g.stroke(seat,with:.color(hot || down ? scarlet : .black),lineWidth:down ? 2.5 : hot ? 2 : 1.1)
                }
                g.stroke(route.line,with:.color(.black),lineWidth:w)
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, route.loops.indices.contains(i) {
                Trace(path:route.loops[i],width:w,pressed:c.pressedIndex == i,
                      preview:c.isPreview,instant:reduce || !c.dockVisible).id(i)
            }
            if !reduce && c.dockVisible {
                DMAnimation(c,fps:30) { time in
                    let duration = route.length/48
                    let fraction = time.truncatingRemainder(dividingBy:duration+35)/duration
                    if fraction < 1 {
                        let p = route.position(fraction*route.length)
                        Circle().fill(scarlet).overlay(Circle().strokeBorder(.black,lineWidth:1))
                            .frame(width:3.85*w,height:3.85*w).position(p)
                    }
                }
            }
        }
    }
}

struct Trace: View {
    let path: Path
    let width: CGFloat
    let pressed,preview,instant: Bool
    @State private var drawn = false
    var body: some View {
        let amount: CGFloat = pressed || instant ? 1 : preview ? 0.64 : drawn ? 1 : 0
        path.trim(from:0,to:amount)
            .stroke(pressed ? Color(red:0.7,green:0.09,blue:0.02) : scarlet,
                    style:StrokeStyle(lineWidth:width*(pressed ? 2.85 : 2.48),lineCap:.round,lineJoin:.round))
            .onAppear {
                if instant || preview { drawn = true }
                else { withAnimation(.easeInOut(duration:0.95)) { drawn = true } }
            }
    }
}
