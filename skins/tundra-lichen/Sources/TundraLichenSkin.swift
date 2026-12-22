import DockMagicKit
import SwiftUI

func stoneColor(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

struct TundraLichenSkin: DockSkin {
    let id = "tundra-lichen"
    let name = "Tundra Lichen"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 15) }
    var colors: SkinColors {
        SkinColors(hover: Color.white.opacity(0.62), pressed: stoneColor(0x6e927a).opacity(0.25),
                   selected: stoneColor(0xacc290).opacity(0.32), text: stoneColor(0x172522),
                   secondaryText: stoneColor(0x2e403c), separator: stoneColor(0x53605b).opacity(0.6))
    }
    func background(_ c: SkinContext) -> some View { Boulder(c: c) }
}

struct Grain {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }
}

struct Colony: Identifiable {
    let id: Int
    let center: CGPoint
    let radius: CGFloat
    static let hues = [[0x53715a,0x91ad80,0xd2dfac], [0xaf863c,0xecd476,0xffefaa], [0x95452b,0xd87740,0xffb56b]]
    static let spread = 1.16
    static let duration = 0.34

    static func field(_ size: CGSize, side: Bool) -> [Colony] {
        let length = side ? size.height : size.width
        let depth = side ? size.width : size.height
        var rng = Grain(seed: 341)
        var result = [Colony]()
        for bank in 0...1 {
            var x: CGFloat = bank == 0 ? 10 : 31
            while x < length {
                let r = min(depth * 0.23, 13) * (0.46 + rng.next()*0.65)
                let inset = r * (0.02 + rng.next()*0.29)
                let y = bank == 0 ? inset : depth - inset
                let p = side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
                result.append(Colony(id: result.count, center:p, radius:r))
                x += 26 + rng.next()*43
            }
        }
        return result
    }

    static func nearest(_ field: [Colony], to frame: CGRect?) -> Int? {
        guard let frame else { return nil }
        func distance(_ p: Colony) -> CGFloat {
            hypot(p.center.x-frame.midX, p.center.y-frame.midY)
        }
        return field.min { distance($0) < distance($1) }?.id
    }

    func paint(_ g: inout GraphicsContext) {
        var rng = Grain(seed: UInt64(id+73))
        let ink = Self.hues[[0,2,1,0,1,2,0][id%7]].map(stoneColor)
        func rosette(_ p: CGPoint, _ r: CGFloat) {
            var path = Path()
            let phase = rng.next()*6
            for i in 0..<76 {
                let a = CGFloat(i)*CGFloat.pi/38
                let d = r*(0.92 + 0.09*sin(5*a+phase) + 0.075*cos(13*a) + rng.next()*0.14)
                let point = CGPoint(x: p.x+d*cos(a), y:p.y+d*sin(a))
                if i == 0 { path.move(to:point) } else { path.addLine(to:point) }
            }
            path.closeSubpath()
            g.fill(path, with:.color(ink[1]))
            g.stroke(path, with:.color(ink[0]), lineWidth:0.75)
            let count = Int(r*3)
            for j in 0..<count {
                let a = CGFloat(j)*2.4
                let d = r * sqrt(rng.next()) * 0.85
                let w = 0.45 + rng.next()*1.6
                let b = CGRect(x:p.x+d*cos(a)-w/2,y:p.y+d*sin(a)-w/2,width:w,height:w)
                g.fill(Path(ellipseIn:b),with:.color(ink[j%3 == 0 ? 0 : 2].opacity(0.75)))
            }
        }
        rosette(center,radius)
        for i in 0..<5 {
            let dx = (i%2 == 0 ? 1.0 : -1.0) * (1.25 + rng.next()*0.65)
            let p = CGPoint(x:center.x+dx*radius,y:center.y+(rng.next()-0.5)*radius)
            rosette(p,radius*(0.09+rng.next()*0.31))
        }
    }
}

struct Boulder: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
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
        let patches = Colony.field(c.size,side:c.edge != .bottom)
        let active = Colony.nearest(patches,to:focus)
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                let bounds = CGRect(origin:.zero,size:s)
                g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[0xb6c2c6,0xe0e4e3,0xaeb8bc].map(stoneColor)),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
                var rng = Grain(seed:827)
                for layer in 0..<4 {
                    var path = Path()
                    for _ in 0..<Int(s.width*s.height/17) {
                        let w = 0.4 + rng.next() * (layer < 2 ? 1.1 : 2.6)
                        path.addEllipse(in:CGRect(x:rng.next()*s.width,y:rng.next()*s.height,width:w,height:w*0.69))
                    }
                    let color: Color = layer%2 == 0 ? .black : .white
                    g.fill(path,with:.color(color.opacity([0.19,0.48,0.07,0.21][layer])))
                }
                for p in patches { p.paint(&g) }
            }
            if let p = patches.first(where: { $0.id == active }) {
                let d = p.radius*5
                Canvas { g,_ in
                    g.translateBy(x:d/2-p.center.x,y:d/2-p.center.y)
                    g.fill(Path(ellipseIn:CGRect(x:p.center.x-d/2,y:p.center.y-d/2,width:d,height:d)),
                           with:.radialGradient(Gradient(colors:[.white,.white,Color.white.opacity(0)]),center:p.center,startRadius:0,endRadius:d/2))
                    p.paint(&g)
                }
                .frame(width:d,height:d)
                .scaleEffect(reduce ? 1 : Colony.spread)
                .offset(x:p.center.x-d/2,y:p.center.y-d/2)
                .id(p.id)
                .transition(.opacity.combined(with:.scale(scale:1/Colony.spread)))
            }
            Canvas { g,_ in
                for frame in c.occupied {
                    let r = min(10,frame.height/4,frame.width/4)
                    let panel = Path(roundedRect:frame,cornerRadius:r)
                    g.fill(panel,with:.color(stoneColor(0xe9eeec).opacity(0.73)))
                    g.stroke(panel,with:.color(.white.opacity(0.45)),lineWidth:0.65)
                    if frame == focus {
                        g.stroke(panel,with:.color(stoneColor(0x557657).opacity(0.87)),lineWidth:1.5)
                    }
                }
            }
        }
        .animation(reduce ? nil : .easeInOut(duration:Colony.duration),value:active)
        .clipShape(RoundedRectangle(cornerRadius:15))
    }
}
