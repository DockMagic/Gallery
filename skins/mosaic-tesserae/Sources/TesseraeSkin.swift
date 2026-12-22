import DockMagicKit
import SwiftUI

struct TesseraeSkin: DockSkin {
    let id = "tesserae"
    let name = "Tesserae"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .white.opacity(0.04), pressed: .white.opacity(0.1),
                   selected: .cyan.opacity(0.08), text: .white, secondaryText: ink(0xd5e6ff),
                   separator: ink(0xd5b578))
    }
    func background(_ c: SkinContext) -> some View { Inlay(c: c) }
}

func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

struct Stone {
    let path: Path
    let center: CGPoint
    let shade: Int
    let position: Double
}

struct Mosaic {
    static let blues = [0x143b91,0x2158b0,0x164794,0x2560bb,0x123578,0x1766b5,0x3687bd,0x214ca2].map(ink)
    static let gold = [0xd39335,0xf9d476,0xeba947,0xffe79a,0xc88532,0xffc956,0xe8ab50,0xffdc86].map(ink)
    var field = [Path](repeating: Path(), count: 8)
    var trim = [Stone]()
    var ripple = [(Stone,Double,Double)]()
    var flowers = [CGRect]()

    static func crest(_ age: Double, distance: Double) -> Double {
        let front = -10 + 27 * age
        return max(0, 1 - abs(distance-front)/5.5) * min(1,max(0,(1.35-age)*2))
    }

    static func shine(_ time: Double, position: Double) -> Double {
        let x = (time.truncatingRemainder(dividingBy: 15)/15)*1.24 - 0.12
        return pow(max(0,1-abs(position-x)/0.105), 3)
    }

    // Signed distance from a rounded tile, negative inside.
    static func distance(_ p: CGPoint, _ r: CGRect) -> Double {
        let radius = min(r.width,r.height)*0.35
        let x = abs(p.x-r.midX)-r.width/2+radius
        let y = abs(p.y-r.midY)-r.height/2+radius
        return hypot(max(0,x),max(0,y))+min(0,max(x,y))-radius
    }

    init(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect], hover: CGRect?) {
        let length = side ? size.height : size.width
        let width = side ? size.width : size.height
        guard width > 10, length > 10 else { return }
        func point(_ u: Double,_ v: Double) -> CGPoint {
            side ? CGPoint(x:v,y:u) : CGPoint(x:u,y:v)
        }
        var seed: UInt64 = 312
        func random() -> Double {
            seed = seed &* 6364136223846793005 &+ 1
            return Double(seed >> 40)/16777216
        }
        let rows = max(6,Int((width/3.65).rounded()))
        let cols = max(4,Int((length/3.85).rounded()))
        func row(_ j: Int) -> [CGPoint] {
            let t = Double(j)/Double(rows)
            return (0...cols).map { i in
                let u = (Double(i) + (random()-0.5)*0.32)*length/Double(cols)
                let bend = sin(.pi*t)*(5*sin(u/15 + t*2) + 2*sin(u/8))
                return point(u,t*width+bend+(random()-0.5)*0.85)
            }
        }
        var top = row(0)
        for j in 0..<rows {
            let bottom = row(j+1)
            for i in 0..<cols {
                let corners = [top[i],top[i+1],bottom[i+1],bottom[i]]
                let p = CGPoint(x:(top[i].x+bottom[i+1].x)/2,y:(top[i].y+bottom[i+1].y)/2)
                var path = Path()
                path.addLines(corners.map { CGPoint(x:$0.x*0.86+p.x*0.14,y:$0.y*0.86+p.y*0.14) })
                path.closeSubpath()
                let k = Int(random()*8)
                field[k].addPath(path)
                if let h = hover, h.insetBy(dx:-27,dy:-27).contains(p),
                   !controls.contains(where: { $0.intersects(path.boundingRect) }) {
                    let d = Self.distance(p,h)
                    if d > -15 && d < 26 {
                        let protected = tiles.contains { $0 != h && $0.intersects(path.boundingRect) }
                        let strength = protected ? 0.09 : (d < -3 ? 0.16 : 1.0)
                        ripple.append((Stone(path:path,center:p,shade:k,position:0),d,strength))
                    }
                }
            }
            top = bottom
        }
        // Follow the shell with separate, bevel-like gold inlays.
        let outline = CGRect(origin:.zero,size:size).insetBy(dx:1.85,dy:1.85)
        let rim = Path(roundedRect:outline,cornerRadius:8.15)
        let count = Int((2*(length+width)-28)/5)
        for i in 0..<count {
            let a = Double(i)/Double(count)
            let b = (Double(i)+0.86)/Double(count)
            let path = rim.trimmedPath(from:a,to:b).strokedPath(StrokeStyle(lineWidth:2.65))
            let box = path.boundingRect
            if controls.contains(where: { $0.intersects(box) }) { continue }
            let p = CGPoint(x:box.midX,y:box.midY)
            trim.append(Stone(path:path,center:p,shade:Int(random()*8),position:(side ? p.y : p.x)/length))
        }
        func flower(_ u: Double,_ v: Double,_ diameter: Double) {
            let p = point(u,v)
            for s in stride(from:diameter,through:9,by:-1) {
                let box = CGRect(x:p.x-s/2,y:p.y-s/2,width:s,height:s)
                if outline.insetBy(dx:1.5,dy:1.5).contains(box),
                   !controls.contains(where: { $0.insetBy(dx:-0.5,dy:-0.5).intersects(box) }),
                   !flowers.contains(where: { $0.intersects(box) }),
                   tiles.allSatisfy({ Self.distance(p,$0) >= s/2-2.7 }) {
                    flowers.append(box)
                    break
                }
            }
        }
        for (a,b) in zip(tiles,tiles.dropFirst()) {
            let u = side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
            let gap = side ? b.minY-a.maxY : b.minX-a.maxX
            if gap >= 11 { flower(u,width/2,min(16,gap)) }
            else {
                flower(u,9.5,12)
                flower(u,width-9.5,12)
            }
        }
        if side {
            for v in [width*0.22,width*0.78] { flower(10,v,13) }
        } else {
            flower(length-24,width/2,14)
            flower(length-9,width/2,12)
        }
    }
}

