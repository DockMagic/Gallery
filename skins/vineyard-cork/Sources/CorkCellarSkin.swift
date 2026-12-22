import DockMagicKit
import SwiftUI

func pigment(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

struct CorkCellarSkin: DockSkin {
    let id = "cork-cellar"
    let name = "Cork Cellar"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: pigment(0x83062c).opacity(0.22),
                   selected: pigment(0x981237).opacity(0.2), text: pigment(0xfff5d7),
                   secondaryText: pigment(0xffe2b5), separator: pigment(0xffce8a))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g,s in tray(&g,s,c) }
            Vintage(c:c)
        }
    }
}

struct Grain {
    var seed: UInt64 = 735
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 40)/16777216
    }
}

func wash(_ rect: CGRect, _ colors: [Int]) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors.map(pigment)), startPoint:CGPoint(x:0,y:rect.minY),
                    endPoint:CGPoint(x:0,y:rect.maxY))
}

func tray(_ g: inout GraphicsContext,_ s: CGSize,_ c: SkinContext) {
    let bounds = CGRect(origin:.zero,size:s)
    let side = c.edge != .bottom
    let breadth = min(s.width,s.height)
    g.fill(Path(roundedRect:bounds,cornerRadius:7),with:wash(bounds,[0x764328,0x361a10,0x24100c]))
    let slab = Path(roundedRect:bounds.insetBy(dx:1.8,dy:1.8),cornerRadius:5.5)
    g.stroke(slab,with:.color(pigment(0xefaa62)),lineWidth:0.65)
    g.clip(to:slab)
    g.fill(slab,with:wash(bounds,[0xffce86,0xcd874c,0x994d2a]))
    var rng = Grain()
    for (ink,alpha) in [(0x7c3815,0.34),(0xffe1a0,0.47),(0x49200f,0.68),(0xffbc6c,0.38)] {
        var p = Path()
        for i in 0..<Int(s.width*s.height/6) {
            if i % 256 == 255 {
                g.fill(p,with:.color(pigment(ink).opacity(alpha)))
                p = Path()
            }
            let x = rng.next()*s.width, y = rng.next()*s.height
            let w = 0.45 + pow(rng.next(),3)*3.5
            let h = 0.35 + rng.next()*min(1.7,w)
            p.move(to:.init(x:x,y:y))
            p.addLine(to:.init(x:x+w*0.75,y:y-h*0.3))
            p.addLine(to:.init(x:x+w,y:y+h*0.65))
            p.addLine(to:.init(x:x+w*0.2,y:y+h))
            p.closeSubpath()
        }
        g.fill(p,with:.color(pigment(ink).opacity(alpha)))
    }
    // A glass foot leaves a heavier deposit along one arc.
    if let first = c.tiles.first, let last = c.tiles.last {
        let length = side ? last.maxY-first.minY : last.maxX-first.minX
        let count = max(1,min(5,Int(length/(breadth*4))))
        for i in 0..<count {
            let t = (CGFloat(i)+0.61)/CGFloat(count)
            let offset = breadth*(i%2 == 0 ? 0.39:0.61)
            let x = side ? offset:first.minX+t*length
            let y = side ? first.minY+t*length:offset
            let r = min(length*0.32,breadth*0.375)
            let stain = pigment(0x810326)
            let circle = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
            g.stroke(circle,with:.color(stain.opacity(0.52)),lineWidth:1.6)
            g.stroke(circle.trimmedPath(from:0.13,to:0.59),with:.color(stain.opacity(0.48)),lineWidth:3.6)
            g.fill(circle,with:.color(stain.opacity(0.14)))
        }
    }
    let slots = endSpaces(bounds, side:side, tiles:c.tiles, pin:c.pinButton,
                          divider:c.separator, buttons:[c.addButton,c.settingsButton].compactMap { $0 })
    for r in slots.leaves {
        leaf(g,CGPoint(x:r.midX,y:r.midY),r.width*0.96)
    }
    for r in slots.corks {
        cork(g,CGPoint(x:r.midX,y:r.midY),r.height*0.94,.pi/2)
    }
    for r in c.occupied {
        let plate = Path(roundedRect:r,cornerRadius:min(8,min(r.width,r.height)*0.27))
        g.fill(plate,with:.color(pigment(0x1d0907).opacity(0.69)))
        g.stroke(plate,with:.color(pigment(0x44180e).opacity(0.75)),lineWidth:1)
    }
}

