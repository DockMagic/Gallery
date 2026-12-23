import DockMagicKit
import SwiftUI

private func pigment(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

struct BuncheongBrushSkin: DockSkin {
    let id = "buncheong-brush"
    let name = "Buncheong Brush"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: pigment(0x321e15),
                   secondaryText: pigment(0x563829), separator: pigment(0x402d20))
    }
    func background(_ c: SkinContext) -> some View { Pottery(c: c) }
}

struct Slab {
    let tile: CGRect
    let side: Bool
    var face: CGRect {
        if side {
            return tile.insetBy(dx: min(4.2, tile.width*0.067), dy: min(2, max(-1.5,(tile.height-56)/2)))
        }
        let wide = tile.width > tile.height*1.35
        return tile.insetBy(dx: wide ? -1 : min(0,max(-1,(tile.width-63)/2)), dy: wide ? min(5.5,tile.height*0.082) : min(0,max(-1,(tile.height-63)/2)))
    }
}

private struct Pottery: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var target: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        return nil
    }
    var body: some View {
        let controls: [(CGRect?,Bool,Bool)] = [
            (c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin),
            (c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
            (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)]
        let size = c.size
        if BrushRun.drawable(size) {
            ZStack {
                ClayBar(side:side,tiles:c.tiles,controls:controls)
                if let target, c.dockVisible || c.isPreview {
                    StrokeEvent(slab:Slab(tile:target,side:side),preview:c.isPreview,reduce:reduce,pressed:c.pressedIndex != nil)
                        .id(target.origin.x + target.origin.y)
                }
            }
            .frame(width:size.width,height:size.height)
        }
    }
}

struct BrushRun {
    let x, width, seed: CGFloat

    static func drawable(_ size: CGSize) -> Bool {
        size.width.isFinite && size.height.isFinite && size.width > 6 && size.height > 6
    }

    static func row(_ row: Int, length: CGFloat, breadth: CGFloat) -> [BrushRun] {
        guard drawable(CGSize(width:length,height:breadth)) else { return [] }
        // Even a transient narrow layout gets a finite number of brush marks.
        let scale = max(32, min(breadth*4,length*0.85),length/128)
        let limit = Int(ceil((length+35)/(scale*0.34)))
        var x: CGFloat = -35
        var marks: [BrushRun] = []
        for index in 0..<limit {
            if x >= length { break }
            let seed = CGFloat(row*17 + index)
            let width = scale*(0.66+0.28*sin(seed*31.7))
            marks.append(BrushRun(x:x,width:width,seed:seed))
            x += width*0.90
        }
        return marks
    }
}

struct ClayBar: View {
    let side: Bool
    let tiles: [CGRect]
    let controls: [(CGRect?,Bool,Bool)]
    var body: some View {
        Canvas { g,size in
            guard BrushRun.drawable(size) else { return }
            let bounds = CGRect(origin: .zero,size: size)
            let clay = formedClay(size,side)
            g.clip(to: clay)
            g.fill(clay, with: wash([0x354e43,0x698579,0x5e786c,0x536f60,0x38564b],bounds,side))
            var wheel = g
            if side { wheel.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            let length = side ? size.height : size.width
            let breadth = side ? size.width : size.height
            // Reserve the central clay between slabs for the short tapered ends.
            if let first = tiles.first, let last = tiles.last {
                let start = side ? first.midY:first.midX
                let end = side ? last.midY:last.midX
                let margin = min(13,breadth*0.17)
                if end > start {
                    var exposed = Path(CGRect(x:0,y:0,width:length,height:breadth))
                    exposed.addRect(CGRect(x:start,y:margin,width:end-start,height:breadth-2*margin))
                    wheel.clip(to:exposed,style:FillStyle(eoFill:true))
                }
            }
            for row in 0...3 {
                let y = [14.0,breadth-14,breadth*0.34,breadth*0.7][row]
                for mark in BrushRun.row(row,length:length,breadth:breadth) {
                    brush(&wheel,mark.x,y,mark.width,row < 2 ? 22 : 19,mark.seed,row < 2 ? 0.84 : 0.35)
                }
            }
            g.stroke(clay,with:.color(pigment(0x35271e).opacity(0.72)),lineWidth:6)
            g.stroke(clay,with: wash([0xe1e8ce,0x9da890,0x38322a],bounds,false),lineWidth:2.7)
            for (i,tile) in tiles.enumerated() {
                let r = Slab(tile:tile,side:side).face
                plate(&g,r,CGFloat(i)*7.39,side,false,false)
            }
            for (r,hot,down) in controls {
                if let r { plate(&g,r.insetBy(dx:1,dy:1),r.midX+r.midY,side,true,hot || down) }
            }
        }
    }
}

private func wash(_ colors:[Int],_ r:CGRect,_ across:Bool) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors.map(pigment)),startPoint:r.origin,
                    endPoint:CGPoint(x:across ? r.maxX:r.minX,y:across ? r.minY:r.maxY))
}

