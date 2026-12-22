import DockMagicKit
import SwiftUI

struct RivetedZincSkin: DockSkin {
    let id = "riveted-zinc"
    let name = "Riveted Zinc"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 3) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .white.opacity(0.14),
                   text: .black, secondaryText: .black, separator: Zinc.iron)
    }
    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Sheet(side: c.edge != .bottom, occupied: c.occupied + [c.separator ?? .zero],
                  controls: [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap { $0 })
            ForEach(c.tiles.indices, id: \.self) { i in
                panel(c.tiles[i], c.hoveredIndex == i, c.pressedIndex == i)
            }
            if let r = c.addButton { panel(r,c.hoveredControl == .add,c.pressedControl == .add,true) }
            if let r = c.settingsButton { panel(r,c.hoveredControl == .settings,c.pressedControl == .settings,true) }
            if let r = c.pinButton { panel(r,c.hoveredControl == .pin,c.pressedControl == .pin,true) }
        }.frame(width:c.size.width,height:c.size.height)
    }
    private func panel(_ r: CGRect,_ hover: Bool,_ down: Bool,_ button: Bool = false) -> some View {
        Plate(active:hover || down, down:down, button:button)
            .frame(width:r.width,height:r.height).position(x:r.midX,y:r.midY)
    }
}

enum Zinc {
    static let iron = Color(red:0.13,green:0.17,blue:0.20)
    static let paint = Color(red:1,green:0.75,blue:0.055)
    static let turn = 64.0
    static let duration = 0.32
    static func band(_ size: CGSize,_ side: Bool,_ occupied: [CGRect]) -> CGRect {
        let end = side ? size.height : size.width
        let last = occupied.map { side ? $0.maxY : $0.maxX }.max() ?? 0
        let width = max(0,min(side ? 8 : 13,end-last-0.5))
        return side ? CGRect(x:0,y:end-width,width:size.width,height:width)
                    : CGRect(x:end-width,y:0,width:width,height:size.height)
    }
}

struct Grain {
    var seed: UInt64 = 573
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1
        return CGFloat(seed >> 32) / 4294967296
    }
}

private func face(_ points:[CGPoint]) -> Path {
    var p = Path()
    p.addLines(points)
    p.closeSubpath()
    return p
}

// Cut each crystal at the perpendicular bisectors to neighbouring seeds.
func crystal(_ a:CGPoint, neighbours:[CGPoint], reach:CGFloat) -> [CGPoint] {
    var v = [CGPoint(x:a.x-reach,y:a.y-reach),CGPoint(x:a.x+reach,y:a.y-reach),
             CGPoint(x:a.x+reach,y:a.y+reach),CGPoint(x:a.x-reach,y:a.y+reach)]
    for b in neighbours where b != a {
        func distance(_ p:CGPoint) -> CGFloat {
            (p.x-(a.x+b.x)/2)*(b.x-a.x) + (p.y-(a.y+b.y)/2)*(b.y-a.y)
        }
        var out = [CGPoint]()
        var prev = v.last ?? a
        for p in v {
            let u = distance(prev), w = distance(p)
            if (u > 0) != (w > 0) {
                let t = u/(u-w)
                out.append(CGPoint(x:prev.x+t*(p.x-prev.x),y:prev.y+t*(p.y-prev.y)))
            }
            if w <= 0 { out.append(p) }
            prev = p
        }
        v = out
    }
    return v
}