// Reserve only empty end margins. The host owns all tile and control frames.
func endSpaces(_ bounds: CGRect, side: Bool, tiles: [CGRect], pin: CGRect?,
               divider: CGRect?, buttons: [CGRect]) -> (leaves:[CGRect], corks:[CGRect]) {
    let inner = bounds.insetBy(dx:2,dy:2)
    let blocked = tiles + buttons + [pin,divider].compactMap { $0 }
    var leaves = [CGRect](), corks = [CGRect]()
    func fits(_ rect: CGRect) -> Bool {
        inner.contains(rect) && !(blocked + leaves + corks).contains { $0.intersects(rect) }
    }
    func place(_ x: CGFloat,_ y: CGFloat,_ width: CGFloat,_ height: CGFloat, leaf: Bool) {
        let ratio: CGFloat = leaf ? 1 : 0.42
        let h = min(width/ratio,height)
        guard h >= (leaf ? 10 : 12) else { return }
        let r = CGRect(x:x+(width-h*ratio)/2,y:y+(height-h)/2,width:h*ratio,height:h)
        guard fits(r) else { return }
        if leaf { leaves.append(r) } else { corks.append(r) }
    }
    let controls = buttons.reduce(CGRect.null) { $0.union($1) }
    if side {
        let top = tiles.map { $0.minY }.min() ?? pin?.maxY ?? 20
        for x in [inner.minX, pin?.maxX ?? inner.maxX] {
            let end = x == inner.minX ? (pin?.minX ?? inner.maxX) : inner.maxX
            place(x,inner.minY,end-x,min(top-3,inner.width*0.4),leaf:true)
        }
        let base = max(divider?.maxY ?? 0,tiles.map { $0.maxY }.max() ?? 0)+1
        let y = max(base,inner.maxY-inner.width*0.5)
        if !controls.isNull {
            place(inner.minX,y,controls.minX-inner.minX,inner.maxY-y,leaf:false)
            place(controls.maxX,y,inner.maxX-controls.maxX,inner.maxY-y,leaf:false)
        } else {
            place(inner.minX,y,inner.width,inner.maxY-y,leaf:false)
        }
    } else {
        let left = tiles.map { $0.minX }.min() ?? divider?.minX ?? inner.midX
        let start = max(divider?.maxX ?? 0,tiles.map { $0.maxX }.max() ?? 0)+1
        let end = controls.isNull ? inner.maxX : controls.minX
        place(inner.minX,inner.minY,min(inner.height,left-inner.minX-1),inner.height,leaf:true)
        if leaves.isEmpty {
            place(start,inner.minY,end-start,inner.height,leaf:true)
        } else {
            place(start,inner.minY,end-start,inner.height,leaf:false)
        }
        if !controls.isNull {
            place(controls.maxX,inner.minY,inner.maxX-controls.maxX,inner.height,leaf:false)
        }
    }
    return (leaves,corks)
}

func leaf(_ context: GraphicsContext,_ center: CGPoint,_ size: CGFloat) {
    var g = context
    g.translateBy(x:center.x,y:center.y)
    g.scaleBy(x:size/100,y:size/100)
    let points: [CGPoint] = [
        .init(x:-7,y:24),.init(x:-32,y:31),.init(x:-30,y:22),.init(x:-46,y:14),
        .init(x:-24,y:6),.init(x:-42,y:-9),.init(x:-36,y:-11),.init(x:-44,y:-28),
        .init(x:-21,y:-23),.init(x:-14,y:-12),.init(x:-14,y:-33),.init(x:-9,y:-30),
        .init(x:2,y:-49),.init(x:15,y:-31),.init(x:19,y:-34),.init(x:16,y:-12),
        .init(x:26,y:-24),.init(x:46,y:-27),.init(x:38,y:-9),.init(x:43,y:-7),
        .init(x:24,y:7),.init(x:47,y:13),.init(x:31,y:21),.init(x:35,y:29),.init(x:8,y:24)]
    var blade = Path()
    blade.addLines(points)
    blade.closeSubpath()
    g.stroke(blade,with:.color(pigment(0x45300a)),lineWidth:4)
    g.fill(blade,with:wash(CGRect(x:0,y:-49,width:1,height:80),[0xf8ff77,0xb4ed46,0x478a21]))
    var veins = Path()
    for i in [3,7,12,17,21] {
        veins.move(to:.init(x:0,y:21))
        veins.addLine(to:points[i])
    }
    veins.move(to:.init(x:0,y:21))
    veins.addQuadCurve(to:.init(x:-19,y:46),control:.init(x:-1,y:40))
    g.stroke(veins,with:.color(pigment(0xffed90)),lineWidth:6)
}