// Sample straight stretches with different wavelengths, joining them with soft corners.
private func outline(_ r:CGRect,_ radius:CGFloat,_ rough:CGFloat,_ seed:CGFloat) -> Path {
    let a = min(radius,min(r.width,r.height)*0.32)
    var p = Path()
    p.move(to:CGPoint(x:r.minX+a,y:r.minY))
    let corners = [CGPoint(x:r.maxX,y:r.minY),CGPoint(x:r.maxX,y:r.maxY),
                   CGPoint(x:r.minX,y:r.maxY),r.origin]
    for (i,b) in corners.enumerated() {
        let u:CGFloat = [1,0,-1,0][i], v:CGFloat = [0,1,0,-1][i]
        let d = (u == 0 ? r.height:r.width)-2*a
        let n = max(2,Int(d/2))
        for j in 1...n {
            let t = CGFloat(j)/CGFloat(n)
            let s = seed + CGFloat(i)*13 + d*t
            let h = rough*sin(.pi*t)*(0.76*sin(s*0.12)+0.28*sin(s*0.37)+0.15*sin(s*1.94))
            let l = a+d*(1-t)
            p.addLine(to:CGPoint(x:b.x-u*l-v*h,y:b.y-v*l+u*h))
        }
        p.addQuadCurve(to:CGPoint(x:b.x-v*a,y:b.y+u*a),control:b)
    }
    p.closeSubpath()
    return p
}

// The ends are formed independently, in coordinates along the bar.
func formedClay(_ size: CGSize, _ side: Bool) -> Path {
    let w = side ? size.height : size.width
    let h = side ? size.width : size.height
    let a = min(1,w/64,h/45)
    var p = Path()
    p.move(to:CGPoint(x:16*a,y:1))
    p.addCurve(to:CGPoint(x:w-18*a,y:1.6),control1:CGPoint(x:w*0.3,y:3),control2:CGPoint(x:w*0.73,y:0))
    p.addCurve(to:CGPoint(x:w-5*a,y:h*0.38),control1:CGPoint(x:w+8*a,y:1),control2:CGPoint(x:w-7*a,y:h*0.22))
    p.addCurve(to:CGPoint(x:w-11*a,y:h-4*a),control1:CGPoint(x:w-4*a,y:h*0.6),control2:CGPoint(x:w+7*a,y:h-1))
    p.addQuadCurve(to:CGPoint(x:w-42*a,y:h-1.5),control:CGPoint(x:w-24*a,y:h-6*a))
    p.addLine(to:CGPoint(x:23*a,y:h-1))
    p.addCurve(to:CGPoint(x:5*a,y:h*0.62),control1:CGPoint(x:-9*a,y:h),control2:CGPoint(x:5*a,y:h*0.9))
    p.addCurve(to:CGPoint(x:6*a,y:9*a),control1:CGPoint(x:6*a,y:h*0.45),control2:CGPoint(x:-6*a,y:14*a))
    p.addQuadCurve(to:CGPoint(x:16*a,y:1),control:CGPoint(x:14*a,y:8*a))
    p.closeSubpath()
    return side ? p.applying(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) : p
}

