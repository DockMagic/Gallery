import DockMagicKit
import SwiftUI

struct HeatShieldSkin: DockSkin {
    let id = "heat-shield"
    let name = "Heat Shield"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: Color.orange.opacity(0.08), text: ink(0xfff9ee),
                   secondaryText: ink(0xe3ded5), separator: ink(0xd5cabb))
    }
    func background(_ c: SkinContext) -> some View { Hull(c: c) }
}

private func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

func ignition(_ age: Double) -> Double {
    1 - pow(1 - min(1,max(0,age / 0.85)), 2)
}

func cooling(_ age: Double) -> Double {
    let f = max(0, min(1, age / 2.6))
    return 1 - f*f*(3-2*f)
}

func plate(_ r: CGRect, side: Bool, bar: CGFloat? = nil) -> CGRect {
    let s = min(r.width, r.height)
    let margin = (bar ?? r.width)*0.188
    let across = side ? max(0,margin-((bar ?? r.width)-r.width)/2) : min(6, s * 0.105)
    let along = (side ? r.height : r.width) > s*1.4 ? -1.4 : s*0.065
    return r.insetBy(dx: side ? across : along, dy: side ? along : across)
}

private func polygon(_ points: [CGPoint]) -> Path {
    Path { p in
        p.addLines(points)
        p.closeSubpath()
    }
}

private func cut(_ r: CGRect, _ k: CGFloat) -> [CGPoint] {
    let a = r.minX, b = r.maxX, t = r.minY, d = r.maxY
    return [CGPoint(x:a+k,y:t), CGPoint(x:b-k,y:t), CGPoint(x:b,y:t+k),
            CGPoint(x:b,y:d-k), CGPoint(x:b-k,y:d), CGPoint(x:a+k,y:d),
            CGPoint(x:a,y:d-k), CGPoint(x:a,y:t+k)]
}

func columns(_ length: CGFloat, _ width: CGFloat) -> Int {
    max(1, Int((length * 3 / max(1,width)).rounded()))
}

func controlPlate(_ frame: CGRect) -> CGRect {
    let size = min(17, min(frame.width, frame.height) * 0.96)
    return CGRect(x:frame.midX-size/2,y:frame.midY-size/2,width:size,height:size)
}

func sootAmount(_ x: CGFloat, _ length: CGFloat) -> CGFloat {
    let remaining = max(0,min(1,1-3*x/max(1,length)))
    return remaining*remaining*(3-2*remaining)
}

func sidePitch(_ length: CGFloat, _ width: CGFloat) -> CGFloat {
    length / CGFloat(columns(length,width)*3)
}

