import DockMagicKit
import SwiftUI

struct PebbledLeatherSkin: DockSkin {
    let id = "pebbled-leather"
    let name = "Pebbled Leather"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.05),
                   text: Color(white: 0.045), secondaryText: Color(white: 0.095),
                   separator: .black.opacity(0.72))
    }
    func background(_ c: SkinContext) -> some View {
        Leather(c: c)
    }
}

enum Impact {
    static func squash(_ t: Double) -> Double {
        let stops = [(0.0,0.0),(0.23,1.0),(0.49,-0.38),(0.70,0.15),(0.87,-0.05),(1.0,0.0)]
        for (a,b) in zip(stops,stops.dropFirst()) where t <= b.0 {
            let u = max(0,(t-a.0)/(b.0-a.0))
            return a.1 + (b.1-a.1)*(1-cos(.pi*u))*0.5
        }
        return 0
    }
}

// Geometry is expressed along the bar. Vertical Docks transpose it once.
struct Channels {
    let length, height, k: CGFloat
    let slots: [CGRect]
    let active: Int?
    let push: CGFloat

    var boundaries: [CGFloat] {
        guard let first = slots.first, let last = slots.last else { return [] }
        let pad = min(3, max(1.8, first.minX * 0.35))
        return [first.minX-pad] + zip(slots,slots.dropFirst()).map { ($0.maxX+$1.minX)/2 } + [last.maxX+pad]
    }

    var inset: CGFloat { height * (k > 1.05 ? 0.107 : 0.133) }
    var cap: CGFloat { min(height*0.44,length*0.24) }

    // Offset the tips against the crown, keeping the bow inside the gap.
    func offsets(_ i:Int) -> (tip:CGFloat,crown:CGFloat) {
        let direction: CGFloat = active == i ? -1 : active == i-1 ? 1 : 0
        let sign: CGFloat = i.isMultiple(of:2) ? -1 : 1
        let tip = (-sign * 1.35 - direction*push*0.85)*k
        let crown = min(2.5,max(-2.5,sign*0.82*k + direction*push*2.8*k))
        return (tip,crown)
    }

    func divider(_ i:Int, _ x:CGFloat) -> Path {
        let (tip,crown) = offsets(i)
        var p = Path()
        p.move(to:CGPoint(x:x+tip,y:inset))
        p.addQuadCurve(to:CGPoint(x:x+tip,y:height-inset),
                       control:CGPoint(x:x+2*crown-tip,y:height/2))
        return p
    }

    // Fill the four concave fillets of a joint with rubber.
    var fillets: Path {
        var p = Path()
        for (i,x) in boundaries.enumerated() where i > 0 {
            let (tip,crown) = offsets(i)
            let radius = min(8*k, (height-2*inset)*0.24)
            let reach = radius + 2.1*k
            let u = reach/(height-2*inset)
            let bend = 4*u*(1-u)*(crown-tip)
            for sy: CGFloat in [-1,1] {
                for sx: CGFloat in [-1,1] {
                    func point(_ dx:CGFloat,_ dy:CGFloat) -> CGPoint {
                        CGPoint(x:x+tip+dx,y:(sy>0 ? inset : height-inset)+sy*dy)
                    }
                    let edge = sx*2.1*k
                    p.move(to:point(0,0))
                    p.addLine(to:point(sx*reach,0))
                    p.addLine(to:point(sx*reach,2*k))
                    p.addCurve(to:point(bend+edge,reach),
                               control1:point(edge+sx*radius*0.43,2*k),
                               control2:point(edge+bend*0.65,reach-radius*0.56))
                    p.addLine(to:point(bend,reach))
                    p.closeSubpath()
                }
            }
        }
        return p
    }

    func rail(_ bottom:Bool, _ edges:[CGFloat]) -> Path {

        func point(_ x:CGFloat, _ y:CGFloat) -> CGPoint {
            CGPoint(x:x,y:bottom ? height-y : y)
        }
        var p = Path()
        let rim = min(4*k,cap*0.32)
        let leading = min(rim,2.1)
        let rise = height/2-inset
        let start = min(cap,(edges.dropFirst().first ?? length/2)-5*k)
        p.move(to:point(leading,height/2))
        p.addCurve(to:point(start,inset),control1:point(leading,height/2-rise*0.552),
                   control2:point(start-(start-leading)*0.552,inset))
        for (i,pair) in zip(edges,edges.dropFirst()).enumerated() {
            let a = i == 0 ? start : pair.0
            let b = pair.1
            let delta = (active == i ? push*3.3 : 0)*k
            let d = min((b-a)*0.23,22*k)
            p.addCurve(to:point((a+b)/2,inset+delta),
                       control1:point(a+d,inset),control2:point(a+d,inset+delta))
            p.addCurve(to:point(b,inset),
                       control1:point(b-d,inset+delta),control2:point(b-d,inset))
        }
        let end = max(length-cap, edges.last ?? length/2)
        p.addLine(to:point(end,inset))
        p.addCurve(to:point(length-rim,height/2),
                   control1:point(end+(length-rim-end)*0.552,inset),
                   control2:point(length-rim,height/2-rise*0.552))
        return p
    }

