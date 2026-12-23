import SwiftUI
import DockMagicKit

struct Cloth {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }

    // A two-over-two linen weave, with individual yarn thickness and slubs.
    static let weave: Image? = {
        let n = 256
        var pixels = [UInt8]()
        var seed = 421
        func random() -> Double {
            seed = (seed * 16807) % 2147483647
            return Double(seed)/2147483647 - 0.5
        }
        let yarn = (0..<128).map { _ in random()*21 }
        for y in 0..<n {
            for x in 0..<n {
                let warp = (y/4 + x/4) % 2 == 0
                let u = warp ? x : y, v = warp ? y : x
                let light = [-12.0,9,5,-3][u%4] + [-6.0,3,2,-4][v%4]
                let level = light * 1.42 + yarn[u/4 + (warp ? 0 : 64)] + random()*16
                pixels += [UInt8(clamping:Int(224+level)),UInt8(202+level),UInt8(168+level),255]
            }
        }
        guard let data = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width:n,height:n,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:n*4,
                    space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGBitmapInfo(rawValue:CGImageAlphaInfo.noneSkipLast.rawValue),
                    provider:data,decode:nil,shouldInterpolate:false,intent:.defaultIntent) else { return nil }
        return Image(decorative:image,scale:2)
    }()

    func sew(_ g: inout GraphicsContext) {
        let bar = CGRect(origin:.zero,size:c.size)
        let a = side ? bar.height : bar.width
        let b = side ? bar.width : bar.height
        func point(_ x:Double,_ y:Double)->CGPoint { side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y) }
        func wash(_ p: Path,_ color:Int,_ alpha:Double=1) {
            g.fill(p,with:.color(flax(color).opacity(alpha)))
        }
        func line(_ p:Path,_ color:Int,_ weight:Double,_ alpha:Double=1) {
            g.stroke(p,with:.color(flax(color).opacity(alpha)),style:.init(lineWidth:weight,lineCap:.round,lineJoin:.round))
        }
        func cord(_ x:Double,_ y:Double,_ u:Double,_ v:Double,_ color:Int,_ weight:Double) {
            var p = Path()
            p.move(to:point(x,y))
            p.addLine(to:point(u,v))
            line(p,color,weight)
        }
        wash(Path(bar),0xe3cba8)
        if let weave = Self.weave { g.fill(Path(bar),with:.tiledImage(weave)) }
        g.fill(Path(bar),with:.linearGradient(Gradient(colors:[
            flax(0x673713).opacity(0.42),flax(0x946036).opacity(0.12),flax(0xffeac6).opacity(0.17),
            flax(0x8a5b31).opacity(0.1),flax(0x5e3719).opacity(0.53)
        ]),startPoint:point(0,0),endPoint:point(0,b)))

        for r in c.tiles {
            let face = Path(roundedRect:r,cornerRadius: min(8,r.height*0.15))
            for (d,opacity) in [(4.6,0.14),(2.8,0.25),(1.3,0.49)] {
                line(face.offsetBy(dx:0,dy:0.85),0x5b3219,d,opacity)
            }
            wash(face,0xfff6e0,0.56)
            line(face,0xfff5d8,1.8,0.98)
            let fold = Path(roundedRect:r.insetBy(dx:1.6,dy:1.6),cornerRadius:5)
            line(fold,0xc59361,2,0.28)
            // The hem turns into each raised fold at the four corners.
            let lo = side ? r.minY : r.minX
            let hi = side ? r.maxY : r.maxX
            for s in [1.0,-1.0] {
                let y = s > 0 ? 0.0 : b
                for sign in [1.0,-1.0] {
                    let x = sign > 0 ? lo : hi
                    cord(x - sign*1.2,y+s*2,x+sign*7,y+s*9,0x9e673f,3.3)
                    cord(x - sign*1.2,y+s*2,x+sign*7,y+s*9,0xffecc4,2.1)
                }
            }
        }

        for s in [1.0,-1.0] {
            let y = s > 0 ? 0.0 : b
            let h = side ? 2.8 : 4.35
            cord(4,y+s*h/2,a-4,y+s*h/2,0x744729,h)
            let count = max(1,Int((a-8)/8.3))
            let dx = (a-8)/Double(count)
            for i in 0..<count {
                let x = 4 + dx*(Double(i)+0.5) + 0.32*sin(Double(i)*2.7)
                let l = dx*0.37 + 0.24*cos(Double(i)*1.8)
                for t in [1.0,-1.0] {
                    cord(x+t*l,y+s*0.5,x+t*1.2,y+s*(h-0.5),0xd7b889,2.5)
                    cord(x+t*l-0.5,y+s*0.5,x+t*1.2-0.5,y+s*(h-0.5),0xffe7bc,1)
                }
            }
            cord(4,y+s*(h+0.3),a-4,y+s*(h+0.3),0xffe4b7,1)
            cord(4,y+s*0.6,a-4,y+s*0.6,0xe7c28e,1.2)
        }

        if let r = c.separator {
            let p = Path(roundedRect:r.insetBy(dx:side ? 0 : -1.8,dy:side ? -1.8 : 0),cornerRadius:2)
            wash(p,0x916333,0.3)
            line(p,0xffe5bb,1.3)
        }
        for (i,slot) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
            guard let r = slot else { continue }
            let control: SkinControl = i == 0 ? .add : (i == 1 ? .settings : .pin)
            let seat = Path(ellipseIn:r.insetBy(dx:0.8,dy:0.8))
            let down = c.pressedControl == control
            wash(seat,0xfff4d9,0.54)
            line(seat.offsetBy(dx:0,dy:0.95),0xffeac5,2.8)
            line(seat,0x57341c,2.3,0.85)
            line(seat,c.hoveredControl == control || down ? 0xaa1233 : 0x787133,down ? 2.7 : 1.7)
            var thread = g
            thread.translateBy(x:0,y:-0.35)
            thread.stroke(seat,with:.color(flax(0xffdc99)),
                          style:StrokeStyle(lineWidth:0.78,lineCap:.round,dash:[3.3,2.5]))
        }

        // Tassels hang down the screen, even where the hems run vertically.
        if side {
            let controls = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
            for top in [true,false] {
                let room = top ? (c.tiles.first?.minY ?? 24) - 4.5
                               : a - max((c.tiles.last?.maxY ?? 0)+4.5,(c.separator?.maxY ?? 0)+3)
                if let tassel = Tassel.corner(bar:bar,room:room,top:top,
                                               left:top == (c.edge == .left),controls:controls) {
                    tassel.draw(&g)
                }
            }
        } else {
            Tassel.leading(margin:c.tiles.first?.minX ?? 12, height:b)?.draw(&g)
            let trailing = [c.addButton,c.settingsButton,c.tiles.last].compactMap { $0 }.map(\.maxX).max()
            let room = a - (trailing ?? a-14)
            guard room >= 5, b >= 10 else { return }
            let x = a - room/2
            let radius = min(7.6,(room-2)/2)
            let start = b*0.19
            let length = b*0.60
            let knot = start + length*0.38
            cord(x,4,x,start,0x70381d,2.7)
            cord(x-0.5,4,x-0.5,start,0xf0ce92,1.2)
            var loop = Path()
            loop.move(to:point(x,knot))
            loop.addCurve(to:point(x,start),control1:point(x-radius,knot-4),control2:point(x-radius*0.5,start))
            loop.addCurve(to:point(x,knot),control1:point(x+radius*0.5,start),control2:point(x+radius,knot-4))
            line(loop,0x742130,2.6)
            line(loop,0xe4544a,0.85)
            for j in -4...4 {
                let t = Double(j)/4
                let tip = start + length - 2.5*t*t + sin(4*t)
                cord(x+t*radius*0.27,knot,x+t*radius*0.85,tip,0x62151a,2.1)
                cord(x+t*radius*0.27,knot,x+t*radius*0.85,tip,j%3 == 0 ? 0xda393d : 0xa90c2b,1.32)
            }
            for k in -1...1 {
                let y = knot + 1.4*Double(k)
                cord(x-radius*0.47,y,x+radius*0.47,y,k == 0 ? 0xc39b42 : 0x4e541d,1.7)
            }
        }
    }
}