struct Inlay: View {
    let c: SkinContext
    @State private var began: Date?
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        let side = c.edge != .bottom
        let h = c.hoveredIndex.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let controls = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
        let art = Mosaic(size:c.size,side:side,tiles:c.tiles,controls:controls,hover:h)
        ZStack {
            Canvas { g,size in
                g.fill(Path(CGRect(origin:.zero,size:size)),with:.color(ink(0x041337)))
                for i in art.field.indices { g.fill(art.field[i],with:.color(Mosaic.blues[i])) }
                for r in c.tiles + controls {
                    let plate = Path(roundedRect:r,cornerRadius:min(r.width,r.height)*0.35)
                    let colors = r == h ? [0x144386,0x08255a] : [0x08245c,0x03123a]
                    g.fill(plate,with:.linearGradient(Gradient(colors:colors.map { ink($0).opacity(0.86) }),
                                                      startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
                }
                for s in art.trim { g.fill(s.path,with:.color(Mosaic.gold[s.shade])) }
            }
            DMAnimation(c,fps:10) { t in
                Canvas { g,_ in
                    let age = reduced ? 0.31 : began.map { Date().timeIntervalSince($0) } ?? 0.31
                    if age < 1.35 {
                        for (s,d,strength) in art.ripple {
                            let light = Mosaic.crest(age,distance:d)
                            if light > 0 {
                                g.fill(s.path,with:.color(Mosaic.gold[s.shade].opacity(light*strength)))
                            }
                        }
                    }
                    for s in art.trim {
                        let light = Mosaic.shine(t,position:s.position)
                        if light > 0.006 {
                            g.fill(s.path,with:.color(ink(0xfffdec).opacity(light)))
                        }
                    }
                }
            }
            Canvas { g,_ in
                for box in art.flowers {
                    g.fill(Path(ellipseIn:box),with:.color(ink(0x05133b)))
                    let r = box.width/2
                    func vertex(_ i:Int,_ radius:Double) -> CGPoint {
                        let a = Double(i)*Double.pi/8
                        return CGPoint(x:box.midX+cos(a)*radius*r,y:box.midY+sin(a)*radius*r)
                    }
                    for i in stride(from:0,to:16,by:2) {
                        var petal = Path()
                        petal.addLines([vertex(i,0.22),vertex(i-1,0.49),vertex(i,1),vertex(i+1,0.49)])
                        petal.closeSubpath()
                        g.fill(petal,with:.color(ink(i%4 == 0 ? 0xffe598 : 0xe5a442)))
                    }
                }
            }
        }.onChange(of:c.hoveredIndex) { _,_ in began = Date() }
    }
}