    var network: Path {
        let edges = boundaries
        var p = rail(false,edges)
        p.addPath(rail(true,edges))
        for (i,x) in edges.enumerated() where i > 0 { p.addPath(divider(i,x)) }
        return p
    }
}

private struct Leather: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let h = side ? c.size.width : c.size.height
        let k = min(1.65,max(0.88,h/50))
        let outline = RoundedRectangle(cornerRadius:h*0.46,style:.continuous)
        let active = c.pressedIndex ?? c.hoveredIndex
        let still = reduce || !c.dockVisible
        ZStack {
            Grain(k:k)
            PanelSlot(c:c,side:side,k:k,active:active,still:still)
                .id([active ?? -1, c.pressedIndex ?? -1, still ? 1 : 0])
        }
        .overlay(outline.strokeBorder(LinearGradient(colors:[.white.opacity(0.48),.clear,.black.opacity(0.52)],startPoint:.top,endPoint:.bottom),lineWidth:1.6*k))
        .clipShape(outline)
    }
}

private struct PanelSlot: View {
    let c: SkinContext
    let side: Bool
    let k: CGFloat
    let active: Int?
    let still: Bool
    @State private var phase = 0.0

    var body: some View {
        Surface(c:c,side:side,k:k,active:active,phase:still ? 1 : phase)
            .onAppear {
                if active != nil && c.pressedIndex == nil && !still && !c.isPreview {
                    withAnimation(.linear(duration:1.12)) { phase = 1 }
                }
            }
    }
}

private struct Surface: View, Animatable {
    let c: SkinContext
    let side: Bool
    let k: CGFloat
    let active: Int?
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let t = c.isPreview ? 0.30 : phase
            let pressed = c.pressedIndex != nil
            let push = pressed ? 1.12 : Impact.squash(t)
            let h = side ? size.width : size.height
            let length = side ? size.height : size.width
            if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            let slots = c.tiles.map { r in
                side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
            }
            let channels = Channels(length:length,height:h,k:k,slots:slots,active:active,push:push)
            let edges = channels.boundaries
            let deep = Color(red:1,green:0.45,blue:0.10)
            let light = Color(red:1,green:0.72,blue:0.31)
            let face = Gradient(colors:[.clear,deep.opacity(0.36),light.opacity(0.70),
                                        light.opacity(0.70),deep.opacity(0.36),.clear])
            for (i,pair) in zip(edges,edges.dropFirst()).enumerated() {
                let (a,b) = pair
                let rect = CGRect(x:a,y:0,width:b-a,height:h)
                let path = Path(rect)
                g.fill(path,with:.linearGradient(face,startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
                if active == i {
                    var layer = g
                    let inset = channels.inset + k*push*3.3
                    layer.clip(to:Path(rect.insetBy(dx:0,dy:inset)))
                    layer.fill(path,with:.color(pressed ? .black.opacity(0.09) : .yellow.opacity(0.11)))
                    if !pressed && t > 0 && t < 1 {
                        let x = a+(b-a)*(t*1.9-0.32)
                        let radius = min(34*k,max(17*k,(b-a)*0.24))
                        let spot = CGPoint(x:x,y:h*(0.38+0.2*t))
                        let glow = Gradient(colors:[.white.opacity(0.32),.yellow.opacity(0.11),.clear])
                        layer.fill(path,with:.radialGradient(glow,center:spot,startRadius:0,endRadius:radius))
                        let center = side ? CGPoint(x:spot.y,y:spot.x) : spot
                        if side { layer.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                        let shine = Gradient(colors:[.white,.white.opacity(0.86),.clear])
                        let glints = Grain(k:k).highlights(center,radius)
                        layer.fill(glints,with:.radialGradient(shine,center:center,startRadius:0,endRadius:radius))
                    }
                }
            }
            for rect in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
                let center = CGPoint(x:side ? rect.midY : rect.midX,y:side ? rect.midX : rect.midY)
                let area = CGRect(x:center.x-11,y:center.y-11,width:22,height:22)
                g.fill(Path(area),with:.radialGradient(Gradient(colors:[light.opacity(0.76),.clear]),center:center,startRadius:3,endRadius:11))
            }
            g.fill(channels.fillets,with:.color(Color(white:0.065)))
            var seams = channels.network
            if !side, let add = c.addButton, let gear = c.settingsButton {
                let a = side ? add.midY : add.midX
                let b = side ? gear.midY : gear.midX
                let x = (a+b)/2 - 6*k
                seams.move(to:CGPoint(x:x-14*k,y:h*0.12))
                seams.addQuadCurve(to:CGPoint(x:x-14*k,y:h*0.88),control:CGPoint(x:x+2*k,y:h/2))
            }
            func stroke(_ width:CGFloat,_ color:Color,_ y:CGFloat) {
                var pen = g
                pen.translateBy(x:0.38*y*k,y:y*k)
                pen.stroke(seams,with:.color(color),style:StrokeStyle(lineWidth:width*k,lineCap:.round))
            }
            stroke(5.7,.black.opacity(0.30),-0.38)
            stroke(4.9,.yellow.opacity(0.47),0.55)
            stroke(4.35,Color(white:0.035),0)
            stroke(2.8,Color(white:0.21),-0.25)
            stroke(2.1,Color(white:0.09),0.28)
        }
    }
}