func cork(_ context: GraphicsContext,_ center: CGPoint,_ length: CGFloat,_ angle: Double) {
    var g = context
    g.translateBy(x:center.x,y:center.y)
    g.rotate(by:.radians(angle))
    g.scaleBy(x:length/100,y:length/128)
    let body = CGRect(x:-48,y:-24,width:87,height:48)
    let p = Path(roundedRect:body,cornerRadius:9)
    g.stroke(p,with:.color(pigment(0x381508)),lineWidth:6)
    g.fill(p,with:wash(body,[0xffc473,0xffebb6,0xda9148,0x88421d]))
    for x in [-33,-26,19] {
        g.fill(Path(CGRect(x:x,y:-23,width:6,height:46)),with:.color(pigment(0x53200e)))
    }
    var rng = Grain()
    for _ in 0..<35 {
        g.fill(Path(ellipseIn:CGRect(x:rng.next()*70-42,y:rng.next()*39-21,width:5,height:2.8)),with:.color(pigment(0x79350f).opacity(0.68)))
    }
    let end = Path(ellipseIn:CGRect(x:21,y:-23,width:28,height:46))
    g.fill(end,with:.color(pigment(0x99022b)))
    g.stroke(end,with:.color(pigment(0xffcd80)),lineWidth:3)
}

struct WinePhase {
    let draw: Double
    let wet: Double
    let opacity: Double
    init(age: Double, released: Double?) {
        draw = min(1,0.22+age*2.6)
        wet = max(0,1-age/3.8)
        opacity = released.map { pow(max(0,1-$0/3.2),1.5) } ?? 1
    }
}

func wineLoop(_ rect: CGRect) -> Path {
    var path = Path()
    let a = rect.width/2, b = rect.height/2
    func bend(_ n: CGFloat, _ axis: CGFloat) -> CGFloat {
        let power = max(0.19,0.73*min(a,b)/axis)
        return axis * (n < 0 ? -1:1) * pow(abs(n),power)
    }
    for i in 0...192 {
        let theta = CGFloat(i)*CGFloat.pi/96 - 1.32
        let ripple = 0.27*sin(11*theta)+0.17*cos(19*theta)
        let pt = CGPoint(x:rect.midX+bend(cos(theta),a)+ripple*cos(theta),
                         y:rect.midY+bend(sin(theta),b)+ripple*sin(theta))
        if i == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
    }
    path.closeSubpath()
    return path
}

struct PrintMark {
    let frame: CGRect
    let start: Date
    var left: Date?
}

struct Vintage: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var marks: [PrintMark] = []
    @State private var now = Date()
    var target: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var body: some View {
        Canvas { g,s in
            let active = marks.last(where: { $0.left == nil })?.frame
            if !reduce {
                for m in marks where c.occupied.contains(m.frame) {
                    let phase = WinePhase(age:now.timeIntervalSince(m.start), released:m.left.map { now.timeIntervalSince($0) })
                    ring(g,m.frame,phase)
                }
            }
            if let t = target, reduce || active != t {
                ring(g,t,WinePhase(age:0.35,released:nil))
            }
        }
        .task(id: target) {
            guard !reduce else { return }
            let start = Date()
            now = start
            marks.removeAll { $0.frame == target || !c.occupied.contains($0.frame) }
            for i in marks.indices where marks[i].left == nil { marks[i].left = start }
            if let t = target { marks.append(PrintMark(frame:t,start:start)) }
            marks = Array(marks.suffix(8))
            while !Task.isCancelled {
                let age = now.timeIntervalSince(start)
                marks.removeAll { m in m.left.map { now.timeIntervalSince($0) >= 3.2 } ?? false }
                if marks.isEmpty || age >= 3.8 { break }
                try? await Task.sleep(nanoseconds:age < 0.33 ? 55_000_000:125_000_000)
                if Task.isCancelled { return }
                now = Date()
            }
        }
    }
    func ring(_ context: GraphicsContext,_ r: CGRect,_ phase: WinePhase) {
        var g = context
        g.opacity = phase.opacity
        let path = wineLoop(r)
        let w = min(3.6,min(r.width,r.height)*0.105)
        func arc(_ lo: CGFloat,_ hi: CGFloat,_ color: Int,_ width: CGFloat,_ alpha: Double) {
            let end = min(hi,phase.draw)
            guard end > lo else { return }
            g.stroke(path.trimmedPath(from:lo,to:end),with:.color(pigment(color).opacity(alpha)),
                     style:StrokeStyle(lineWidth:w*width,lineCap:.round))
        }
        g.stroke(path,with:.color(pigment(0xa00632).opacity(0.84)),lineWidth:w+1.2)
        arc(0,1,0xeb1446,0.86,0.87)
        arc(0.34,0.51,0xc00032,1.2,1)
        arc(0,1,0xff6370,0.37,0.48+phase.wet*0.52)
        arc(0.02,0.14,0xffdfb9,0.28,phase.wet)
        arc(0.39,0.47,0xffb89c,0.29,phase.wet)
        arc(0.78,0.83,0xffdbbb,0.29,phase.wet)
    }
}
