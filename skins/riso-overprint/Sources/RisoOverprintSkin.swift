import DockMagicKit
import SwiftUI

enum Press {
    static let paper = Color(red: 1, green: 0.973, blue: 0.902)
    static let pink = Color(red: 1, green: 0.095, blue: 0.435)
    static let teal = Color(red: 0, green: 0.415, blue: 0.42)
    static let purple = Color(red: 0.245, green: 0.085, blue: 0.305)
    static let text = Color(red: 0.018, green: 0.19, blue: 0.195)
    static let secondary = Color(red: 0.075, green: 0.29, blue: 0.29)

    static func drift(_ t: Double) -> CGSize {
        let phase = t * .pi / 4
        return CGSize(width: 1.5 + cos(phase), height: 0.9 + 0.75 * sin(phase))
    }

    // Motifs step along the long axis, each drawn in page coordinates.
    static func plates(_ size: CGSize, side: Bool) -> (Path, Path) {
        let h = side ? size.width : size.height
        let length = side ? size.height : size.width
        var rose = Path(), sea = Path()
        guard h > 0 else { return (rose, sea) }
        func disc(_ p: CGPoint, _ radius: CGFloat) -> Path {
            let r = radius * h
            return Path(ellipseIn: CGRect(x: p.x-r, y: p.y-r, width: 2*r, height: 2*r))
        }
        for i in 0...Int(length / (3.5*h)) {
            func point(_ a: CGFloat, _ b: CGFloat) -> CGPoint {
                let along = (CGFloat(i)*3.5 + a)*h
                let across = (i.isMultiple(of: 2) ? b : 1-b)*h
                return side ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across)
            }
            rose.addPath(disc(point(0.39,0.32),0.49))
            sea.addPath(disc(point(0.85,0.79),0.47))
            let center = point(1.86,side ? 0.57 : (i.isMultiple(of: 2) ? 0.62 : 0.38))
            var arch = Path()
            arch.move(to: CGPoint(x:center.x-0.46*h,y:center.y+0.55*h))
            arch.addLine(to: CGPoint(x:center.x-0.46*h,y:center.y))
            arch.addArc(center:center,radius:0.46*h,startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
            arch.addLine(to: CGPoint(x:center.x+0.46*h,y:center.y+0.55*h))
            sea.addPath(arch.strokedPath(StrokeStyle(lineWidth:0.235*h)))
            rose.addPath(disc(point(1.65,0.12),0.35))
            for j in 0..<4 {
                let a = 2.29 + CGFloat(j)*0.21
                var stripe = Path()
                stripe.move(to: point(a,1.1))
                stripe.addLine(to: point(a+0.54,-0.1))
                rose.addPath(stripe.strokedPath(StrokeStyle(lineWidth:0.112*h)))
            }
            sea.addPath(disc(point(3.08,0.22),0.34))
        }
        return (rose,sea)
    }
}

struct RisoOverprintSkin: DockSkin {
    let id = "riso-overprint"
    let name = "Riso Overprint"
    var shell: SkinShell { SkinShell(material:false, cornerRadius:10) }
    var colors: SkinColors {
        SkinColors(palette:.lagoon, hover: .clear, pressed: Press.pink.opacity(0.13),
                   selected: Press.teal.opacity(0.09), text: Press.text,
                   secondaryText: Press.secondary, separator: Press.text.opacity(0.5))
    }

    func background(_ c: SkinContext) -> some View {
        let (rose,sea) = Press.plates(c.size,side:c.edge != .bottom)
        return ZStack {
            Press.paper
            DMAnimation(c, fps: 4) { t in
                Canvas { g,_ in
                    let d = Press.drift(t)
                    let p = rose.offsetBy(dx:d.width,dy:d.height)
                    g.fill(p,with:.color(Press.pink))
                    g.fill(sea,with:.color(Press.teal))
                    g.clip(to:sea)
                    g.fill(p,with:.color(Press.purple))
                }
            }
            Canvas { g,size in
                for r in c.occupied {
                    let radius = min(r.width,r.height)*0.19
                    g.fill(Path(roundedRect:r,cornerRadius:radius),with:.color(Press.paper.opacity(0.81)))
                }
                var seed: UInt64 = 754
                func random() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1
                    return CGFloat(seed >> 48)/65536
                }
                for k in 0..<3 {
                    var specks = Path()
                    for _ in 0..<Int(size.width*size.height/9) {
                        let w = 0.35+random()*0.85
                        specks.addRect(CGRect(x:random()*size.width,y:random()*size.height,width:w,height:w*0.7))
                    }
                    g.fill(specks,with:.color(k == 0 ? .white.opacity(0.36) : Press.purple.opacity(0.105)))
                }
            }.drawingGroup()
            if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
                Register(frame:c.tiles[i]).id(i)
            }
        }
    }
}

private struct Register: View {
    let frame: CGRect
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var aligned = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:min(frame.width,frame.height)*0.19)
        let shift: CGFloat = aligned || reduced ? 0 : 2.5
        ZStack {
            shape.strokeBorder(Press.pink,lineWidth:3).offset(x:-shift,y:shift*0.6)
            shape.strokeBorder(Press.teal,lineWidth:3).offset(x:shift,y:-shift*0.6).blendMode(.multiply)
            shape.strokeBorder(Press.purple,lineWidth:2).opacity(shift == 0 ? 1 : 0)
        }
        .compositingGroup()
        .frame(width:frame.width,height:frame.height)
        .position(x:frame.midX,y:frame.midY)
        .onAppear {
            withAnimation(.easeOut(duration:0.16).delay(0.12)) { aligned = true }
        }
    }
}