// Individual hairs follow a shared arc and fan apart as the brush lifts.
private func brush(_ g:inout GraphicsContext,_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ seed:CGFloat,_ opacity:Double) {
    let step = height/10
    for i in 0..<10 {
        let z = CGFloat(i)-4.5
        let phase = seed+z*3.7
        let start = 0.036*(1+sin(phase))
        let end = 0.92+0.08*cos(phase*1.4)
        var p = Path()
        for j in 0...48 {
            let f = CGFloat(min(j,48-j))/24
            let t = start+f*(end-start)
            let fan = f*f*f
            let arc = 5.4*sin(t*3.4+seed)+sin(t*7+seed)*0.7
            let center = y+arc+step*z*(1+0.32*fan)+fan*sin(phase)
            let thickness = step*(0.39+0.12*sin(phase)-0.26*fan)
            let q = CGPoint(x:x+width*t,y:center+(j<24 ? -thickness:thickness))
            if j == 0 { p.move(to:q) } else { p.addLine(to:q) }
        }
        p.closeSubpath()
        g.fill(p,with:.color(pigment(i%3 == 1 ? 0xe3e3cc:0xfffcec).opacity(opacity)))
    }
}

struct SlipEdge {
    let width: CGFloat
    let seed: CGFloat
    let swells: [(start: CGFloat, span: CGFloat, height: CGFloat)]

    init(width: CGFloat, seed: CGFloat) {
        self.width = width
        self.seed = seed
        var pieces: [(CGFloat,CGFloat,CGFloat)] = []
        var x: CGFloat = 3
        let count = max(1,Int(((width-6)/20).rounded()))
        for i in 0..<count {
            let remaining = width-3-x
            let after = CGFloat(count-i-1)
            let phase = seed*1.61+CGFloat(i)*2.23
            let low = max(8,remaining-30*after)
            let high = min(30,remaining-8*after)
            let span = after == 0 ? remaining : low+(high-low)*(0.51+0.43*cos(phase))
            let height = (i%2 == 0 ? 1.0 : -1.0)*(1.23+0.26*sin(phase+0.7))
            pieces.append((x,span,height))
            x += span
        }
        swells = pieces
    }

    func wave(_ x: CGFloat) -> CGFloat {
        guard x > 3, x < width-3,
              let piece = swells.first(where: { x < $0.start+$0.span }) else { return 0 }
        let t = (x-piece.start)/piece.span
        return piece.height*(1-cos(2 * .pi*t))/2
    }

    var roots: [CGFloat] {
        [0.14+0.035*sin(seed),0.34+0.04*cos(seed),0.79+0.065*sin(seed+1)]
    }

    func hairLength(_ index: Int) -> CGFloat {
        let lengths: [CGFloat] = [4.7,2.3,3.4]
        return lengths[(index+Int(abs(seed)))%lengths.count]
    }

    func endOffset(_ t: CGFloat) -> CGFloat {
        let envelope = sin(.pi*t)
        return envelope*envelope*(1.22*sin(2 * .pi*t+seed)+0.36*cos(4 * .pi*t-seed))
    }
}

