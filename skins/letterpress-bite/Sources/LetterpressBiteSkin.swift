import DockMagicKit
import SwiftUI

struct LetterpressBiteSkin: DockSkin {
    let id = "letterpress-bite"
    let name = "Letterpress Bite"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.04),
                   text: .black, secondaryText: .black, separator: .black.opacity(0.45))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Cotton(size: c.size, side: c.edge != .bottom)
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let plate = Plate(size: r.size, side: c.edge != .bottom)
                Impression(c: c, plate: plate, active: c.hoveredIndex == i || c.pressedIndex == i,
                           pressed: c.pressedIndex == i)
                    .frame(width: r.width + 6, height: r.height + 6)
                    .position(x: r.midX, y: r.midY)
            }
        }.frame(width: c.size.width, height: c.size.height).clipped()
    }
}

private let umber = Color(red: 0.29, green: 0.202, blue: 0.10)

private struct Cotton: View {
    let size: CGSize
    let side: Bool
    // A fixed patch of pulp, shared by all lengths of stock.
    static let grain: CGImage? = {
        var seed: UInt64 = 91
        func random() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 40) / 16777216
        }
        let n = 384
        guard let g = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8,
                                bytesPerRow: n*4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        g.setLineCap(.round)
        for i in 0..<65000 {
            let x = random()*384, y = random()*384
            let angle = random()*6.283
            let length = i < 58000 ? random()*2 : 3 + random()*13
            let dx = length*cos(angle), dy = length*sin(angle)
            let dark = random() < 0.38
            g.setStrokeColor(red: dark ? 0.32 : 1, green: dark ? 0.23 : 1,
                             blue: dark ? 0.14 : 1, alpha: random()*(dark ? 0.13 : 0.48))
            g.setLineWidth(0.5 + random()*1.7)
            g.move(to: CGPoint(x:x,y:y))
            g.addQuadCurve(to: CGPoint(x:x+dx,y:y+dy),
                           control: CGPoint(x:x+dx*0.5-dy*0.18,y:y+dy*0.5+dx*0.18))
            g.strokePath()
        }
        return g.makeImage()
    }()

    var body: some View {
        Canvas { g, s in
            let bounds = CGRect(origin:.zero,size:s)
            g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[
                Color(red:0.976,green:0.954,blue:0.90),Color(red:0.923,green:0.89,blue:0.81)
            ]),startPoint:.zero,endPoint:side ? CGPoint(x:s.width,y:0) : CGPoint(x:0,y:s.height)))
            if let grain = Self.grain {
                let image = Image(decorative:grain,scale:2)
                g.fill(Path(bounds),with:.tiledImage(image))
            }
            var border = Path()
            let length = side ? s.height : s.width
            let breadth = side ? s.width : s.height
            let count = max(1,Int(length/9))
            let step = length/CGFloat(count)
            for i in 0..<count {
                let x = CGFloat(i)*step
                for flip in [false,true] {
                    func p(_ a:CGFloat,_ b:CGFloat)->CGPoint {
                        let depth = side ? b*0.69 : b
                        let d = flip ? breadth-depth : depth
                        return side ? CGPoint(x:d,y:x+a*step) : CGPoint(x:x+a*step,y:d)
                    }
                    border.move(to:p(0.03,1.7))
                    border.addLine(to:p(0.5,0.2))
                    border.addLine(to:p(0.97,1.7))
                    border.addLine(to:p(0.5,3.2))
                    border.closeSubpath()
                }
            }
            g.fill(border.offsetBy(dx:0.4,dy:0.8),with:.color(.white))
            g.fill(border,with:.color(umber.opacity(0.62)))
            g.fill(border.offsetBy(dx:0.25,dy:0.55),with:.color(.white.opacity(0.32)))
            g.stroke(Path(bounds),with:.color(umber.opacity(0.45)),lineWidth:1.4)
        }.frame(width:size.width,height:size.height)
    }
}

struct Pass {
    static func fraction(_ elapsed: Double, entering: Bool) -> CGFloat {
        min(1,max(0,elapsed/(entering ? 1.05 : 0.72)))
    }
}

