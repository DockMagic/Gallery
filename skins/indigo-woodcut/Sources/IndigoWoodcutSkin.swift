import DockMagicKit
import SwiftUI

let paper = Color(red: 0.986, green: 0.956, blue: 0.871)
let ink = Color(red: 0.065, green: 0.15, blue: 0.255)
let cinnabar = Color(red: 0.78, green: 0.17, blue: 0.105)

struct IndigoWoodcutSkin: DockSkin {
    let id = "indigo-woodcut"
    let name = "Indigo Woodcut"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: cinnabar.opacity(0.09),
                   text: ink, secondaryText: Color(red: 0.10, green: 0.19, blue: 0.28),
                   separator: ink.opacity(0.5))
    }
    func background(_ c: SkinContext) -> some View { PrintView(c: c) }
}

struct Landscape {
    let size: CGSize
    let side: Bool
    var unit: CGFloat { max(1, side ? size.width : size.height) }
    var rows: Int { side ? max(1,Int((size.height / max(1,unit * 1.24)).rounded())) : 1 }
    var pitch: CGFloat { size.height / CGFloat(rows) }
    func drift(_ t: Double, _ i: Int) -> CGFloat {
        unit * 0.33 * sin(t * 0.087 + Double(i)*2.36)
    }
    func height(_ x: CGFloat, _ row: Int, _ layer: Int) -> CGFloat {
        let u = x / unit + CGFloat(row)*3.51 + CGFloat(layer)*7.12
        let a = 0.5 + 0.5 * sin(u*3.35 + sin(u*4.2)*0.47)
        let b = 0.5 + 0.5 * cos(u*6.7 + 1.7)
        let rough = sin(u*25)*0.022 + sin(u*48)*0.017 + sin(u*111)*0.009
        let scale = [0.68,0.49,0.313][layer]
        return pitch * scale * (0.17 + 0.68*a*a + 0.16*b + rough)
    }

    func mountains(_ g: inout GraphicsContext) {
        let blues = [Color(red:0.29,green:0.48,blue:0.68),
                     Color(red:0.07,green:0.29,blue:0.54), Color(red:0.035,green:0.135,blue:0.34)]
        for row in 0..<rows {
            let base = pitch * CGFloat(row+1)
            for layer in 0...2 {
                var ridge = Path()
                ridge.move(to: CGPoint(x:0,y:base))
                let count = Int(size.width.rounded(.up))
                let profile = (0...count).map { height(CGFloat($0),row,layer) }
                for k in 0...count {
                    ridge.addLine(to: CGPoint(x:CGFloat(k),y:base-profile[k]))
                }
                ridge.addLine(to: CGPoint(x:size.width,y:base))
                ridge.closeSubpath()
                var plate = g
                plate.clip(to:ridge)
                let start = CGPoint(x:0,y:base-pitch*[0.57,0.39,0.22][layer])
                let end = CGPoint(x:0,y:base)
                let fades = side && row < rows-1
                let grade = Gradient(stops: [
                    .init(color:blues[layer],location:0),
                    .init(color:blues[layer].opacity(0.84),location:0.65),
                    .init(color:blues[layer].opacity(0.94),location:1)
                ])
                plate.fill(ridge,with:.linearGradient(grade,startPoint:start,endPoint:end))
                var cuts = Path()
                // Nested contours share one smoothed profile, so adjacent cuts never cross.
                for depth in 1...5 {
                    var last: CGPoint?
                    for k in 2..<(max(2,count-1)) {
                        let smooth = (profile[k-2] + profile[k+2] + 2*(profile[k-1]+profile[k+1]) + 3*profile[k])/9
                        let h = smooth * (1 - CGFloat(depth)*0.14) - 0.85
                        let phase = CGFloat(k)/unit*15 + CGFloat(depth)*1.9
                        guard h > 1, h < profile[k]-0.85, cos(phase) > -0.45 else {
                            last = nil
                            continue
                        }
                        let point = CGPoint(x:CGFloat(k), y:base-h)
                        if let last {
                            cuts.addQuadCurve(to:CGPoint(x:(last.x+point.x)/2,y:(last.y+point.y)/2),control:last)
                        } else {
                            cuts.move(to:point)
                        }
                        last = point
                    }
                }
                plate.stroke(cuts,with:.color(paper.opacity(0.81)),style:StrokeStyle(lineWidth:0.58,lineCap:.round))
                if layer == 2 && fades {
                    // Dissolve the entire printed scene into the sky of the next one.
                    let band = CGRect(x:0,y:base-pitch*0.25,width:size.width,height:pitch*0.25+1)
                    let fade = Gradient(colors:[paper.opacity(0),paper.opacity(0.22),paper.opacity(0.83),paper])
                    g.fill(Path(band),with:.linearGradient(fade,startPoint:CGPoint(x:0,y:band.minY),endPoint:CGPoint(x:0,y:base-1)))
                }
            }
        }
    }

