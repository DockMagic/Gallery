import DockMagicKit
import SwiftUI

enum Delta {
    static func color(_ rgb: Int) -> Color {
        Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = 0x392417, muted = 0x57381f, sand = 0xfff4d7, shore = 0xefd5a2
    static func surge(_ age: Double) -> Double {
        let u = min(1, max(0, age/1.8))
        return 5 * (2*u - u*u)
    }
    static func radius(_ rect: CGRect) -> CGFloat {
        min(12, min(rect.width,rect.height)*0.21)
    }
}

struct BraidedRiverSkin: DockSkin {
    let id = "braided-river"
    let name = "Braided River"
    var colors: SkinColors {
        SkinColors(hover: .white.opacity(0.09), pressed: Delta.color(0xb77022).opacity(0.18),
                   selected: Delta.color(0xd89428).opacity(0.12), text: Delta.color(Delta.ink),
                   secondaryText: Delta.color(Delta.muted), separator: Delta.color(0x533c28))
    }
    func background(_ c: SkinContext) -> some View { RiverView(c: c) }
}

// Coordinates run downstream, with the short dimension as the unit of scale.
struct RiverBed {
    let side: Bool
    let length, width: CGFloat
    var currents: [Path] = []
    var ripples: [Path] = []
    var banks: [Path] = []
    init(_ size: CGSize, side: Bool) {
        self.side = side
        length = side ? size.height : size.width
        width = max(1, side ? size.width : size.height)
        for edge in [0.0,1.0] {
            var p = Path()
            for x in stride(from: -8.0, through: Double(length)+12, by: 3.0) {
                let t = x/width
                let d = width*(0.04 + 0.025*sin(4*t+edge) + 0.012*sin(8*t))
                let y = edge == 0 ? d : width-d
                let point = side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
                if x == -8 { p.move(to:point) } else { p.addLine(to:point) }
            }
            ripples.append(p)
        }
        for i in 0..<7 {
            var line = Path()
            var upper = [CGPoint](), lower = [CGPoint]()
            let a = Double(i)
            for x in stride(from: -8.0, through: Double(length)+12, by: 3.0) {
                let t = x / width
                let bend = sin(t*2.7 + a*1.9) * 0.085 + sin(t*5.2+a)*0.028
                let base = i == 6 ? 0.5 + 0.43*sin(t*1.63) : (i%2 == 0 ? 0.077 : 0.923)
                let y = (base + bend + 0.064*cos(t*1.47+a*3.5))*width
                let w = width * (i < 2 ? 0.115 : 0.052) * (1 + 0.71*sin(t*3.4+a))
                func point(_ v: Double) -> CGPoint { side ? CGPoint(x:v,y:x) : CGPoint(x:x,y:v) }
                upper.append(point(y-w))
                lower.append(point(y+w))
                if upper.count == 1 { line.move(to: point(y)) } else { line.addLine(to: point(y)) }
            }
            var ribbon = Path()
            ribbon.addLines(upper + lower.reversed())
            ribbon.closeSubpath()
            banks.append(ribbon)
            currents.append(line)
        }
    }

    func paint(_ g: inout GraphicsContext, size: CGSize) {
        let end = CGPoint(x:size.width,y:size.height)
        g.fill(Path(CGRect(origin:.zero,size:size)), with:.linearGradient(
            Gradient(colors:[0x006557,0x18b5b2,0x047463,0x3ccbc5].map(Delta.color)),startPoint:.zero,endPoint:end))
        let dyes = [0x83e5d4,0x53d9d6,0x095c42,0x12684a,0xffe7b7,0xfde9c2,0x008990]
        for i in banks.indices {
            g.fill(banks[i],with:.color(Delta.color(dyes[i])))
            g.stroke(banks[i],with:.color(.white.opacity(0.38)),lineWidth:0.65)
        }
        for i in currents.indices {
            g.stroke(currents[i],with:.color(Delta.color(i==2 || i==3 ? 0x699657 : 0x00aaa9)),lineWidth:width*0.042)
        }
        for p in ripples {
            g.stroke(p,with:.color(Delta.color(0x008d88).opacity(0.75)), lineWidth:width*0.055)
        }
        var grain = Path()
        var seed: UInt64 = 37
        func sample() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed & 65535)/65536
        }
        for _ in 0..<min(12000,Int(length*width/9)) {
            grain.addRect(CGRect(x:sample()*size.width,y:sample()*size.height,width:0.45+sample(),height:0.55))
        }
        g.fill(grain,with:.color(.white.opacity(0.32)))
    }
}

struct RiverView: View {
    let c: SkinContext
    @State private var entered = Date()
    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }

    var body: some View {
        let bed = RiverBed(c.size, side:c.edge != .bottom)
        let active = focus
        ZStack {
            Canvas { g,size in bed.paint(&g,size:size) }
            DMAnimation(c, fps: 8) { t in
                Canvas { g,size in
                    func flow(_ ctx: inout GraphicsContext, _ boost: Double, _ lit: Bool) {
                        for (i,path) in (bed.ripples + [bed.currents[0],bed.currents[1],bed.currents[6]]).enumerated() {
                            let distance = Double(t)*(5+Double(i)*0.47)+boost
                            let phase = -distance.truncatingRemainder(dividingBy: 74)
                            ctx.stroke(path, with:.color(.white.opacity(lit ? 0.88 : 0.48)),
                                       style: StrokeStyle(lineWidth:lit ? 1.25 : 0.8,lineCap:.round,dash:[11,7,3,19,6,28],dashPhase:phase))
                        }
                    }
                    flow(&g,0,false)
                    if let r = active {
                        let zone = bed.side ? CGRect(x:0,y:r.minY-4,width:size.width,height:r.height+8) :
                            CGRect(x:r.minX-4,y:0,width:r.width+8,height:size.height)
                        g.clip(to:Path(zone))
                        g.fill(Path(zone),with:.color(Delta.color(0x90fff1).opacity(0.26)))
                        flow(&g,Delta.surge(Date().timeIntervalSince(entered)),true)
                    }
                }
            }
            Canvas { g,_ in
                for frame in c.occupied {
                    let lit = frame == active
                    let margin = min(2.6,min(frame.width,frame.height)*0.067)
                    let r = frame.insetBy(dx:bed.side ? margin : 0.65,dy:bed.side ? 0.65 : margin)
                    let radius = Delta.radius(r)
                    let island = Path(roundedRect:r,cornerRadius:radius)
                    g.stroke(island,with:.color(Delta.color(lit ? 0x004b41 : 0x14664f)),lineWidth:lit ? 6 : 2)
                    g.stroke(island,with:.color(Delta.color(lit ? 0x74ffeb : 0xe3bd80)),lineWidth:lit ? 4.5 : 1.1)
                    let colors = lit ? [0xfffdf2,0xfff3c6] : [Delta.sand,0xfff9e8,Delta.shore]
                    g.fill(island,with:.linearGradient(Gradient(colors:colors.map(Delta.color)),
                        startPoint:r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
                    if lit {
                        g.stroke(island,with:.color(Delta.color(0x00574c)),lineWidth:1.65)
                    }
                    var drift = g
                    drift.clip(to:island)
                    for i in bed.banks.indices {
                        let dye = i == 2 || i == 3 ? 0x718c52 : 0xd49b4b
                        drift.fill(bed.banks[i],with:.color(Delta.color(dye).opacity(0.078)))
                        drift.stroke(bed.banks[i],with:.color(.white.opacity(0.48)),lineWidth:0.8)
                    }
                }
            }
        }.onChange(of:active) { _,_ in entered = Date() }
    }
}