struct Plate {
    let size: CGSize
    let side: Bool
    var scale: CGFloat { min(1.65, min(min(size.width,size.height)/38, (side ? size.width : size.height)/40)) }
    var rect: CGRect {
        let x: CGFloat = side ? 3.55 : 1.05
        let y: CGFloat = side ? 1.75 : 2.85
        return CGRect(x:x,y:y,width:size.width+6-2*x,height:size.height+6-2*y)
    }
    var corner: CGFloat { 6.6*scale }
    var cut: Path {
        let k = scale
        var result = Path()
        let r = rect
        for (offset, weight) in [(CGFloat(0),CGFloat(2.65)),(3.65,0.95)] {
            let limit = side ? size.height : size.width
            let fit = min(1,limit/45)
            let d = offset*k*fit, w = weight*k*fit
            for y in [r.minY+d,r.maxY-d-w] {
                result.addRect(CGRect(x:r.minX+corner,y:y,width:r.width-2*corner,height:w))
            }
            for x in [r.minX+d,r.maxX-d-w] {
                result.addRect(CGRect(x:x,y:r.minY+corner,width:w,height:r.height-2*corner))
            }
        }
        for x in [r.minX,r.maxX-corner] {
            for y in [r.minY,r.maxY-corner] {
                let box = CGRect(x:x,y:y,width:corner,height:corner)
                result.addRect(box)
                result.addPath(Path(box.insetBy(dx:1.35*k,dy:1.35*k)),
                               transform:CGAffineTransform(a:-1,b:0,c:0,d:1,tx:2*box.midX,ty:0))
                result.addRect(box.insetBy(dx:2.25*k,dy:2.25*k))
            }
        }
        return result
    }
}

private struct Impression: View {
    let c: SkinContext
    let plate: Plate
    let active: Bool
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start: Date?
    @State private var extent: CGFloat = 1

    var body: some View {
        let cut = plate.cut
        ZStack {
            Canvas { g,_ in
                let d = plate.scale
                g.fill(cut.offsetBy(dx:0.6*d,dy:1.1*d),with:.color(.white))
                g.fill(cut,with:.color(umber.opacity(0.68)))
                g.clip(to:cut)
                g.fill(cut.offsetBy(dx:0.65*d,dy:1.15*d),with:.color(.white.opacity(0.55)))
                g.fill(cut.offsetBy(dx:0.95*d,dy:1.6*d),with:.color(.white.opacity(0.22)))
            }
            if pressed || reduce || start == nil {
                if active { ink(cut,1,1) }
            } else if let start {
                DMAnimation(c, fps: 12) { t in
                    let f = Pass.fraction(Date().timeIntervalSince(start), entering: active)
                    ink(cut,active ? f : extent,active ? 1 : 1-f)
                        .onChange(of:t) { _,_ in if f >= 1 { self.start = nil } }
                }
            }
        }
        .onChange(of:active) { _,on in
            extent = on ? 1 : Pass.fraction(-(start?.timeIntervalSinceNow ?? -2), entering: true)
            start = reduce || pressed ? nil : Date()
        }
        .onChange(of:pressed) { _,down in if down { start = nil } }
    }

    func ink(_ path:Path,_ progress:CGFloat,_ alpha:Double) -> some View {
        Canvas { g,s in
            g.opacity = alpha
            g.clip(to:path)
            let length = plate.side ? s.height : s.width
            let front = length*progress
            func band(_ x:CGFloat,_ width:CGFloat)->Path {
                Path(plate.side ? CGRect(x:0,y:x,width:s.width,height:width)
                     : CGRect(x:x,y:0,width:width,height:s.height))
            }
            g.clip(to:band(0,front))
            let ink = pressed ? Color(red:0.61,green:0.072,blue:0.02) : Color(red:0.91,green:0.185,blue:0.048)
            g.fill(path,with:.color(pressed ? .black : Color(red:0.55,green:0.085,blue:0.015)))
            g.fill(path.offsetBy(dx:0.55,dy:0.9),with:.color(ink))
            g.fill(path.offsetBy(dx:0.7,dy:1),with:.color(.black.opacity(0.08)))
            if let grain = Cotton.grain {
                g.opacity = alpha*0.43
                g.fill(path,with:.tiledImage(Image(decorative:grain,scale:2)))
            }
            g.opacity = alpha
            if progress < 1 {
                let width = min(12, length*0.18)
                func axis(_ t:CGFloat) -> CGPoint {
                    plate.side ? CGPoint(x:0,y:t) : CGPoint(x:t,y:0)
                }
                let sheen = Gradient(colors:[.black.opacity(0.15), .black.opacity(0.72),
                    .white.opacity(0.68), .black.opacity(0.39), .black.opacity(0.8)])
                g.fill(band(front-width,width),with:.linearGradient(sheen,
                    startPoint:axis(front-width),endPoint:axis(front)))
            }
        }
    }
}
