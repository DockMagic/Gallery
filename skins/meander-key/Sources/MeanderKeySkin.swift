import DockMagicKit
import SwiftUI

func metal(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct MeanderKeySkin: DockSkin {
    let id = "meander-key"
    let name = "Meander Key"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: metal(0xfff4dc), secondaryText: metal(0xe4d4b9), separator: metal(0xbe905d))
    }
    func background(_ c: SkinContext) -> some View { Stone(c: c) }
}

struct Stone: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack {
            Canvas { g, size in
                slab(&g, size)
                for i in c.tiles.indices {
                    let frame = KeyFrame(c, i)
                    g.fill(Path(frame.face), with: .linearGradient(Gradient(colors: [metal(0x171719), metal(0x09090b)]), startPoint: frame.face.origin, endPoint: CGPoint(x: frame.face.midX, y: frame.face.maxY)))
                }
                for cornersOnly in [false,true] {
                    for i in c.tiles.indices {
                        let shared: Int? = i == 0 ? nil : (c.edge == .bottom ? 3 : 0)
                        KeyFrame(c,i).draw(&g,0,false,omit:shared,cornersOnly:cornersOnly)
                    }
                }
            }
            March(c: c, reduce: reduce)
        }
    }

    func slab(_ g: inout GraphicsContext, _ size: CGSize) {
        let side = c.edge != .bottom
        let length = side ? size.height : size.width
        let width = side ? size.width : size.height
        func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
        }
        var rim = Path()
        let s = min(4.3, width/9, length/9)
        rim.move(to: p(2*s,0))
        for (x,y) in [(length-2*s,0.0),(length-2*s,s),(length-s,s),(length-s,2*s),(length,2*s),(length,width-2*s),(length-s,width-2*s),(length-s,width-s),(length-2*s,width-s),(length-2*s,width),(2*s,width),(2*s,width-s),(s,width-s),(s,width-2*s),(0,width-2*s),(0,2*s),(s,2*s),(s,s),(2*s,s)] {
            rim.addLine(to:p(x,y))
        }
        rim.closeSubpath()
        g.clip(to:rim)
        g.fill(rim, with: .color(metal(0x202023)))
        // Fixed mineral flecks only on exposed stone, batched by tone.
        var seed: UInt32 = 336
        func sample() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 8) / 16777216
        }
        var pale = Path()
        var dark = Path()
        for _ in 0..<Int(length*width/2) {
            let point = p(length*sample(),width*sample())
            if c.tiles.contains(where: { $0.contains(point) }) { continue }
            let grain = CGRect(origin:point,size:CGSize(width:0.45+sample()*0.85,height:0.35+sample()*0.6))
            if sample() < 0.5 { pale.addRect(grain) } else { dark.addRect(grain) }
        }
        g.fill(pale,with:.color(.white.opacity(0.075)))
        g.fill(dark,with:.color(.black.opacity(0.31)))
        g.stroke(rim,with:.color(metal(0x080708)),lineWidth:4.2)
        g.stroke(rim,with:.color(metal(0xb9773e)),lineWidth:2.9)
        g.stroke(rim,with:.color(metal(0xf0c487)),lineWidth:1.15)
        func seat(_ rect: CGRect?, _ active: Bool, _ down: Bool) {
            guard let r = rect else { return }
            let d = min(r.width,r.height)-0.8
            let bowl = Path(ellipseIn:CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d))
            g.fill(bowl,with:.linearGradient(Gradient(colors:[metal(0x070709),metal(0x292729)]),startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
            g.stroke(bowl,with:.linearGradient(Gradient(colors:(down ? [0x8f5026,0xffc267] : active ? [0xffe596,0xffc153] : [0x73472d,0xe4b173]).map(metal)),startPoint:r.origin,endPoint:CGPoint(x:r.midX,y:r.maxY)),lineWidth:active ? 1.7 : 1)
        }
        seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
        seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
    }
}

