import DockMagicKit
import SwiftUI

struct ShweshweDotsSkin: DockSkin {
    let id = "shweshwe-dots"
    let name = "Shweshwe Dots"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.66))
    }
    func background(_ c: SkinContext) -> some View { Cloth(c: c) }
}

func dye(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}
private let cocoa = dye(0x482318)
private let ground = dye(0x672e1d)
private let fold = Gradient(colors: [dye(0x652013),dye(0xcf603a),dye(0xffad74),dye(0xcf5431),dye(0x782517)])

enum Wave {
    static func height(_ t: Double, _ distance: Double) -> Double {
        let age = t - distance * 1.6
        func pulse(_ a: Double) -> Double {
            guard a >= 0, a < 0.7 else { return 0 }
            let phase = a < 0.2 ? a / 0.2 : (0.7-a)/0.5
            return 0.5 - 0.5*cos(.pi*phase)
        }
        return max(pulse(age), pulse(age-0.6))
    }
}

func binding(_ size: CGSize) -> Path {
    var p = Path()
    let w = size.width, h = size.height
    let radius = min(8,min(w,h)/4)
    p.move(to: CGPoint(x:radius,y:0.91))
    for i in 0..<4 {
        let length = (i % 2 == 0 ? w : h)-2*radius
        let count = max(1,Int((length/17).rounded()))
        func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            switch i {
            case 0: return CGPoint(x:x,y:y)
            case 1: return CGPoint(x:w-y,y:x)
            case 2: return CGPoint(x:w-x,y:h-y)
            default: return CGPoint(x:y,y:h-x)
            }
        }
        for j in 0..<count {
            let step = length/CGFloat(count)
            let x = radius + CGFloat(j)*step
            p.addCurve(to:point(x+step,0.91),control1:point(x+step*0.24,2.65),control2:point(x+step*0.76,2.65))
        }
        p.addQuadCurve(to:point(length+2*radius-0.91,radius),control:point(length+2*radius-0.91,0.91))
    }
    p.closeSubpath()
    return p
}

private struct Cloth: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    @State private var crossing: Date?
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let patterns = c.tiles.map { Lace(CGRect(x:4,y:4,width:$0.width,height:$0.height),side:side) }
        ZStack {
            Canvas { g,s in
                let bound = binding(s)
                g.fill(bound,with:.color(ground))
                g.clip(to:bound)
                for (i,r) in c.tiles.enumerated() {
                    let trim = Trim(r,side:side,pressed:c.pressedIndex == i)
                    trim.draw(&g)
                    let panel = patterns[i].panel.offsetBy(dx:r.minX-4,dy:r.minY-4)
                    g.fill(panel,with:.color(cocoa))
                    g.stroke(panel,with:.color(dye(0x310f09).opacity(0.87)),style:StrokeStyle(lineWidth:1.4,lineJoin:.round))
                }
                // Repeat the rosette on the cloth surrounding the control seats.
                func bloom(_ x: CGFloat,_ y: CGFloat) {
                    let box = CGRect(x:x-4.8,y:y-4.8,width:9.6,height:9.6)
                    guard !c.occupied.contains(where: { $0.intersects(box) }),
                          c.separator?.intersects(box) != true else { return }
                    func dot(_ p: CGPoint,_ d: CGFloat) {
                        let r = CGRect(x:p.x-d/2,y:p.y-d/2,width:d,height:d)
                        g.fill(Path(ellipseIn:r),with:.color(.white.opacity(0.71)))
                    }
                    Lace.flower(.init(x:x,y:y),radius:2,add:dot)
                    for i in 0..<12 {
                        let a = CGFloat(i)*CGFloat.pi/6
                        dot(.init(x:x+4*cos(a),y:y+4*sin(a)),1.2)
                    }
                }
                if side {
                    for x in [8.0,s.width-8] {
                        bloom(x,11)
                        bloom(x,s.height-14)
                    }
                } else {
                    for y in [11.0,s.height/2,s.height-11] {
                        bloom(s.width-11,y)
                        if let add = c.addButton { bloom(add.minX-8,y) }
                    }
                }
                func seat(_ rect: CGRect?, _ hot: Bool, _ down: Bool) {
                    guard let r = rect else { return }
                    let p = Path(ellipseIn:r.insetBy(dx:-0.7,dy:-0.7))
                    g.stroke(p,with:.linearGradient(fold,startPoint:.init(x:r.minX,y:r.minY),endPoint:.init(x:r.maxX,y:r.maxY)),lineWidth:hot ? 3 : 2)
                    g.fill(p,with:.color(down ? dye(0x270f09) : cocoa))
                }
                seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                Border(lace:patterns[i],hot:c.hoveredIndex == i,down:c.pressedIndex == i,
                       preview:c.isPreview,reduced:reduced)
                    .frame(width:r.width+8,height:r.height+8)
                    .position(x:r.midX,y:r.midY)
            }
            if !reduced && !c.isPreview, let crossing {
                DMAnimation(c,fps:30) { _ in
                    let phase = Date().timeIntervalSince(crossing)/3.6
                    Canvas { g,s in
                        guard phase < 1 else { return }
                        let length = side ? s.height : s.width
                        let x = (length+160)*phase-80
                        var mask = binding(s)
                        for r in c.occupied { mask.addRect(r.insetBy(dx:side ? 4 : 0,dy:side ? 0 : 3)) }
                        g.clip(to:mask,style:FillStyle(eoFill:true))
                        if side { g.rotate(by:.degrees(90)) }
                        let area = CGRect(x:x-80,y:-s.width,width:160,height:s.height+s.width)
                        g.fill(Path(area),with:.linearGradient(Gradient(colors:[.clear,.black.opacity(0.12),.white.opacity(0.15),.clear]),startPoint:.init(x:x-80,y:0),endPoint:.init(x:x+80,y:0)))
                    }
                }
            }
            Canvas { g,s in
                let edge = binding(s)
                let band = edge.strokedPath(StrokeStyle(lineWidth:1.76,lineJoin:.round))
                g.fill(band,with:.color(dye(0xd75d30)))
                g.clip(to:band)
                g.stroke(edge.offsetBy(dx:-0.35,dy:-0.35),with:.color(dye(0xff9b61)),lineWidth:0.65)
            }
        }
        .task(id: reduced || c.isPreview) {
            crossing = nil
            guard !reduced && !c.isPreview else { return }
            do {
                while !Task.isCancelled {
                    try await Task.sleep(for:.seconds(18.4))
                    crossing = Date()
                    try await Task.sleep(for:.seconds(3.6))
                    crossing = nil
                }
            } catch { crossing = nil }
        }
    }
}

private struct Border: View {
    let lace: Lace
    let hot,down,preview,reduced: Bool
    @State private var time = 0.0
    var body: some View {
        Dots(lace:lace,down:down,time:hot && (preview || reduced) ? 1.38 : time)
            .onChange(of:hot,initial:true) { _,active in
                guard !preview && !reduced else { return }
                time = 0
                if active {
                    withAnimation(.linear(duration:2.9)) { time = 2.9 }
                }
            }
    }
}

private struct Dots: View, Animatable {
    let lace: Lace
    let down: Bool
    var time: Double
    var animatableData: Double {
        get { time }
        set { time = newValue }
    }
    var body: some View {
        Canvas { g,_ in
            for mark in lace.marks {
                mark.render(&g,down ? 1 : Wave.height(time,mark.distance))
            }
        }
    }
}