private struct Sheet: View {
    let side: Bool
    let occupied: [CGRect]
    let controls: [CGRect]
    var body: some View {
        Canvas { g,s in
            let bounds = CGRect(origin:.zero,size:s)
            let light = Color(red:0.89,green:0.94,blue:0.97)
            let steel = Color(red:0.48,green:0.57,blue:0.65)
            g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[steel,light,steel,light,steel]),
                startPoint:.zero,endPoint:CGPoint(x:min(s.width,380),y:min(s.height,190))))
            var rng = Grain()
            let step:CGFloat = 15
            let nx = Int(s.width/step)+5, ny = Int(s.height/step)+5
            var sites = [CGPoint]()
            for y in 0..<ny {
                for x in 0..<nx {
                    sites.append(CGPoint(x:(CGFloat(x-2)+rng.next())*step,y:(CGFloat(y-2)+rng.next())*step))
                }
            }
            for y in 1..<(ny-1) {
                for x in 1..<(nx-1) {
                    let a = sites[y*nx+x]
                    var near = [CGPoint]()
                    for j in max(0,y-2)...min(ny-1,y+2) {
                        for i in max(0,x-2)...min(nx-1,x+2) { near.append(sites[j*nx+i]) }
                    }
                    let v = crystal(a,neighbours:near,reach:step*2)
                    let tint = rng.next() > 0.46 ? Color.white : Zinc.iron
                    g.fill(face(v),with:.color(tint.opacity(0.05+0.31*rng.next())))
                    for i in v.indices {
                        let p = v[i], q = v[(i+1)%v.count]
                        g.fill(face([a,p,q]),with:.color((rng.next()>0.4 ? Color.white : Zinc.iron).opacity(0.21*rng.next())))
                        if rng.next() > 0.62 {
                            let m = CGPoint(x:p.x*0.8+q.x*0.2,y:p.y*0.8+q.y*0.2)
                            g.fill(face([a,p,m]),with:.color(.white.opacity(0.23)))
                        }
                    }
                }
            }
            for _ in 0..<max(3,Int(max(s.width,s.height)/95)) {
                let x = rng.next()*max(0,s.width-31), y = 8+rng.next()*max(0,s.height-12)
                let length = 17+13*rng.next()
                let area = CGRect(x:x,y:y-6,width:length,height:9)
                if controls.contains(where: { $0.intersects(area) }) || Zinc.band(s,side,occupied).intersects(area) { continue }
                let line = face([CGPoint(x:x,y:y),CGPoint(x:x+length,y:y-5),CGPoint(x:x+5,y:y+0.45)])
                g.fill(line,with:.color(.white.opacity(0.85)))
                g.fill(line.offsetBy(dx:0,dy:-0.9),with:.color(Zinc.iron.opacity(0.55)))
            }
            let lip = min(4,occupied.filter{ !$0.isEmpty }.map(\.minY).min() ?? 4)
            g.fill(Path(CGRect(x:0,y:0,width:s.width,height:lip)),with:.linearGradient(
                Gradient(colors:[.white,light,steel,Zinc.iron]),startPoint:.zero,endPoint:CGPoint(x:0,y:lip)))
            let band = Zinc.band(s,side,occupied)
            if !band.isEmpty {
                g.clip(to:Path(band))
                g.fill(Path(band),with:.color(Zinc.paint))
                for i in stride(from:band.minX-band.height,through:band.maxX,by:16) {
                    g.fill(face([CGPoint(x:i,y:band.maxY),CGPoint(x:i+8,y:band.maxY),
                                 CGPoint(x:i+8+band.height,y:band.minY),CGPoint(x:i+band.height,y:band.minY)]),
                           with:.color(Color(white:0.11)))
                }
                for _ in 0..<14 {
                    let p = CGPoint(x:band.minX+band.width*rng.next(),y:band.minY+band.height*rng.next())
                    g.fill(face([p,CGPoint(x:p.x+2+4*rng.next(),y:p.y-1.5),CGPoint(x:p.x+1,y:p.y+1.6)]),
                           with:.color(light.opacity(0.83)))
                }
                g.stroke(Path(band),with:.color(Zinc.iron),lineWidth:1.6)
            }
        }
    }
}

private struct Plate: View {
    let active: Bool
    let down: Bool
    let button: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { geo in
            let s = geo.size
            let d = min(7.5,min(s.width,s.height)*0.19)
            let shape = RoundedRectangle(cornerRadius:button ? 3 : 4)
            ZStack {
                shape.fill(LinearGradient(colors:[.white.opacity(0.67),.white.opacity(0.39),.white.opacity(0.52)],startPoint:.top,endPoint:.bottom))
                shape.fill(Zinc.paint.opacity(down ? 0.62 : active ? 0.38 : 0))
                shape.strokeBorder(Zinc.iron.opacity(active ? 1 : 0.72),lineWidth:active ? 1.5 : 0.85)
                shape.inset(by:1).strokeBorder(active ? Zinc.paint : .white.opacity(0.78),lineWidth:active ? 2.4 : 0.8)
                if !button {
                    ForEach(0..<4,id:\.self) { i in
                        let pad = d/2+0.5
                        ZStack {
                            Circle().fill(Zinc.iron).shadow(color:.black.opacity(0.45),radius:0.6,y:0.7)
                            Circle().inset(by:0.8).fill(LinearGradient(colors:[.white,Color(white:0.87),Color(white:0.42),.white],startPoint:.topLeading,endPoint:.bottomTrailing))
                            Capsule().fill(Color.black).frame(width:d*0.61,height:1.25)
                                .shadow(color:.white,radius:0,y:0.55)
                                .rotationEffect(.degrees((i == 0 || i == 3 ? -32 : 22) + (active ? Zinc.turn : 0)))
                        }.frame(width:d,height:d)
                         .scaleEffect(active ? 1.1 : 1)
                         .position(x:i%2 == 0 ? pad : s.width-pad,y:i<2 ? pad : s.height-pad)
                    }
                }
            }.animation(reduce ? nil : .easeOut(duration:Zinc.duration),value:active)
        }
    }
}