private func plate(_ g:inout GraphicsContext,_ r:CGRect,_ seed:CGFloat,_ side:Bool,_ small:Bool,_ hot:Bool) {
    if small {
        let rim = outline(r,5,1,seed)
        g.stroke(rim,with:wash([0xfffbea,0xbac2a9,0x94977d],r,false),lineWidth:3.5)
        g.fill(rim,with:wash([0xfaf8ea,0xedead7],r,false))
        if hot { g.stroke(rim,with:.color(.white),lineWidth:3) }
        return
    }

    var b = g
    b.translateBy(x:r.minX,y:r.minY)
    if side { b.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
    let w = side ? r.height:r.width, h = side ? r.width:r.height
    guard min(w,h)>9 else { return }
    let bounds = CGRect(x:0,y:0,width:w,height:h)
    var rim = Path()
    rim.move(to:CGPoint(x:3,y:0))
    for edge in 0...1 {
        let profile = SlipEdge(width:w,seed:seed+CGFloat(edge)*3.7)
        func point(_ x:CGFloat,_ y:CGFloat) -> CGPoint {
            edge == 0 ? CGPoint(x:x,y:y) : CGPoint(x:w-x,y:h-y)
        }
        for x in stride(from:CGFloat(3),to:w-3,by:1) {
            rim.addLine(to:point(x,profile.wave(x)))
        }
        rim.addQuadCurve(to:point(w,3),control:point(w,0))
        for j in 1...36 {
            let t = CGFloat(j)/36
            rim.addLine(to:point(w+profile.endOffset(t),3+t*(h-6)))
        }
        rim.addQuadCurve(to:point(w-3,h),control:point(w,h))
    }
    rim.closeSubpath()
    // Offset the same irregular silhouette for the clay shadow and raised lip.
    for (dy,color,alpha) in [(3.2,0x31483e,0.62),(1.9,0xa2a78f,1.0),(-1.0,0xfffdec,0.9)] {
        var layer = b
        layer.translateBy(x:0,y:dy)
        layer.fill(rim,with:.color(pigment(color).opacity(alpha)))
    }
    b.fill(rim,with:wash([0xfaf8ea,0xf6f3e4,0xf1efde,0xedead7],bounds,side))
    for edge in 0...1 {
        var lip = b
        if edge == 1 { lip.translateBy(x:w,y:h); lip.scaleBy(x:-1,y:-1) }
        let k = seed+CGFloat(edge)*3.7
        let profile = SlipEdge(width:w,seed:k)
        // Dry furrows enter the surface at a shallow angle and run out of pigment.
        for i in 0..<(w > 108 ? 2:1) {
            let start = w*(0.13+0.48*CGFloat(i)+0.07*sin(k))
            let span = min(w*0.31,26+7*cos(k+CGFloat(i)))
            let y = profile.wave(start)
            var cut = Path()
            cut.move(to:CGPoint(x:start,y:y-0.8))
            cut.addQuadCurve(to:CGPoint(x:start+span,y:1.8),control:CGPoint(x:start+span*0.43,y:1.7))
            cut.addQuadCurve(to:CGPoint(x:start,y:y-0.8),control:CGPoint(x:start+span*0.33,y:4))
            lip.fill(cut,with:.color(pigment(0x657f70).opacity(0.88)))
        }
        // The start of this edge meets the other long edge's terminal curve.
        let end = SlipEdge(width:w,seed:seed+CGFloat(1-edge)*3.7)
        for (i,root) in profile.roots.enumerated() {
            let y = h*root
            let x = -end.endOffset((h-y-3)/(h-6))
            let length = profile.hairLength(i)
            let tip = CGPoint(x:x-length,y:y+0.64*sin(k+CGFloat(i)*2))
            var hair = Path()
            hair.move(to:CGPoint(x:x+0.45,y:y-0.55))
            hair.addQuadCurve(to:tip,control:CGPoint(x:x-length*0.4,y:tip.y-0.52))
            hair.addQuadCurve(to:CGPoint(x:x+0.45,y:y+0.55),control:CGPoint(x:x-length*0.4,y:tip.y+0.27))
            hair.closeSubpath()
            lip.fill(hair,with:.color(pigment(0xfffbe9)))
        }
    }
}

private struct StrokeEvent: View {
    let slab: Slab
    let preview,reduce,pressed: Bool
    @State private var elapsed: CGFloat = 0
    var body: some View {
        WetSlip(slab:slab,time:preview ? 0.83 : reduce ? 1.8 : elapsed,pressure:pressed ? 1:0)
            .animation(reduce ? nil:.easeOut(duration:0.2),value:pressed)
            .onAppear {
                if !preview && !reduce {
                    withAnimation(.linear(duration:1.8)) { elapsed = 1.8 }
                }
            }
    }
}

struct Pass {
    let time: CGFloat
    var travel: CGFloat { min(1,max(0,time/1.2)) }
    var wet: CGFloat { min(1,max(0,(1.8-time)/0.6)) }
}

private struct WetSlip: View, Animatable {
    let slab: Slab
    var time,pressure:CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(time,pressure) }
        set { time = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        Canvas { g,size in
            guard min(slab.face.width,slab.face.height) > 14 else { return }
            let pass = Pass(time:time)
            let r = slab.face
            guard pass.travel > 0, BrushRun.drawable(size) else { return }
            let wide = !slab.side && r.width > r.height*1.35
            let zone = slab.tile.insetBy(dx:slab.side ? -3:-4.5,dy:slab.side ? -2.9:-5.5)
            let core = r.insetBy(dx:slab.side ? 2.8:0,dy:wide ? 2.5:0)
            g.clip(to:formedClay(size,slab.side))
            var mask = outline(zone,8,0.6,2)
            mask.addRoundedRect(in:core,cornerSize:CGSize(width:4,height:4))
            g.clip(to:mask,style:FillStyle(eoFill:true))
            let length = 2*(r.width+r.height)
            let t = pass.travel
            let split = min(1,min(t,1-t)*length/28)
            let dx = (zone.width-core.width)*0.5
            let dy = (zone.height-core.height)*0.5
            // Use the same stations on every strand so they turn the corners together.
            func strand(_ fraction:CGFloat,_ tip:CGFloat,_ phase:CGFloat, groove: Bool = false) -> Path {
                let radius:CGFloat = 4
                let a = core.width-2*radius
                let b = core.height-2*radius
                let distances = [a,b,a,b]
                let corners = [CGPoint(x:core.maxX-radius,y:core.minY+radius),
                               CGPoint(x:core.maxX-radius,y:core.maxY-radius),
                               CGPoint(x:core.minX+radius,y:core.maxY-radius),
                               CGPoint(x:core.minX+radius,y:core.minY+radius)]
                let turn:CGFloat = .pi*3.5
                let perimeter = 2*(a+b)+turn*4
                var walked:CGFloat = 0
                var line = Path()
                for i in 0..<4 {
                    let d = distances[i]
                    let n = max(1,Int(d/2))
                    for j in 0..<(n+8) {
                        let straight = min(1,CGFloat(j)/CGFloat(n))
                        let arc = max(0,CGFloat(j-n)/8)
                        let angle = (CGFloat(i)-1+arc)*CGFloat.pi/2
                        let distance = walked+d*straight+turn*arc
                        let fan = min(1,max(0,(tip*perimeter-distance-12)/60))
                        let ripple = 0.03*sin(distance*0.095)+0.027*fan*cos(distance*0.16+phase)
                        let spread = groove ? 0.086*sin(distance*0.077+phase) : 0.054*sin((fraction-0.33)*6 * .pi)
                        let f = fraction+spread*fan+ripple
                        let end = corners[i]
                        let x = end.x-(1-straight)*d*[1,0,-1,0][i]+cos(angle)*(radius+dx*f)
                        let y = end.y-(1-straight)*d*[0,1,0,-1][i]+sin(angle)*(radius+dy*f)
                        if i == 0 && j == 0 { line.move(to:CGPoint(x:x,y:y)) }
                        else { line.addLine(to:CGPoint(x:x,y:y)) }
                    }
                    walked += d+turn
                }
                line.closeSubpath()
                return line
            }
            func swipe(_ path:Path,_ start:CGFloat,_ end:CGFloat,_ width:CGFloat,_ color:Int,_ alpha:Double) {
                guard end > start && alpha > 0 else { return }
                let section = path.trimmedPath(from:start,to:end)
                g.stroke(section,with:.color(pigment(color).opacity(alpha)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
            }
            // Load the head densely. Farther back the film separates into tufts.
            let lag:[CGFloat] = [9,5,3,6,2,0,1,4,2,5,8,6]
            for (index,delay) in lag.enumerated() {
                let f = (CGFloat(index)+0.5)/12
                let tip = t-delay*split/length
                let line = strand(f,tip,CGFloat(index))
                let width:CGFloat = 1.2+0.18*cos(CGFloat(index))+0.25*pressure
                swipe(line,0,tip,width,0xfff9e3,0.91)
                for layer in 1...4 {
                    let span = CGFloat(layer)*min(0.105,26/length)
                    swipe(line,max(0,tip-span),tip,1.95+pressure*0.3,0xffffff,pass.wet*0.51)
                }
            }
            for (f,delay) in [(0.31,18.0),(0.69,32.0)] {
                let tip = max(0,t-delay*split/length)
                let line = strand(f,tip,f*8,groove:true)
                swipe(line,0,tip,f < 0.5 ? 1.12:0.85,0x536e60,0.63)
            }
            if pressure > 0 {
                for part:CGFloat in [0.24,0.74] {
                    swipe(strand(0.72,t,1),part,part+18*pressure/length,5.5,0xffffff,1)
                }
            }
        }
    }
}