// The dense grain is static. Only the translucent faces and channels animate.
private struct Grain: View {
    let k: CGFloat
    var pitch: CGFloat { min(2.68,max(2.34,2.46*k)) }
    var width: CGFloat { (pitch*32).rounded() }
    var height: CGFloat { (pitch*0.866*32).rounded() }

    // Only revisit the nubs beneath the moving reflection.
    func highlights(_ center:CGPoint,_ radius:CGFloat) -> Path {
        var p = Path()
        let dx = width/32, dy = height/32
        let x0 = max(0,Int((center.x-radius)/dx)-1)
        let y0 = max(0,Int((center.y-radius)/dy)-1)
        for j in y0...max(y0,Int((center.y+radius)/dy)+1) {
            for i in x0...max(x0,Int((center.x+radius)/dx)+1) {
                let nub = Nub(i,j,dx,dy)
                p.addEllipse(in:nub.glint.insetBy(dx:-0.23,dy:-0.21))
            }
        }
        return p
    }

    var body: some View {
        Canvas { g,size in
            guard let patch = g.resolveSymbol(id:0) else { return }
            for j in 0...Int(size.height/height) {
                for i in 0...Int(size.width/width) {
                    g.draw(patch,at:CGPoint(x:CGFloat(i)*width,y:CGFloat(j)*height),anchor:.topLeading)
                }
            }
        } symbols: {
            ForEach([0],id:\.self) { _ in
                Canvas { g,size in
                    drawGrain(&g,size)
                }
                .frame(width:width,height:height)
            }
        }
    }
}

private struct Nub {
    let body, glint: CGRect
    init(_ i:Int,_ j:Int,_ dx:CGFloat,_ dy:CGFloat) {
        var state = UInt64(45+(j%32)*32+i%32)
        func rand() -> CGFloat {
            state = state &* 6364136223846793005 &+ 1
            return CGFloat(state >> 48)/65536
        }
        let x = (CGFloat(i)+CGFloat(j%2)*0.5+rand()*0.09)*dx
        let y = CGFloat(j)*dy+rand()*0.09*dx
        let r = dx*(0.421+rand()*0.048)
        body = CGRect(x:x-r,y:y-r,width:r*2,height:r*1.94)
        glint = CGRect(x:x-r*0.62,y:y-r*0.78,width:r*0.99,height:r*0.58)
    }
}

private func drawGrain(_ g:inout GraphicsContext,_ size:CGSize) {
    g.fill(Path(CGRect(origin:.zero,size:size)),with:.color(Color(red:0.89,green:0.34,blue:0.055)))
    for j in 0...32 {
        var nubs = Path()
        var glints = Path()
        for i in 0...32 {
            let nub = Nub(i,j,size.width/32,size.height/32)
            nubs.addEllipse(in:nub.body)
            glints.addEllipse(in:nub.glint)
        }
        var shadow = g
        shadow.translateBy(x:0.16,y:0.37)
        shadow.fill(nubs,with:.color(.black.opacity(0.52)))
        g.fill(nubs,with:.color(Color(red:1,green:0.55,blue:0.13)))
        g.fill(glints,with:.color(.white.opacity(0.65)))
    }
}