struct KeyFrame {
    let box: CGRect
    let depth: CGFloat
    var face: CGRect { box.insetBy(dx:depth,dy:depth) }
    init(_ c: SkinContext,_ i: Int) {
        let r = c.tiles[i]
        let side = c.edge != .bottom
        let prev = i > 0 ? c.tiles[i-1] : nil
        let next = i+1 < c.tiles.count ? c.tiles[i+1] : nil
        let a = side ? r.minY : r.minX
        let b = side ? r.maxY : r.maxX
        let low = prev.map { side ? $0.maxY : $0.maxX } ?? a
        let high = next.map { side ? $0.minY : $0.minX } ?? b
        depth = min(side ? 6.65 : 5.9, (side ? c.size.width : c.size.height)/8)
        let start = prev == nil ? max(9.65,a-(side ? 1 : 5)) : (a+low-depth)/2
        let end = next == nil ? min((side ? c.size.height : c.size.width)-4,b+(side ? 1 : 4)) : (b+high+depth)/2
        box = side ? CGRect(x:2.8,y:start,width:c.size.width-5.6,height:end-start) : CGRect(x:start,y:2.8,width:end-start,height:c.size.height-5.6)
    }

    static func repeats(_ length: CGFloat, _ depth: CGFloat) -> Int {
        max(1, Int(((length-2*depth)/(depth*3.35)).rounded()))
    }

    static func boundary(_ j: Int, _ n: Int, _ head: CGFloat) -> CGFloat {
        guard j > 0, j < n, head > 0, head < CGFloat(n) else { return CGFloat(j) }
        // Open the joint ahead of the moving hook and close it behind.
        let delta = max(-1,min(1,(head-CGFloat(j))/2.8))
        let envelope = min(1,head,CGFloat(n)-head)
        return CGFloat(j) + 0.32*envelope*sin(.pi*delta)*pow(cos(.pi*delta/2),2)
    }

    static func rail(_ span: CGFloat,_ d: CGFloat,_ count: Int,_ head: CGFloat) -> Path {
        var line = Path()
        line.move(to:.zero)
        let pitch = span / CGFloat(count)
        var x: CGFloat = 0
        for j in 1...count {
            let end = j == count ? span : pitch*boundary(j,count,head)
            let unit = (end-x)/7
            for (u,v) in [(5,0),(5,2),(3,2),(3,1),(1,1),(1,3),(6,3),(6,0),(7,0)] {
                let px = u == 7 ? end : ((x+unit*CGFloat(u))*1024).rounded()/1024
                let py = d*CGFloat(v)/3
                line.addLine(to:CGPoint(x:px,y:py))
            }
            x = end
        }
        return line
    }