    func mist(_ g: inout GraphicsContext, _ t: Double) {
        for row in 0..<rows {
            for i in 0...Int(size.width/unit) {
                let x = CGFloat(i)*unit + drift(t,i+row) + (side ? unit*0.26 : 0)
                let y = (CGFloat(row+1) - [0.19,0.29,0.135][(i+row)%3])*pitch
                let w = unit * (side ? 0.56 : 0.96)
                let density = [0.84,0.68,0.77][(row+i)%3]
                for strand in 0...1 {
                    var veil = g
                    let high = strand == 0
                    veil.translateBy(x:x + (high ? 0 : w*0.31),y:y + (high ? 0 : unit*0.052))
                    veil.scaleBy(x:w*(high ? 1 : 0.62),y:unit*(high ? 0.085 : 0.042))
                    let alpha = density * (high ? 1 : 0.63)
                    let fade = Gradient(colors:[paper.opacity(alpha),paper.opacity(alpha*0.58),paper.opacity(0)])
                    veil.fill(Path(ellipseIn:CGRect(x:-1,y:-1,width:2,height:2)),
                              with:.radialGradient(fade,center:.zero,startRadius:0,endRadius:1))
                }
            }
        }
    }
}

extension Landscape {
    // Build a soft edge from translucent nested paths on the static layer.
    func washStep(_ i: Int, _ rect: CGRect) -> (CGRect, CGFloat, Double) {
        let t = CGFloat(i)/20
        let span = min(1,min(rect.width,rect.height)/26)
        let inset = (t*11-6)*span
        var bounds = rect.insetBy(dx:inset,dy:inset)
        if !side {
            bounds.size.height -= span*2.5
        }
        let radius = min(min(bounds.width,bounds.height)/2, 8*span-inset)
        let alpha = 0.112 * pow(sin(Double.pi*t),2)
        return (bounds,radius,alpha)
    }

    func wash(_ g: inout GraphicsContext, behind rect: CGRect) {
        for i in 1..<20 {
            let (bounds,radius,alpha) = washStep(i,rect)
            g.fill(Path(roundedRect:bounds,cornerRadius:radius),with:.color(paper.opacity(alpha)))
        }
    }

