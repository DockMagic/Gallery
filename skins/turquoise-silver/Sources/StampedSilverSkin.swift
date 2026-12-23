import DockMagicKit
import SwiftUI

struct StampedSilverSkin: DockSkin {
    let id = "stamped-silver"
    let name = "Stamped Silver"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: metal(0x222326),
                   secondaryText: metal(0x35363a), separator: metal(0xe2dfd6))
    }
    func background(_ c: SkinContext) -> some View { Cuff(c: c) }
}

func metal(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16 & 255)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

func ramp(_ values: [Int], _ start: CGPoint, _ end: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: values.map(metal)), startPoint: start, endPoint: end)
}

func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func oval(_ p: CGPoint, _ rx: CGFloat, _ ry: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x: p.x-rx,y: p.y-ry,width: rx*2,height: ry*2))
}
func clamp(_ a: CGFloat) -> CGFloat { min(1,max(0,a)) }

struct Hammer {
    var state: UInt64
    mutating func next() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(state >> 40) / 16777216
    }
}

struct Cuff: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let side = c.edge != .bottom
        let live = c.dockVisible && !reduce && !c.isPreview
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                Band(c: c, side: side).draw(&g)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let mount = Mount(r: r, side: side, bar: c.size, index: i)
                let pressed = c.pressedIndex == i
                let hover = pressed || c.hoveredIndex == i
                let travel: CGFloat = hover ? (c.isPreview ? 0.53 : 1) : 0
                Setting(m: mount, progress: travel, pressure: pressed ? 1 : 0)
                    .animation(live ? .easeInOut(duration: 0.16) : nil, value: pressed)
                    .animation(live ? .timingCurve(0.33,0.12,0.64,0.94,duration: hover ? 0.9 : 0.62) : nil, value: travel)
                    .id(live)
                    .background(Satin(m:mount))
                    .frame(width: mount.canvas.width, height: mount.canvas.height)
                    .offset(x: mount.canvas.minX, y: mount.canvas.minY)
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

struct CuffProfile {
    let w: CGFloat
    let h: CGFloat
    let side: Bool
    var taper: CGFloat { min(w*0.24,h*0.91) }
    var cut: CGFloat { h*0.078 }

    func boundary(_ d: CGFloat) -> Path {
        let radius = min(taper*0.58,h*0.224,side ? 13 : h)
        let lead = min(taper,side ? 24 : 34)
        let rise = side ? cut : min(cut,3.4)
        let nose = min(radius,side ? 10 : 12)
        var p = Path()
        p.move(to: point(d,h*0.5))
        p.addLine(to: point(d,rise+nose))
        p.addQuadCurve(to: point(nose,rise+d), control:point(d,rise+d+1))
        p.addCurve(to:point(lead,d),control1:point(lead*0.51,rise*0.75+d),control2:point(lead*0.64,d))
        let tail = side ? min(taper,40) : taper
        p.addLine(to:point(w-tail,d))
        p.addCurve(to:point(w-radius,cut+d),control1:point(w-tail*0.64,d),control2:point(w-tail*0.51,cut*0.75+d))
        p.addQuadCurve(to:point(w-d,cut+radius),control:point(w-d,cut+d+1))
        p.addLine(to:point(w-d,h-cut-radius))
        p.addQuadCurve(to:point(w-radius,h-cut-d),control:point(w-d,h-cut-d-1))
        p.addCurve(to:point(w-tail,h-d),control1:point(w-tail*0.51,h-cut*0.75-d),control2:point(w-tail*0.64,h-d))
        p.addLine(to:point(lead,h-d))
        p.addCurve(to:point(nose,h-rise-d),control1:point(lead*0.64,h-d),control2:point(lead*0.51,h-rise*0.75-d))
        p.addQuadCurve(to:point(d,h-rise-nose),control:point(d,h-rise-d-1))
        p.closeSubpath()
        return p
    }

