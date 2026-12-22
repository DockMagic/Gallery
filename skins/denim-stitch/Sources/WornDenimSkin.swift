import SwiftUI
import DockMagicKit

struct WornDenimSkin: DockSkin {
    let id = "worn-denim"
    let name = "Worn Denim"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .black.opacity(0.18),
                   selected: .white.opacity(0.07), text: .white, secondaryText: .white,
                   separator: .white.opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { Denim(c: c) }
}

enum Sewing {
    static let orange = Color(red: 1, green: 0.55, blue: 0.18)
    static let straw = Color(red: 1, green: 0.83, blue: 0.48)
    static let ink = Color(red: 0.013, green: 0.052, blue: 0.15)
    static func seconds(_ r: CGRect) -> Double {
        min(1.45, max(0.68, (r.width + r.height) / 155))
    }

    // One repeat of the diagonal weave, with uneven yarn and flecks of weft.
    static let cloth: Image = {
        let n = 384
        var bytes = [UInt8]()
        var seed: UInt32 = 717
        func grain() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed >> 16) / 65535 - 0.5
        }
        let warp = (0..<n).map { _ in grain() }
        for y in 0..<n {
            let yarn = grain() * 13
            for x in 0..<n {
                let ridge = cos(Double(x+y) * .pi / 4)
                let v = grain()*36 + yarn + warp[x]*18 + ridge*20
                let fleck = (x+2*y)%8 == 0 ? 25.0 : 0
                for base in [42.0,86,141] {
                    bytes.append(UInt8(max(0,base + v + fleck)))
                }
                bytes.append(255)
            }
        }
        let source = CGDataProvider(data: Data(bytes) as CFData)!
        let cg = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                         space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.last.rawValue),
                         provider:source,decode:nil,shouldInterpolate:true,intent:.defaultIntent)!
        return Image(decorative:cg,scale:2)
    }()

    static func pocket(_ r: CGRect) -> Path {
        let a = min(6, r.height/6, r.width/6)
        let l = r.minX, t = r.minY, b = r.maxY, h = r.maxX
        var p = Path()
        p.move(to: CGPoint(x:l+a,y:t))
        p.addLine(to: CGPoint(x:h-a,y:t))
        p.addQuadCurve(to: CGPoint(x:h,y:t+a/2),control:CGPoint(x:h,y:t))
        p.addLine(to:CGPoint(x:h-0.8,y:b-a))
        p.addLine(to:CGPoint(x:h-2*a,y:b-1))
        p.addLine(to:CGPoint(x:r.midX,y:b))
        p.addLine(to:CGPoint(x:l+2*a,y:b-1))
        p.addLine(to:CGPoint(x:l+0.8,y:b-a))
        p.addLine(to:CGPoint(x:l,y:t+a/2))
        p.addQuadCurve(to:CGPoint(x:l+a,y:t),control:CGPoint(x:l,y:t))
        p.closeSubpath()
        return p
    }

    static func rip(_ area: CGRect, _ obstacles: [CGRect]) -> CGRect? {
        for (w,h) in [(19.0,8.0),(7,20),(17,6),(5,19),(10,6),(17,3.5),(3.5,16)] {
            guard area.width >= w, area.height >= h else { continue }
            for y in stride(from:area.minY,through:area.maxY-h,by:1) {
                for x in stride(from:area.minX,through:area.maxX-w,by:1) {
                    let r = CGRect(x:x,y:y,width:w,height:h)
                    if !obstacles.contains(where: { $0.intersects(r) }) { return r }
                }
            }
        }
        return nil
    }
}