struct Tassel {
    let frame: CGRect
    let anchor: CGPoint

    static func corner(bar: CGRect, room: Double, top: Bool, left: Bool,
                       controls: [CGRect]) -> Tassel? {
        let available = min(top ? 18 : 20,room-2)
        guard available >= 9 else { return nil }
        let row = CGRect(x:0,y:top ? 2 : bar.height-available-2,width:bar.width,height:available)
        let seats = controls.map { $0.insetBy(dx:-2.5,dy:-2.5) }.filter { row.intersects($0) }
        // Prefer alternating corners. An off-centre button may leave more
        // cloth at the opposite edge.
        for atLeft in [left,!left] {
            let space = seats.map { atLeft ? $0.minX : bar.width-$0.maxX }.min() ?? bar.width
            let width = min(available*0.57,10,space-1.75)
            guard width >= 4 else { continue }
            let height = min(available,width*2.55)
            let y = row.midY-height/2
            let inset = min(5.0,space-width)
            let x = atLeft ? inset : bar.width-inset-width
            let frame = CGRect(x:x,y:y,width:width,height:height)
            return Tassel(frame:frame,anchor:CGPoint(x:atLeft ? 2.6 : bar.width-2.6,y:y+0.9))
        }
        // On very narrow bars the pair of seats fills the whole row.
        // Use the free corner below them, including clearance for the tie.
        if !top, let bottom = seats.map(\.maxY).max() {
            let height = min(available,bar.height-bottom-1)
            guard height >= 6 else { return nil }
            let width = min(8,height*0.65)
            let x = left ? 4.0 : bar.width-4-width
            let y = bar.height-height-1
            return Tassel(frame:CGRect(x:x,y:y,width:width,height:height),
                          anchor:CGPoint(x:left ? 2.6 : bar.width-2.6,y:y+0.9))
        }
        return nil
    }