    func draw(_ g: inout GraphicsContext,_ fraction: CGFloat,_ down: Bool,omit: Int? = nil, cornersOnly: Bool = false) {
        let d = depth
        let w = box.width, h = box.height
        let corners = [box.origin,CGPoint(x:box.maxX-d,y:box.minY),CGPoint(x:box.maxX-d,y:box.maxY-d),CGPoint(x:box.minX,y:box.maxY-d)]
        let nx = Self.repeats(w,d), ny = Self.repeats(h,d)
        let counts = [nx,ny,nx,ny]
        let total = CGFloat(2*(nx+ny))
        let bronze = [0xc4884c,0xe5ac69,0xac693b]
        let gold = down ? [0xdb782f,0xffb947,0xc26521] : [0xffda4d,0xfff6ad,0xffd33e]
        func inlay(_ ctx: inout GraphicsContext,_ line: Path,_ lit: Bool) {
            let weight = d*0.243
            ctx.stroke(line,with:.color(metal(lit ? 0xad621c : 0x522c17)),lineWidth:weight+0.42)
            ctx.stroke(line,with:.linearGradient(Gradient(colors:(lit ? gold : bronze).map(metal)),startPoint:.zero,endPoint:CGPoint(x:0,y:d)),lineWidth:weight)
        }
        var offset: CGFloat = 0
        for side in 0..<4 {
            let n = counts[side]
            let q = min(CGFloat(n),max(0,fraction*total-offset))
            offset += CGFloat(n)
            if cornersOnly || omit == side || (fraction > 0 && q == 0) { continue }
            let span = (side%2 == 0 ? w : h)-2*d
            guard span > 0 else { continue }
            var ctx = g
            // Parallel edges use identical coordinates, including shared seams.
            let vertical = side%2 == 1
            let origin = [CGPoint(x:d,y:0),CGPoint(x:w,y:d),CGPoint(x:d,y:h-d),CGPoint(x:d,y:d)][side]
            ctx.translateBy(x:box.minX+origin.x,y:box.minY+origin.y)
            if vertical { ctx.rotate(by:.degrees(90)) }
            let reverse = side >= 2
            let head = reverse ? CGFloat(n)-q : q
            let line = Self.rail(span,d,n,head)
            ctx.fill(Path(CGRect(x:0,y:-1.1,width:span,height:d+2.2)),with:.color(metal(0x100f10)))
            inlay(&ctx,line,false)
            if q > 0 {
                let part = q/CGFloat(n)
                let lit = reverse ? line.trimmedPath(from:1-part,to:1) : line.trimmedPath(from:0,to:part)
                inlay(&ctx,lit,true)
            }
        }
        if fraction == 0 && !cornersOnly { return }
        offset = 0
        for j in 0..<4 {
            let joined = omit == j || omit == (j+3)%4
            let lit = fraction > 0 && fraction*total >= offset
            offset += CGFloat(counts[j])
            if joined || (fraction > 0 && !lit) { continue }
            var ctx = g
            ctx.translateBy(x:corners[j].x,y:corners[j].y)
            let socket = CGRect(x:0,y:0,width:d,height:d)
            ctx.fill(Path(socket),with:.color(metal(0x0d0c0c)))
            inlay(&ctx,Path(socket),lit)
        }
    }
}

struct March: View {
    let c: SkinContext
    let reduce: Bool
    @State private var levels: [Int:Double] = [:]
    @State private var last: Double?
    static func advance(_ level: Double,_ dt: Double,_ entering: Bool) -> Double {
        let next = entering ? level+dt/3 : level-dt/0.45
        return next < 1e-9 ? 0 : next > 1-1e-9 ? 1 : next
    }

    var body: some View {
        let target = c.pressedIndex ?? c.hoveredIndex
        let instant = reduce || c.isPreview
        let moving = !instant && (levels.keys.contains { $0 != target } ||
            (target.map { levels[$0,default:0] < 1 && c.pressedIndex == nil } ?? false))
        ZStack {
            Canvas { g,_ in
                if !instant {
                    for (i,value) in levels where i != target && c.tiles.indices.contains(i) {
                        KeyFrame(c,i).draw(&g,value,false)
                    }
                }
                if let i = target, c.tiles.indices.contains(i) {
                    let down = c.pressedIndex == i
                    let amount = down || reduce ? 1 : c.isPreview ? 0.52 : levels[i,default:0]
                    if amount > 0 { KeyFrame(c,i).draw(&g,amount,down) }
                }
            }
            if moving {
                DMAnimation(c, fps:30) { t in
                    Color.clear.onChange(of:t, initial:true) { _,now in
                        defer { last = now }
                        guard let last else { return }
                        let dt = min(0.08,max(0,now-last))
                        var next = levels
                        for (i,v) in levels where i != target {
                            let value = Self.advance(v,dt,false)
                            next[i] = value > 0 ? value : nil
                        }
                        if let i = target {
                            next[i] = c.pressedIndex == i ? 1 : Self.advance(levels[i,default:0],dt,true)
                        }
                        levels = next
                    }
                }.onDisappear { last = nil }
            }
        }
        .onChange(of:c.pressedIndex) { _,i in
            if let i { levels[i] = 1 }
        }
        .onChange(of:reduce) { _,_ in levels = [:] }
    }
}