    var solderLimit: Path {
        let path = boundary(1.35)
        return side ? path.applying(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) : path
    }
}

struct Band {
    let c: SkinContext
    let side: Bool
    // Work in cuff coordinates, with the controls at the far end.
    func draw(_ g: inout GraphicsContext) {
        let w = side ? c.size.height : c.size.width
        let h = side ? c.size.width : c.size.height
        if side {
            g.concatenate(CGAffineTransform(a: 0,b: 1,c: 1,d: 0,tx: 0,ty: 0))
        }
        let profile = CuffProfile(w:w,h:h,side:side)
        func boundary(_ d: CGFloat) -> Path { profile.boundary(d) }
        let taper = profile.taper
        let cut = profile.cut
        let top = point(0,0), bottom = point(0,h)
        g.fill(boundary(0),with:.color(metal(0x1a191b)))
        g.fill(boundary(0.65),with:ramp([0xeae6dc,0x797980,0x38373c,0xbab6ab,0x45434a,0x9999a0],top,bottom))
        g.fill(boundary(2),with:ramp([0xaca9a6,0x4a494e,0x37373b,0x575659,0xa3a0a0],top,bottom))
        var rng = Hammer(state: 347)
        var grain = g
        grain.clip(to:boundary(2))
        for _ in 0..<Int(w*0.9) {
            let center = point(rng.next()*w,rng.next()*h)
            let tint = rng.next() > 0.5 ? Color.white : .black
            let radius = 3+15*rng.next()
            let patina = Gradient(colors:[tint.opacity(0.13),.clear])
            grain.fill(oval(center,radius,radius),with:.radialGradient(patina,center:center,startRadius:0,endRadius:radius))
        }
        let controls = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
        func orient(_ r: CGRect) -> CGRect {
            side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
        }
        let buttons = controls.map(orient)
        let mounts = c.tiles.enumerated().map { Mount(r:$1,side:side,bar:c.size,index:$0) }
        let keepClear = mounts.flatMap { m -> [CGRect] in
            if m.wide { return [CGRect(x:m.r.minX-4,y:0,width:m.r.width+8,height:h)] }
            let frame = orient(m.track).insetBy(dx:-4*m.unit,dy:-3.54*m.unit)
            return [frame] + m.stones.map { p in
                orient(CGRect(x:p.x-13*m.unit,y:p.y-9*m.unit,width:26*m.unit,height:18*m.unit))
            }
        }
        let divider = c.separator.map(orient)
        // A staggered set of hand punches, with complete impressions at both ends.
        let insideBand = boundary(1.2)
        if !side {
            // Fit the whole punch, including the bright lip, between the rolled
            // outer edge and the rope. Leave the tapered shoulders to the bezels.
            for m in mounts where m.wide {
                for lower in [false,true] {
                    let margin = lower ? h-m.track.maxY : m.track.minY
                    let room = margin-0.57*m.rope-2.1
                    guard room > 2.2 else { continue }
                    let y = 1.25+room/2
                    let start = max(35,m.r.minX+(lower ? 5 : 26*m.bezelUnit+5))
                    let end = min(w-taper,m.r.maxX-(lower ? 26*m.bezelUnit+5 : 5))
                    var x = start
                    var dot = rng.next() > 0.5
                    while x < end {
                        let width = dot ? min(room,3.4+rng.next()*0.55) : 8.3+rng.next()*2.1
                        guard x+width < end else { break }
                        let angle = (lower ? 0 : CGFloat.pi)+(rng.next()-0.5)*0.59
                        punch(g,point(x+width/2, lower ? h-y : y),width,dot,angle,
                              maxHeight:room)
                        x += width+4+rng.next()*3.3
                        dot.toggle()
                    }
                }
            }
            for row in 0...4 {
                var x: CGFloat = 9 + rng.next()*4
                var n = row
                while x < w-7 {
                    let dot = n % 2 == 1
                    let scale = min(1.4,h/77)
                    let d = scale*(dot ? 4.7+rng.next()*1.1 : 9.15+rng.next()*1.48)
                    let shoulder = cut*pow(max(0,1-min(x,w-x)/taper),1.4)
                    let margin = 5.81*scale + shoulder
                    let y = margin+(h-margin*2)*CGFloat(row)/4+(rng.next()-0.5)*0.53
                    let b = CGRect(x:x-d*0.5,y:y-d*0.371,width:d,height:d*0.768)
                    let inside = insideBand.contains(b.origin) && insideBand.contains(point(b.maxX,b.maxY))
                    let free = !buttons.contains { $0.insetBy(dx:-1,dy:-1).intersects(b) }
                        && divider?.insetBy(dx:-2,dy:-2).intersects(b) != true
                    let between = !keepClear.contains { $0.intersects(b) }
                    if free && inside && between {
                        punch(g,point(x,y),d,dot,(row == 4 ? 0 : 3.14) + (rng.next()-0.5)*0.88)
                    }
                    x += (dot ? 10.6 : 12.7)*scale+rng.next()*5.3
                    n += 1
                }
            }
        } else {
            if let pin = c.pinButton {
                let scale = min(1.5,h/77)
                for dir: CGFloat in [-1,1] {
                    punch(g,point(pin.midY,pin.midX+dir*19*scale),10.4*scale,false,dir*0.26+(dir > 0 ? 3.14 : 0))
                }
            }
        }
        for (i,r) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
            guard let r else { continue }
            let button: SkinControl = i == 0 ? .add : (i == 1 ? .settings : .pin)
            let a = orient(r)
            let center = point(a.midX,a.midY)
            let rad = min(a.width,a.height)*0.49
            let u = point(center.x,center.y-rad), v = point(center.x,center.y+rad)
            g.fill(oval(center,rad+1,rad+1),with:ramp([0x151418,0x28272c,0xe0dcd1],u,v))
            g.fill(oval(center,rad-0.4,rad-0.4),with:ramp([0xffffff,0x777579,0x29292b],u,v))
            let face = c.pressedControl == button ? [0x949499,0xdad8d5] :
                (c.hoveredControl == button ? [0xffffff,0xe4e9ec] : [0xf0eeea,0xc2c2c4])
            g.fill(oval(center,rad-2,rad-2),with:ramp(face,u,v))
        }
    }

    func punch(_ context: GraphicsContext,_ pos: CGPoint,_ d: CGFloat,_ dot: Bool,_ angle: CGFloat, maxHeight: CGFloat? = nil) {
        var g = context
        g.translateBy(x:pos.x,y:pos.y)
        let r = d/2
        var moon = Path()
        moon.move(to:point(-r,-r*0.64))
        moon.addCurve(to:point(r,-r*0.64),control1:point(-r*1.04,r*1.16),control2:point(r*1.05,r*1.16))
        moon.addCurve(to:point(-r,-r*0.64),control1:point(r*0.46,r*0.12),control2:point(-r*0.45,r*0.12))
        moon.closeSubpath()
        var p = dot ? oval(.zero,r,r*0.95) : moon.applying(CGAffineTransform(rotationAngle:angle))
        if let maxHeight {
            let bounds = p.boundingRect
            let scale = min(1,maxHeight/bounds.height)
            p = p.offsetBy(dx:-bounds.midX,dy:-bounds.midY)
                .applying(CGAffineTransform(scaleX:1,y:scale)).offsetBy(dx:0,dy:-0.18)
        }
        let a = point(0,-r), b = point(0,r)
        g.fill(p.offsetBy(dx:0.25,dy:maxHeight == nil ? 0.80 : 0.56),with:.color(metal(0xe7e4dc)))
        g.stroke(p,with:.color(metal(0x49474b)),lineWidth:0.65)
        g.fill(p,with:ramp([0x0f0f12,0x1a191c,0x454448],a,b))
    }
}