    static func leading(margin: CGFloat, height: CGFloat) -> Tassel? {
        // The first tile's outer Xs reach up to five points into the margin.
        let width = min(7.5,margin-5-2-0.65)
        guard width >= 3, height >= 22 else { return nil }
        let h = min(height*0.63, width*4.95)
        let frame = CGRect(x:0.65,y:(height-h)*0.45,width:width,height:h)
        return Tassel(frame:frame,anchor:CGPoint(x:frame.midX,y:4))
    }

    func draw(_ g: inout GraphicsContext) {
        let w = frame.width, h = frame.height
        let x = frame.midX, y = frame.minY
        let neck = y + h*0.43
        let crown = y + h*0.16
        func stroke(_ path: Path,_ dye:Int,_ weight:Double) {
            g.stroke(path,with:.color(flax(dye)),style:.init(lineWidth:weight,lineCap:.round))
        }
        var tie = Path()
        tie.move(to:anchor)
        tie.addQuadCurve(to:CGPoint(x:x,y:crown),control:CGPoint(x:x,y:anchor.y))
        stroke(tie,0x72431e,1.75)
        stroke(tie,0xeecc88,0.78)
        var loop = Path()
        for sign in [-1.0,1.0] {
            loop.move(to:CGPoint(x:x,y:neck))
            loop.addCurve(to:CGPoint(x:x,y:crown),
                          control1:CGPoint(x:x+sign*w*0.31,y:neck-h*0.09),
                          control2:CGPoint(x:x+sign*w*0.24,y:crown))
        }
        stroke(loop,0x6d1226,min(w*0.32,1.95))
        stroke(loop,0xd9343e,min(w*0.16,0.96))

        let strands = w < 6 ? 2 : 3
        let weight = min(1.85,w/Double(strands*2))
        for i in -strands...strands {
            let t = Double(i)/Double(strands)
            let tip = frame.maxY - weight/2 - 0.095*h*t*t - (i%2 == 0 ? 0 : 0.75)
            var strand = Path()
            strand.move(to:CGPoint(x:x+w*0.14*t,y:neck))
            strand.addLine(to:CGPoint(x:x+(w-weight)*0.5*t,y:tip))
            stroke(strand,0x661327,weight)
            stroke(strand,i%2 == 0 ? 0xc11832 : 0xf04743,weight*0.56)
        }
        let wrap = min(1.45,h*0.071)
        for j in -1...1 {
            var band = Path()
            let v = neck + Double(j)*wrap*0.83
            band.move(to:CGPoint(x:x-w*0.23,y:v))
            band.addLine(to:CGPoint(x:x+w*0.23,y:v-0.32))
            stroke(band,j == 0 ? 0xe8b54b : 0x4c5019,wrap)
        }
    }
}