private struct Hull: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var departed: [Int: Date] = [:]
    @State private var entered = Date.distantPast
    var side: Bool { c.edge != .bottom }
    var length: CGFloat { side ? c.size.height : c.size.width }
    var width: CGFloat { side ? c.size.width : c.size.height }
    var pressed: Int? {
        switch c.pressedControl {
        case .add: return -1
        case .settings: return -2
        case .pin: return -3
        default: return c.pressedIndex
        }
    }
    var active: Int? {
        if let pressed { return pressed }
        switch c.hoveredControl {
        case .add: return -1
        case .settings: return -2
        case .pin: return -3
        default: return c.hoveredIndex
        }
    }
    var plates: [(Int, CGRect)] {
        var result = c.tiles.enumerated().map { ($0.offset,plate($0.element,side:side,bar:width)) }
        for (i,frame) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
            if let frame { result.append((-1-i,controlPlate(frame))) }
        }
        return result
    }
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        side ? CGPoint(x: c.edge == .left ? width-y : y, y:x) : CGPoint(x:x,y:y)
    }
    var count: Int { columns(length,width) }
    var pitch: CGFloat { length/CGFloat(count) }
    func step(_ i: Int, _ far: Bool) -> CGFloat {
        let pattern = [0,0,1,0,0,0,1,1,0,0,1,0,1,1,0,0,0]
        let level = i == 0 || i == count-1 ? 1 : pattern[(i+(far ? 6 : 0)) % pattern.count]
        return CGFloat(level)*width*(side ? 0.056 : 0.082)
    }
    var outline: Path {
        var pts: [CGPoint] = []
        for i in 0..<count {
            let y = step(i,false)
            pts += [point(CGFloat(i)*pitch,y),point(CGFloat(i+1)*pitch,y)]
        }
        for i in (0..<count).reversed() {
            let y = width-step(i,true)
            pts += [point(CGFloat(i+1)*pitch,y),point(CGFloat(i)*pitch,y)]
        }
        return polygon(pts)
    }
    var body: some View {
        let boundary = outline
        let slabs = plates
        ZStack {
            Canvas { g, _ in
                g.clip(to: boundary)
                ceramic(&g)
                for (_,r) in slabs { bevel(&g,r) }
            }
            DMAnimation(c, fps: 10) { seconds in
                Canvas { g, _ in
                    g.clip(to: boundary)
                    let phase = seconds.truncatingRemainder(dividingBy: 26)
                    if phase > 0 && phase < 5 && !reduced && !c.isPreview {
                        let x = (length+width*4)*phase/5-width*2
                        let strip = polygon([point(0,0),point(length,0),point(length,width*0.12),point(0,width*0.12)])
                        g.fill(strip, with: .radialGradient(Gradient(colors:[ink(0xffac58).opacity(0.38), .clear]),center: point(x,0),startRadius:0,endRadius:width*1.8))
                    }
                    let now = Date()
                    for (i,r) in slabs {
                        let age = departed[i].map { now.timeIntervalSince($0) } ?? 10
                        let heat = i == active ? 1.0 : (reduced ? 0 : cooling(age))
                        if heat > 0 {
                            g.drawLayer { layer in
                                let progress = c.isPreview ? 0.58 : (reduced || i != active || i == pressed ? 1 : ignition(now.timeIntervalSince(entered)))
                                layer.opacity = heat
                                ignite(&layer, r, i == pressed, heat, progress, i < 0)
                            }
                        }
                    }
                }
            }
        }
        .onChange(of: active) { old, new in
            if let old { departed[old] = Date() }
            if let new { departed[new] = nil; entered = Date() }
        }
    }

    func ceramic(_ g: inout GraphicsContext) {
        guard width > 0, length > 0 else { return }
        let filler = Gradient(colors:[ink(0x100b09),ink(0x39281e),ink(0x73665a),ink(0x87847c)])
        g.fill(outline,with:.linearGradient(filler,startPoint:point(0,0),endPoint:point(length/3,0)))
        var seed: UInt64 = 274
        func roll() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 48)/65536
        }
        let gap = width*(side ? 0.0065 : 0.008)
        let span = side ? sidePitch(length,width) : pitch
        for i in 0..<(side ? count*3 : count) {
            let x = CGFloat(i)*span
            let a = x+gap, b = x+span-gap
            let bounds: [CGFloat]
            if side {
                let near = step(i/3,false), far = step(i/3,true)
                let unit = width/9
                bounds = [near,near+unit,unit*2,unit*3,unit*4,unit*5,unit*6,unit*7,width-far-unit,width-far]
            } else {
                bounds = [step(i,false),width*(0.31+roll()*0.05),
                          width*(0.64+roll()*0.05),width-step(i,true)]
            }
            for row in 0..<(bounds.count-1) {
                let t = bounds[row], d = bounds[row+1]-gap*2
                let tone = 0.115+roll()*0.15
                let burn = sootAmount(x+span/2,length)
                let ash = tone+burn*0.09
                let face = Color(red:ash+burn*0.055,green:ash+0.004,blue:ash+0.017-burn*0.045)
                var corners = [point(a,t),point(b,t),point(b,d),point(a,d)]
                if roll() < (side ? 0.06 : 0.23) {
                    let k = min(b-a,d-t)*0.57
                    if row == 0 {
                        corners = [point(a+k,t),point(b,t),point(b,d),point(a,d),point(a,t+k)]
                        g.fill(polygon([point(a,t),point(a+k-gap*2,t),point(a,t+k-gap*2)]),with:.color(ink(0x19191b)))
                    } else {
                        corners = [point(a,t),point(b,t),point(b,d-k),point(b-k,d),point(a,d)]
                        g.fill(polygon([point(b,d),point(b-k+gap*2,d),point(b,d-k+gap*2)]),with:.color(ink(0x38383a)))
                    }
                }
                let tile = polygon(corners)
                let base = Color(red:0.07+burn*0.11,green:0.075+burn*0.062,blue:0.09+burn*0.025)
                g.fill(tile,with:.linearGradient(Gradient(colors:[face,base]),startPoint:point(a,t),endPoint:point(b,d+width*0.14)))
                if burn > 0 {
                    var edge = Path()
                    edge.addLines([corners[corners.count-1],corners[0],corners[1]])
                    g.stroke(edge,with:.color(ink(0xb8a593).opacity(burn*0.42)),lineWidth:gap*1.5)
                }
            }
        }
        // Diffuse deposits cross the seams without covering the grid.
        let reach = length/3
        seed = 827
        for far in [false,true] {
            for j in 0..<22 {
                let x = reach*pow(roll(),1.6)
                let radius = min(reach-x,width*(0.1+roll()*0.36))
                let y = width*roll()*0.32
                let center = point(x,far ? width-y : y)
                let pigment = j%4 == 0 ? ink(0x944c2c) : ink(0x090604)
                let density = sootAmount(x,length)*(j%4 == 0 ? 0.26 : 0.42)
                let smoke = Gradient(colors:[pigment.opacity(density),pigment.opacity(density*0.44),.clear])
                let patch = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
                g.fill(Path(ellipseIn:patch),with:.radialGradient(smoke,center:center,startRadius:0,endRadius:radius))
            }
            for j in 0..<6 {
                let x = reach*(CGFloat(j)+roll())/9
                let y = width*(0.065+roll()*0.068)
                let center = point(x,far ? width-y : y)
                let radius = width*(0.019+roll()*0.023)
                let amber = Gradient(colors:[ink(0xd59756).opacity(0.75*sootAmount(x,length)),.clear])
                let fleck = CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius)
                g.fill(Path(ellipseIn:fleck),with:.radialGradient(amber,center:center,startRadius:0,endRadius:radius))
            }
        }
    }

    func bevel(_ g: inout GraphicsContext, _ r: CGRect) {
        let s = min(r.width,r.height)
        let k = s*0.21
        let edge = cut(r,k)
        let inner = cut(r.insetBy(dx:r.width > r.height*1.45 ? 1.3 : s*(side && s > 17 ? 0.061 : 0.092),dy:s*0.103), k*0.71)
        g.stroke(polygon(edge),with:.color(ink(0x070709)),lineWidth:side && s > 17 ? min(2.6,width*0.032) : 2.6)
        let tones = [0x58595e,0x434348,0x28282b,0x141417,0x141416,0x242427,0x424348,0x858486]
        g.fill(polygon(edge),with:.color(ink(0x151519)))
        for i in 0..<8 {
            let j = (i+1)%8
            g.fill(polygon([edge[i],edge[j],inner[j],inner[i]]),with:.linearGradient(
                Gradient(colors:[ink(tones[i]),ink(tones[i]).opacity(0.4)]),
                startPoint:CGPoint(x:(edge[i].x+edge[j].x)/2,y:(edge[i].y+edge[j].y)/2),
                endPoint:CGPoint(x:(inner[i].x+inner[j].x)/2,y:(inner[i].y+inner[j].y)/2)))

        }
        g.stroke(polygon(inner),with:.color(ink(0x818181).opacity(0.38)),lineWidth:0.85)
        g.fill(polygon(inner),with:.linearGradient(Gradient(colors:[ink(0x27282c),ink(0x131417)]), startPoint: r.origin,endPoint:CGPoint(x:r.minX,y:r.maxY)))
    }

    func ignite(_ g: inout GraphicsContext, _ r: CGRect, _ pressed: Bool, _ heat: Double, _ progress: Double, _ control: Bool) {
        let s = min(r.width,r.height)
        let rim = control ? r.insetBy(dx:-1,dy:-1) : r
        let p = polygon(cut(rim,s*0.21))
        // Keep the bloom away from the ends of wide labels.
        let inset = r.width > 1.45*r.height ? 1.3 : s*(side ? 0.061 : 0.10)
        var mask = Path(CGRect(origin:.zero,size:c.size))
        let quiet = control ? r.insetBy(dx:0.35,dy:0.35) : r.insetBy(dx:inset,dy:s*0.105)
        mask.addPath(polygon(cut(quiet,s*0.15)))
        g.clip(to:mask,style:FillStyle(eoFill:true))
        let center = side ? CGPoint(x:c.edge == .left ? r.maxX : r.minX,y:r.midY) : CGPoint(x:r.midX,y:r.minY)
        let back = side ? CGPoint(x:c.edge == .left ? r.minX : r.maxX,y:r.midY) : CGPoint(x:r.midX,y:r.maxY)
        let hot = pressed ? ink(0xfff6bf) : ink(0xffd45a)
        let flame = Gradient(colors:[hot,ink(0xff8112),ink(0xff4500),ink(0xcb2405).opacity(0.38+progress*0.62)])
        let radius = s*0.51 + (max(r.width,r.height)*0.81 - s*0.51)*progress
        let focus = s*(0.08+progress*0.25)
        for (size,opacity) in [(0.30,0.14),(0.20,0.28),(0.13,0.6)] {
            g.opacity = opacity*heat*(0.36+progress*0.64)
            g.stroke(p,with:.radialGradient(Gradient(colors:[ink(0xff8900),ink(0xff3800),.clear]),center:center,startRadius:focus,endRadius:radius),lineWidth:s*size)
            g.opacity = heat
        }
        g.stroke(p,with:.color(ink(0xff4700).opacity(0.25)),lineWidth:s*0.22)
        g.fill(p,with:.color(ink(0xff4c00).opacity(pressed ? 0.22 : 0.07)))
        g.stroke(p,with:.radialGradient(flame,center:center,startRadius:focus,endRadius:radius),lineWidth:min(s*0.14,pressed ? 4.2 : 3))
        let flare = Gradient(colors:[ink(0xffed9b).opacity(0.45+0.5*progress),ink(0xff6900).opacity(0.4),ink(0x621204).opacity(0.62)])
        g.stroke(p,with:.linearGradient(flare,startPoint:center,endPoint:back),lineWidth:min(s*0.07,1.6))
    }
}
