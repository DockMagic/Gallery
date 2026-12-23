import DockMagicKit
import SwiftUI

struct LiquoriceTwistSkin: DockSkin {
    let id = "liquorice-twist"
    let name = "Liquorice Twist"
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.65))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 8) }
    func background(_ c: SkinContext) -> some View { SweetBar(c: c) }
}

private func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

extension GraphicsContext {
    fileprivate mutating func wash(_ path: Path, _ colors: [Int], _ a: CGPoint, _ b: CGPoint) {
        fill(path, with: .linearGradient(Gradient(colors: colors.map(ink)), startPoint: a, endPoint: b))
    }
}

// A clockwise arc-length coordinate. Positive offsets point out of the slab.
struct Circuit {
    let box: CGRect
    let width: CGFloat
    var radius: CGFloat { min(width*1.46, min(box.width, box.height) * 0.27) }
    var length: CGFloat { 2*(box.width + box.height) + (2 * .pi - 8)*radius }
    var count: Int {
        let spacing = max(width * 1.55, min(width * 1.72, 11))
        let pairs = max((length / (2*spacing)).rounded(), ceil(length / (3.49*width)))
        return max(4, Int(pairs)*2)
    }
    var pitch: CGFloat { length / CGFloat(count) }

    func point(_ s: CGFloat, _ offset: CGFloat = 0) -> CGPoint {
        let r = radius
        let x = box.width/2-r, y = box.height/2-r
        var t = (s + x).truncatingRemainder(dividingBy: length)
        if t < 0 { t += length }
        let half = length/2
        let sign: CGFloat = t >= half ? -1 : 1
        if sign < 0 { t -= half }
        let q = r * .pi/2
        let d = r + offset
        let u: CGFloat, v: CGFloat
        if t < 2*x {
            u = t-x
            v = -y-d
        } else if t < 2*x+q {
            let a = (t-2*x)/r
            u = x+d*sin(a)
            v = -y-d*cos(a)
        } else if t < 2*x+q+2*y {
            u = x+d
            v = t-2*x-q-y
        } else {
            let a = (t-2*x-q-2*y)/r
            u = x+d*cos(a)
            v = y+d*sin(a)
        }
        return CGPoint(x: box.midX + sign*u, y: box.midY + sign*v)
    }

    func travel(turn: CGFloat, press: CGFloat) -> CGFloat {
        (2*turn + 0.5*press) * pitch
    }

    // Each exposed length of the second strand rolls from black to cherry
    // as the winding front crosses it. The first strand stays black.
    func cherry(_ index: Int, turn: CGFloat, press: CGFloat) -> CGFloat {
        guard index.isMultiple(of: 2) else { return 0 }
        let front = (2-turn)*turn*CGFloat(count)
        let amount = max(press,min(1,(front-CGFloat(index))/2))
        return amount*amount*(3-2*amount)
    }

    func draw(_ g: inout GraphicsContext, turn: CGFloat = 0, press: CGFloat = 0) {
        guard box.width > 0, box.height > 0, !box.isNull else { return }
        let core = Path(roundedRect: box, cornerRadius: radius)
        g.stroke(core, with: .color(ink(0x060405)), lineWidth: width)
        let phase = travel(turn:turn,press:press)/pitch
        for i in 0..<count {
            let f = CGFloat(i)+phase
            let angle = 2*CGFloat.pi*f/CGFloat(count)
            let centre = pitch*(f + 0.12*sin(3*angle) + 0.065*sin(5*angle))
            let span = pitch*(0.51 + 0.05*cos(3*angle))
            let h = width*(0.47+0.025*sin(5*angle))
            let lean = pitch*(0.30 + 0.055*sin(angle*4))
            // A helix seen from above has a curved shoulder at each silhouette.
            func p(_ a: CGFloat, _ b: CGFloat) -> CGPoint {
                point(centre + span*a + lean*b, h*b)
            }
            var lobe = Path()
            lobe.move(to: p(-1,0))
            lobe.addCurve(to: p(-0.38,1), control1: p(-1,0.65), control2: p(-0.92,1))
            lobe.addCurve(to: p(0.97,0), control1: p(0.82,1), control2: p(0.9,0.93))
            lobe.addCurve(to: p(0.38,-1), control1: p(1,-0.78), control2: p(0.9,-1))
            lobe.addCurve(to: p(-1,0), control1: p(-0.8,-1), control2: p(-0.95,-0.85))
            lobe.closeSubpath()
            let red = cherry(i, turn:turn, press:press)
            let start = p(-0.92,0.55), end = p(0.92,-0.55)
            if red < 1 {
                g.wash(lobe,[0x0a070c,0x37313b,0x89818c,0x37303e,0x141118,0x040306],start,end)
            }
            if red > 0 {
                var strand = g
                strand.opacity = red
                strand.wash(lobe,[0x4b0010,0xcb0026,0xff4854,0xf51132,0x930016,0x39000b],start,end)
            }
            var shine = Path()
            shine.move(to:p(-0.64,0.07))
            shine.addQuadCurve(to:p(0.05,0.79), control:p(-0.58,0.9))
            shine.addQuadCurve(to:p(-0.64,0.07), control:p(-0.25,0.6))
            g.fill(shine, with:.color(.white.opacity(0.54+red*0.22)))
        }
    }
}