struct Denim: View {
    let c: SkinContext
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g, size in
                let bar = CGRect(origin:.zero,size:size)
                let side = c.edge != .bottom
                let across = side ? size.width : size.height
                let length = side ? size.height : size.width
                func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                    side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
                }
                g.fill(Path(bar),with:.tiledImage(Sewing.cloth))
                for i in 0...Int(length/119) {
                    let center = point(CGFloat(i)*119+21, across * (i.isMultiple(of:2) ? 0.18 : 0.86))
                    g.fill(Path(bar),with:.radialGradient(Gradient(colors:[Color(red:0.69,green:0.86,blue:1).opacity(0.36),.clear]),center:center,startRadius:1,endRadius:75))
                }
                let blocked = c.occupied + [c.separator].compactMap { $0 }
                let margin = blocked.reduce(CGFloat(5)) { m,r in
                    min(m,side ? min(r.minX,size.width-r.maxX) : min(r.minY,size.height-r.maxY))
                }
                let hem = max(0,min(4.5,margin))
                let dash = StrokeStyle(lineWidth:min(1.15,hem*0.30),lineCap:.round,dash:[4.2,2.4])
                if hem > 0 {
                    for d in [hem*0.24,hem*0.76,across-hem*0.24,across-hem*0.76] {
                        var line = Path()
                        line.move(to:point(4,d))
                        line.addLine(to:point(length-4,d))
                        g.stroke(line,with:.color(Sewing.ink),lineWidth:hem*0.47)
                        g.stroke(line,with:.color(Sewing.orange),style:dash)
                    }
                }
                for r in c.tiles {
                    let pocket = Sewing.pocket(r.insetBy(dx:0.3,dy:0.4))
                    g.fill(pocket,with:.linearGradient(Gradient(colors:[Sewing.ink.opacity(0.7),Sewing.ink.opacity(0.42)]),startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY)))
                    g.stroke(pocket,with:.color(Sewing.ink.opacity(0.84)),lineWidth:1.2)
                    g.stroke(pocket,with:.color(Sewing.straw.opacity(0.69)),style:StrokeStyle(lineWidth:0.85,lineCap:.round,dash:[2.6,2]))
                    g.fill(Path(CGRect(x:r.minX+3,y:r.minY+1.6,width:max(0,r.width-6),height:0.8)),with:.color(.white.opacity(0.24)))
                }
                for (button,control) in [(c.addButton,SkinControl.add),(c.settingsButton,.settings),(c.pinButton,.pin)] {
                    if let r = button {
                        let path = Path(roundedRect:r,cornerRadius:4)
                        g.fill(path,with:.color(Sewing.ink.opacity(0.64)))
                        g.stroke(path,with:.color(c.hoveredControl == control ? Sewing.orange : .white.opacity(0.35)),lineWidth:c.hoveredControl == control ? 1.6 : 0.7)
                    }
                }
                for x in [false,true] {
                    for y in [false,true] {
                        for d in stride(from:CGFloat(10),through:5,by:-0.5) {
                            let r = CGRect(x:x ? size.width-d-0.6 : 0.6,y:y ? size.height-d-0.6 : 0.6,width:d,height:d)
                            if blocked.contains(where:{$0.intersects(r)}) { continue }
                            g.fill(Path(ellipseIn:r),with:.radialGradient(Gradient(colors:[.white,Color(red:1,green:0.66,blue:0.39),Color(red:0.69,green:0.29,blue:0.13),Color(red:0.33,green:0.11,blue:0.06),Sewing.straw,Sewing.ink]),center:CGPoint(x:r.midX-0.6,y:r.midY-0.8),startRadius:0,endRadius:d*0.56))
                            g.stroke(Path(ellipseIn:r.insetBy(dx:d*0.19,dy:d*0.19)),with:.color(.black.opacity(0.55)),lineWidth:0.7)
                            break
                        }
                    }
                }
                let area = side ? CGRect(x:11,y:4,width:size.width-22,height:11) : CGRect(x:size.width-72,y:hem+8,width:59,height:size.height-2*hem-16)
                if let r = Sewing.rip(area.intersection(bar.insetBy(dx:11,dy:0)),blocked) {
                    var threads = g
                    threads.translateBy(x:r.midX,y:r.midY)
                    if r.height > r.width { threads.rotate(by:.degrees(90)) }
                    threads.scaleBy(x:max(r.width,r.height)/20,y:min(r.width,r.height)/6)
                    threads.fill(Path(ellipseIn:CGRect(x:-10,y:-3,width:20,height:6)),with:.color(Sewing.ink))
                    for i in -1...1 {
                        let y = CGFloat(i)*1.8
                        var p = Path()
                        p.move(to:CGPoint(x:-9+abs(y),y:y-0.5))
                        p.addQuadCurve(to:CGPoint(x:9-abs(y),y:y+0.4),control:CGPoint(x:2,y:y+CGFloat(i)*1.2))
                        threads.stroke(p,with:.color(.white),lineWidth:0.88)
                    }
                    for k in [-7,-4,2,6] {
                        let x = CGFloat(k)
                        var fluff = Path()
                        fluff.move(to:CGPoint(x:x-1,y:-2.9))
                        fluff.addLine(to:CGPoint(x:x,y:-0.9))
                        fluff.move(to:CGPoint(x:x,y:2.9))
                        fluff.addLine(to:CGPoint(x:x+1.5,y:0.8))
                        threads.stroke(fluff,with:.color(.white.opacity(0.85)),lineWidth:0.78)
                    }
                }
            }
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                let r = c.tiles[i]
                Needle(rect:r).id(i).frame(width:r.width,height:r.height).offset(x:r.minX,y:r.minY)
            }
        }
    }
}

struct Needle: View {
    let rect: CGRect
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var sewn = false
    var body: some View {
        let pocket = Sewing.pocket(CGRect(origin:.zero,size:rect.size).insetBy(dx:1,dy:1))
        ZStack {
            pocket.fill(Color.blue.opacity(0.19))
            pocket.stroke(Sewing.orange.opacity(0.42),lineWidth:2)
            pocket.stroke(Sewing.orange,style:StrokeStyle(lineWidth:2,lineCap:.round,dash:[3.8,3.2]))
            Sewing.pocket(CGRect(origin:.zero,size:rect.size).insetBy(dx:2.65,dy:2.65)).trim(from:0,to:sewn || reduce ? 1 : 0)
                .stroke(Color(red:1,green:0.94,blue:0.69),style:StrokeStyle(lineWidth:1.1,lineCap:.round,dash:[3.4,3.4]))
        }
        .onAppear {
            withAnimation(.linear(duration:Sewing.seconds(rect))) { sewn = true }
        }
    }
}