    func stamp(beside tile: CGRect, avoiding occupied: [CGRect]) -> CGPoint {
        func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
        func end(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
        let limit = side ? size.height : size.width
        let before = occupied.map(end).filter { $0 <= start(tile) }.max() ?? 1
        let after = occupied.map(start).filter { $0 >= end(tile) }.min() ?? limit-1
        let left = start(tile) < 9 ? -1 : start(tile)-before
        let right = end(tile) > limit-9 ? -1 : after-end(tile)
        let trailing = min(right,14) >= min(left,14)
        let gap = trailing ? right : left
        let offset = min(7,max(0,gap/2))
        let axis = trailing ? end(tile)+offset : start(tile)-offset
        let center = min(limit-8,max(8,axis))
        // In tight gaps use the unprinted padding at the ends of both tiles.
        let cross = gap < 6 ? 9 : unit/2
        return side ? CGPoint(x:cross,y:center) : CGPoint(x:center,y:cross)
    }
}

struct PrintView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var active: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .pin: return c.pinButton
        case .settings: return c.settingsButton
        default: return nil
        }
    }
    var body: some View {
        let side = c.edge != .bottom
        let scene = Landscape(size:c.size,side:side)
        let down = c.pressedIndex != nil || c.pressedControl != nil
        ZStack(alignment:.topLeading) {
            paper
            Canvas { g,_ in scene.mountains(&g) }
            DMAnimation(c, fps:6) { t in
                Canvas { g,_ in scene.mist(&g,t) }
            }
            Canvas { g,size in
                for rect in c.occupied {
                    scene.wash(&g, behind:rect)
                }
                var fibers = Path()
                var seed: UInt64 = 412
                func sample() -> CGFloat {
                    seed = seed &* 1664525 &+ 1013904223
                    return CGFloat(seed & 65535)/65536
                }
                for _ in 0..<Int(size.width*size.height/15) {
                    let x = sample()*size.width, y = sample()*size.height
                    fibers.move(to:CGPoint(x:x,y:y))
                    fibers.addLine(to:CGPoint(x:x+0.6+sample()*4,y:y+sample()*2.8-1.4))
                }
                g.stroke(fibers,with:.color(Color.brown.opacity(0.17)),lineWidth:0.42)
            }
            Canvas { g,_ in
                if let rect = active {
                    let frame = Path(roundedRect:rect.insetBy(dx:-0.5,dy:-0.5),cornerRadius:6)
                    g.fill(frame,with:.color(cinnabar.opacity(down ? 0.16 : 0.075)))
                    g.stroke(frame,with:.color(cinnabar),lineWidth:down ? 2 : 1.35)
                }
            }
            Seal().frame(width:9,height:9).position(x:c.size.width-7,y:7)
            if let r = active, c.tiles.contains(r) {
                let obstacles = c.occupied + [c.separator].compactMap { $0 }
                let point = scene.stamp(beside:r,avoiding:obstacles)
                Seal()
                    .frame(width:12,height:12)
                    .background(paper, in:RoundedRectangle(cornerRadius:1))
                    .scaleEffect(down ? 0.93 : 1)
                    .animation(reduced ? nil : .easeOut(duration:0.11),value:down)
                    .modifier(StampPress(reduced:reduced))
                    .position(point)
                    .id(side ? r.minY : r.minX)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius:6))
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(ink,lineWidth:1))
    }
}

struct StampPress: ViewModifier {
    let reduced: Bool
    @State private var landed = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(landed || reduced ? 1 : 1.09)
            .offset(y:landed || reduced ? 0 : -0.8)
            .onAppear {
                withAnimation(reduced ? nil : .spring(response:0.22,dampingFraction:0.76)) {
                    landed = true
                }
            }
    }
}

struct Seal: View {
    var body: some View {
        Canvas { g,s in
            g.scaleBy(x:s.width/10,y:s.height/10)
            g.fill(Path(roundedRect:CGRect(x:0,y:0,width:10,height:10),cornerRadius:1),with:.color(cinnabar))
            var mark = Path(roundedRect:CGRect(x:1.2,y:1.2,width:7.6,height:7.6),cornerRadius:0.55)
            mark.move(to:CGPoint(x:2.4,y:7))
            mark.addLine(to:CGPoint(x:4.5,y:3.3))
            mark.addLine(to:CGPoint(x:6,y:6))
            mark.addLine(to:CGPoint(x:7.5,y:4.7))
            g.stroke(mark,with:.color(paper),lineWidth:0.85)
        }.rotationEffect(.degrees(-5))
    }
}