private struct MovingTwist: View, Animatable {
    let track: Circuit
    var turn: CGFloat
    var press: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(turn, press) }
        set { turn = newValue.first; press = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in
            if turn > 0 || press > 0 { track.draw(&g, turn: turn, press: press) }
        }
    }
}

// Adjacent slabs share one cut. Give a short tile more room by
// moving that joint into the margin of its taller neighbour.
struct SlabLayout {
    let bounds: CGRect
    let side: Bool
    let gauge: CGFloat
    let pin: CGRect?

    static func ropeWidth(_ bounds: CGRect, side: Bool) -> CGFloat {
        max(3, min(10, side ? bounds.width * 0.122 : bounds.height * 0.081))
    }

    func tracks(_ tiles: [CGRect]) -> [Circuit] {
        guard let first = tiles.first, let last = tiles.last else { return [] }
        let inset = gauge/2 + 0.2
        let safe = bounds.insetBy(dx:inset,dy:inset)
        var start = side ? first.minY - 2 : first.minX - 4.5
        if side, let pin {
            start = max(start, pin.maxY + 1.45*gauge)
        }
        var joints = [start]
        for (a,b) in zip(tiles,tiles.dropFirst()) {
            if side {
                let middle = (a.maxY+b.minY)/2
                let reach = min(a.width,b.width)*0.285 + 8 + gauge/2
                let lower = a.midY + reach
                let upper = b.midY - reach
                joints.append(lower <= upper ? min(upper,max(lower,middle)) : middle)
            } else {
                joints.append((a.maxX+b.minX)/2)
            }
        }
        joints.append(side ? last.maxY + 2 : last.maxX + 4.5)
        return tiles.indices.map { i in
            let span = joints[i+1] - joints[i]
            let rect = side
                ? CGRect(x:safe.minX,y:joints[i],width:safe.width,height:span)
                : CGRect(x:joints[i],y:safe.minY,width:span,height:safe.height)
            return Circuit(box:rect.intersection(safe),width:gauge)
        }
    }

    func cuts(_ loops: [Circuit]) -> [CGRect] {
        guard let last = loops.last else { return [] }
        let seams = loops.map { side ? $0.box.minY : $0.box.minX }
            + [side ? last.box.maxY : last.box.maxX]
        let depth = side ? gauge : min(9, gauge*1.44)
        let length = ((side ? bounds.width : bounds.height) - gauge - 0.4)*0.76
        return seams.map { s in
            side ? CGRect(x:bounds.midX-length/2,y:s-gauge/2,width:length,height:gauge)
                 : CGRect(x:s-depth/2,y:bounds.midY-length/2,width:depth,height:length)
        }
    }
}

private struct SweetBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var bounds: CGRect { CGRect(origin: .zero, size: c.size) }
    var gauge: CGFloat { SlabLayout.ropeWidth(bounds,side:side) }
    var face: Color { ink(0x19161d) }

    func weave(_ g: inout GraphicsContext) {
        g.fill(Path(bounds), with: .color(ink(0x08070a)))
        let step: CGFloat = gauge * (side ? 1.19 : 1.66)
        for j in 0...(Int(c.size.height/step)+1) {
            for i in 0...(Int(c.size.width/step)+1) {
                let a = CGFloat(i)*step + (side ? -step*0.29 : 0) + step*0.08*sin(CGFloat(i)*1.51)
                let b = CGFloat(j)*step + (side ? 0 : -step*0.47)
                let twist = sin(CGFloat(i*17+j*39))
                var local = g
                local.translateBy(x: a+step/2, y:b+step/2)
                local.rotate(by: .radians(((i+j).isMultiple(of:2) ? 0 : .pi/2) + twist*0.16))
                let w = step*(0.92+0.07*twist)
                let lace = Path(roundedRect: CGRect(x:-step*0.56,y:-w/2,width:step*1.12,height:w), cornerRadius:1.6)
                local.wash(lace,[0x0a080e,0x38343e,0x77707c,0x433d4a,0x29252f,0x0c090f], .init(x:0,y:-w/2),.init(x:0,y:w/2))
                local.fill(lace,with:.linearGradient(Gradient(colors:[.black.opacity(0.9),.clear,.clear,.black.opacity(0.9)]),startPoint:.init(x:-step/2,y:0),endPoint:.init(x:step/2,y:0)))
            }
        }
    }

    // One cut surface, with a single bevel and continuous light across all five layers.
    func cut(_ g: inout GraphicsContext, _ rect: CGRect) {
        let slice = Path(roundedRect:rect,cornerRadius:gauge*0.22)
        let a = CGPoint(x:rect.minX,y:rect.minY)
        let b = CGPoint(x:rect.maxX,y:rect.minY)
        let d = CGPoint(x:rect.minX,y:rect.maxY)
        let black = ink(0x37313b)
        let pink = ink(0xff8bae)
        let lemon = ink(0xffdc60)
        let layers = Gradient(stops:[
            .init(color:black,location:0), .init(color:black,location:0.19),
            .init(color:pink,location:0.19), .init(color:pink,location:0.41),
            .init(color:black,location:0.41), .init(color:black,location:0.59),
            .init(color:lemon,location:0.59), .init(color:lemon,location:0.81),
            .init(color:black,location:0.81), .init(color:black,location:1)
        ])
        g.stroke(slice,with:.color(.black.opacity(0.8)),lineWidth:1.5)
        g.fill(slice,with:.linearGradient(layers,startPoint:a,endPoint:side ? b : d))
        let bevel = Gradient(stops:[
            .init(color:.black.opacity(0.50),location:0),
            .init(color:.white.opacity(0.34),location:0.19),
            .init(color:.clear,location:0.48),
            .init(color:.black.opacity(0.12),location:0.74),
            .init(color:.black.opacity(0.64),location:1)
        ])
        g.fill(slice,with:.linearGradient(bevel,startPoint:a,endPoint:side ? d : b))
    }

    var body: some View {
        let layout = SlabLayout(bounds:bounds,side:side,gauge:gauge,pin:c.pinButton)
        let loops = layout.tracks(c.tiles)
        ZStack {
            Canvas { g,_ in
                weave(&g)
                var rim = g
                var exposed = Path(bounds)
                if let first = loops.first, let last = loops.last {
                    let field = first.box.union(last.box)
                    let recess = side ? field.insetBy(dx:-gauge,dy:1) : field.insetBy(dx:1,dy:-gauge)
                    exposed.addRect(recess.intersection(bounds))
                }
                rim.clip(to:exposed,style:FillStyle(eoFill:true))
                Circuit(box:bounds.insetBy(dx:gauge/2+0.2,dy:gauge/2+0.2),width:gauge).draw(&rim)
                for loop in loops {
                    let compact = loop.box.width < loop.box.height*1.45
                        && loop.box.height < loop.box.width*1.45
                    let slab = compact ? loop.box.insetBy(dx:2,dy:2)
                        : loop.box.insetBy(dx:side ? gauge*0.83 : 2,dy:side ? 2 : gauge*2.22)
                    let path = Path(roundedRect:slab,cornerRadius:compact ? loop.radius-2 : 5)
                    g.stroke(path,with:.color(.black.opacity(0.7)),lineWidth:2)
                    g.fill(path,with:.color(face))
                    loop.draw(&g)
                }
            }
            ForEach(loops.indices,id: \.self) { i in
                let down = c.pressedIndex == i
                let hot = c.hoveredIndex == i || down
                MovingTwist(track:loops[i],turn:hot ? (c.isPreview ? 0.5 : 1) : 0,press:down ? 1 : 0)
                    .animation(reduced || c.isPreview ? nil : .easeInOut(duration:hot ? 1.2 : 2),value:hot)
                    .animation(reduced || c.isPreview ? nil : .easeOut(duration:0.2),value:down)
            }
            Canvas { g,_ in

                for rect in layout.cuts(loops) { cut(&g,rect) }
                for (index,rect) in [c.pinButton,c.addButton,c.settingsButton].enumerated() {
                    guard let r = rect else { continue }
                    let control: SkinControl = index == 0 ? .pin : (index == 1 ? .add : .settings)
                    let hot = c.hoveredControl == control
                    let down = c.pressedControl == control
                    let path = Path(ellipseIn:r.insetBy(dx:-0.6,dy:-0.6))
                    g.stroke(path,with:.color(.black),lineWidth:2)
                    g.wash(path,down ? [0x30000b,0xac0924] : hot ? [0xc10b28,0x4f0014] : [0x433b47,0x100d14,0x211b25],.init(x:r.midX,y:r.minY),.init(x:r.midX,y:r.maxY))
                }
            }
        }
    }
}
