import SwiftUI
import DockMagicKit

extension Color {
    init(_ rgb: Int, _ opacity: Double = 1) {
        self.init(.sRGB, red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255,
                  blue: Double(rgb & 255)/255, opacity: opacity)
    }
    static let ink = Color(0x193d35), pine = Color(0x245d49), paper = Color(0xfff7e4)
    static let muted = Color(0x54695e), sienna = Color(0xa64528)
}

private typealias Point = CGPoint
private func pt(_ x: Double, _ y: Double) -> Point { Point(x:x,y:y) }

private extension GraphicsContext {
    func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Color) {
        fill(Path(ellipseIn: CGRect(x:x-w/2, y:y-h/2, width:w, height:h)), with: .color(c))
    }
    func wash(_ x: Double,_ y: Double,_ w: Double,_ h: Double,_ c: Color) {
        fill(Path(CGRect(x:x,y:y,width:w,height:h)), with: .color(c))
    }
    func dab(_ a: Point, _ b: Point, _ width: Double, _ c: Color, bend: Double = 0) {
        var p = Path()
        p.move(to:a)
        p.addQuadCurve(to:b, control:pt((a.x+b.x)*0.5+bend,(a.y+b.y)*0.5))
        stroke(p,with:.color(c),style:StrokeStyle(lineWidth:width,lineCap:.round))
    }
    func paint(_ pts: [Point], _ c: Color) {
        var p = Path()
        p.addLines(pts)
        p.closeSubpath()
        fill(p,with:.color(c))
    }
}

private struct Scatter {
    var seed: UInt64 = 21987
    mutating func next(_ span: Double) -> Double {
        seed = seed &* 6364136223846793005 &+ 1
        return Double(seed >> 32) / 4294967296 * span
    }
}

// A fixed paper grain, shared by all frames of the window.
struct Grain: View {
    static let image: CGImage? = {
        var random = Scatter()
        let bytes: [UInt8] = (0..<(1024*480)).map { _ in UInt8(random.next(256)) }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width:1024,height:480,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:1024,
                       space:CGColorSpaceCreateDeviceGray(),bitmapInfo:[],provider:provider,
                       decode:nil,shouldInterpolate:false,intent:.defaultIntent)
    }()
    var body: some View {
        if let grain = Self.image {
            Image(decorative:grain,scale:2).resizable().blendMode(.overlay).opacity(0.23).allowsHitTesting(false)
        }
    }
}

struct WindowPainting: View {
    var body: some View {
        Canvas { g, s in
            g.scaleBy(x:s.width/488,y:s.height/222)
            var r = Scatter()
            g.fill(Path(CGRect(x:0,y:0,width:488,height:222)),
                   with:.linearGradient(Gradient(colors:[Color(0x81bfc5),Color(0xc7e2d5),Color(0xffebbc)]),
                                        startPoint:.zero,endPoint:pt(0,145)))
            g.oval(380,39,63,63,Color(0xfff2b6,0.26))
            g.oval(380,39,49,49,Color(0xffe594))
            g.oval(379,38,46,46,Color(0xffecad))
            for (x,y) in [(47.0,44.0),(147,71),(272,30),(436,65)] {
                for _ in 0..<34 {
                    let offset = r.next(1) - 0.5
                    g.oval(x+offset*99,y+r.next(10)+abs(offset)*17,r.next(53)+15,r.next(14)+4,Color(0xfffbe3,0.42))
                }
            }
            for (i,c) in [0x91bbb0,0x6fa298,0x8ca774,0x4d826a].enumerated() {
                for k in 0...244 {
                    let x = Double(k)*2
                    let y = 95+Double(i)*17 + 10*sin(x/47+Double(i)*3) + 5*cos(x/22) + r.next(3)
                    g.dab(pt(x,y),pt(x-7,177),6,Color(c),bend:4)
                    if i > 0 && k%4 == 0 {
                        let h = r.next(26)+10
                        g.oval(x,y-h*0.25,h*0.46,h,Color(c))
                    }
                }
            }
            for _ in 0..<240 {
                let x = r.next(488), y = 117+r.next(49)
                g.oval(x,y,r.next(13)+1,r.next(6)+1, Color(r.next(1)>0.5 ? 0xffea93 : 0x26584d,0.24))
            }
            for x in [1.0,163,325,487] {
                g.wash(x-8,0,16,166,Color(0x37665f,0.3))
                g.wash(x-6,0,12,166,Color(0xdfbc8c))
                g.wash(x-4,0,9,166,Color(0xffebbd))
                g.wash(x-3,0,2,166,Color(0xfff7db))
            }
            g.wash(0,154,488,11,Color(0xba8156))
            g.wash(0,155,488,7,Color(0xffebbe))
            g.wash(0,163,488,25,Color(0xf6cf96))
            g.wash(0,187,488,35,Color(0xd89b6a))
            g.wash(0,187,488,3,Color(0xffe9b7))
            g.wash(0,190,488,2,Color(0xb16c4c))
            for _ in 0..<180 {
                let x = r.next(488), y = 164+r.next(58)
                g.dab(pt(x,y),pt(x+r.next(70),y+r.next(2)),0.4+r.next(1.5),Color(0x954c36,0.13))
            }
            for side in [0.0,488] {
                var vine = g
                vine.translateBy(x:side,y:-10)
                if side > 0 { vine.scaleBy(x:-1,y:1) }
                for i in 0..<14 {
                    let y = Double(i)*7
                    let x = 9 + 5*sin(y/14)
                    vine.dab(pt(x,y),pt(x+2,y+8),2,Color(0x345e42))
                    vine.leaf(pt(x,y),pt(x+(i%2 == 0 ? -16 : 22-y*0.1),y+17),9,i%3)
                }
            }
        }
    }
}

private extension GraphicsContext {
    func leaf(_ a: Point,_ b: Point,_ w: Double,_ kind: Int) {
        let dx = b.x-a.x, dy = b.y-a.y
        let c = pt(a.x+dx*0.48,a.y+dy*0.48)
        let m = w/max(1,hypot(dx,dy))
        let p = pt(c.x-dy*m,c.y+dx*m), q = pt(c.x+dy*m*0.75,c.y-dx*m*0.75)
        var blade = Path()
        blade.move(to:a)
        blade.addQuadCurve(to:b,control:p)
        blade.addQuadCurve(to:a,control:q)
        fill(blade,with:.color(Color([0x164d40,0x276949,0x54813e][kind])))
        var light = Path()
        light.move(to:a)
        light.addQuadCurve(to:b,control:dy*dx > 0 ? p : q)
        light.addQuadCurve(to:a,control:c)
        fill(light,with:.color(Color([0x387856,0x62964a,0x91ab46][kind])))
        dab(a,pt(c.x+dx*0.3,c.y+dy*0.3),0.85,Color(0xf2db74,0.6))
        for i in 1...3 {
            let t = Double(i)/6
            let origin = pt(a.x+t*dx,a.y+t*dy)
            dab(origin,pt(origin.x+dx*0.16-dy*m*0.3,origin.y+dy*0.16+dx*m*0.3),0.6,Color(0xc6d978,0.42))
        }
    }
    func pot(_ kind: Int) {
        var r = Scatter()
        oval(8,42,92,10,Color(0x975a40,0.35))
        oval(2,42,57,8,Color(0x814431,0.6))
        let body = [pt(-30,2),pt(-23,41),pt(-16,44),pt(15,44),pt(24,41),pt(30,2)]
        paint(body,Color(0xa7432b))
        paint([pt(-29,4),pt(-23,40),pt(-10,43),pt(10,42),pt(16,6)],Color(0xce5c36))
        paint([pt(-28,6),pt(-22,38),pt(-14,40),pt(-15,11)],Color(0xed8049))
        oval(0,39,47,7,Color(0xb4492a,0.5))
        for i in -3...3 {
            let x = Double(i)*6.6, y = 26-abs(Double(i))*0.66
            if kind == 0 {
                paint([pt(x,y-2.7),pt(x+2.1,y),pt(x,y+2.6),pt(x-2.1,y)],Color(0xffda91))
            } else if kind == 1 {
                dab(pt(x-2,y+2),pt(x+1,y-2),2,Color(0xffcb83))
            } else {
                oval(x,y,3.6,3.6,Color(0xffda91))
            }
        }
        oval(0,10,59,12,Color(0x923c29))
        wash(-33,0,66,10,Color(0xd66841))
        oval(0,9,66,8,Color(0xda6a3c))
        wash(-32,0,11,9,Color(0xf8975a))
        wash(21,0,12,9,Color(0xba4e30))
        oval(0,0,67,11,Color(0xffa76f))
        oval(0,0,59,7,Color(0x583528))
        for _ in 0..<140 {
            let x = r.next(43)-21, y = 5+r.next(36)
            oval(x,y,0.6+r.next(2),1+r.next(1),Color(r.next(1)>0.5 ? 0xffc77f : 0x843127,0.3))
        }
    }
    func flower(at p: Point, radius: Double, kind: Int, opening: Double) {
        var g = self
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:radius/16,y:radius/16)
        let dark = Color([0xcb462a,0xe68519,0x7656aa][kind])
        let mid = Color([0xff6845,0xffb615,0x9c7acb][kind])
        let light = Color([0xffac78,0xffdd4a,0xd4a7dd][kind])
        let count = [9,13,6][kind]
        let wide = [10.0,7,14][kind]
        for i in 0..<count {
            var petal = g
            let t = Double(i)/Double(count)-0.5
            petal.rotate(by:.radians(t*(1.3+opening*4.98)))
            let h = 10+opening*4+sin(Double(i)*2.6)
            petal.oval(0,-h*0.68,wide,h,dark)
            petal.oval(-0.6,-h*0.77,wide*0.87,h*0.94,mid)
            petal.dab(pt(-1,-h*0.6),pt(-1.5,-h*1.11),1.7,light,bend:-1)
        }
        g.oval(0,0,12,11,Color(0x93421e))
        g.oval(-0.5,-1,10,9,Color(0xffce3d))
        for i in 0..<7 {
            g.oval(cos(Double(i)*2.4)*3,sin(Double(i)*2.4)*3-1,2,2,Color(0xfff7ad))
        }
    }
}

enum Breeze {
    static func tilt(_ seconds: Double, _ kind: Int) -> Double {
        let phase = Double(kind)*2
        return 1.65*sin(seconds*0.93+phase)+0.45*sin(seconds*1.9+phase)
    }
    static func opening(_ age: Double?) -> Double {
        guard let age, age >= 0, age < 6 else { return 1 }
        let t = min(1,age/2.2)
        return t*t*(3-2*t)
    }
}

private struct Crown: View, Equatable {
    let height: Double
    let kind: Int
    let phase: String
    let celebrating: Bool
    let opening: Double
    var body: some View {
        Canvas { g, size in
            g.scaleBy(x:size.width/150,y:size.height/180)
            g.translateBy(x:75,y:131)
            let bent = phase == "Drooping"
            let h = bent ? height*0.76 : height
            let tip = pt(bent ? 24 : -4,bent ? -h+10 : -h)
            let stem = Color(0x29563a)
            var curve = Path()
            curve.move(to:.zero)
            curve.addCurve(to:tip,control1:pt(-5,-h*0.45),control2:pt(bent ? 12 : 10,-h*(bent ? 1.46 : 0.65)))
            g.stroke(curve,with:.color(stem),style:StrokeStyle(lineWidth:4,lineCap:.round))
            let count = Int(h/18)+3
            for i in 0..<count {
                let t = Double(i)/Double(count)
                let sign = i%2 == 0 ? -1.0 : 1.0
                let joint = pt(bent ? 6*t*t : sin(t*4)*2,-h*(0.06+t*0.77))
                let length = (31 + h*0.23) * (0.96-t*0.39+0.14*sin(Double(i)*2))
                let delta = bent ? 10-t*9 : -11-t*17+8*cos(t*13)
                let end = pt(length*sign, joint.y+delta)
                g.dab(joint,pt(end.x*0.6,joint.y+delta*0.6),2.6,stem)
                g.leaf(joint,end,kind == 2 ? 15 : 20, (i+kind)%3)
                if i%3 != 2 {
                    g.leaf(pt(end.x*0.38,joint.y+delta*0.38),pt(end.x*0.78,joint.y+delta+(bent ? 13 : -12)),11,(i+1)%3)
                }
            }
            if phase == "Blooming" || celebrating {
                for side in [-1.0,1.0] {
                    let bud = pt(32*side,-h*(side < 0 ? 0.68 : 0.81))
                    g.dab(pt(0,-h*0.30),bud,2.7,stem,bend:side*5)
                    g.flower(at:bud,radius:side < 0 ? 9 : 11,kind:kind,opening:opening)
                }
                g.flower(at:tip,radius:16,kind:kind,opening:opening)
            } else {
                g.leaf(tip,pt(tip.x+(bent ? 18 : 13),tip.y+(bent ? 17 : -15)),14,2)
                g.leaf(tip,pt(tip.x-15,tip.y+(bent ? 19 : -8)),12,1)
            }
        }
    }
}

private struct ClayPot: View, Equatable {
    let kind: Int
    let weeds: Int
    var body: some View {
        Canvas { g, size in
            g.scaleBy(x:size.width/150,y:size.height/180)
            g.translateBy(x:75,y:131)
            g.pot(kind)
            for i in 0..<weeds {
                let sign = i%2 == 0 ? 1.0 : -1.0
                let x = (24-Double(i)*1.5)*sign
                let y = -14-Double(i%3)*7
                let straw = Color(i%2 == 0 ? 0x918622 : 0x786927)
                let end = pt(x+sign*(27+Double(i)*2),y)
                g.dab(pt(x,0),end,2.2,straw,bend:sign*6)
                for k in 0...4 {
                    g.oval(end.x-sign*Double(k)*1.7,end.y+Double(k)*1.2,3.2,6,Color(0xe4a12d))
                }
                g.paint([pt(x,-1),pt(end.x+sign*2,-7),pt(x+sign*18,-8)],Color(0x87802b))
                g.paint([pt(x,0),pt(x+sign*14,y-6),pt(x+sign*7,y+13)],straw)
            }
        }
    }
}

struct Specimen: View {
    let plant: Plant?
    let seconds: Double
    let age: Double?
    var seedling = false
    var now = Date()
    var body: some View {
        let kind = plant?.color ?? 0
        ZStack {
            ClayPot(kind:kind,weeds:plant?.weeds ?? 0).equatable()
            if let plant, !plant.history.isEmpty {
                Crown(height:plant.height,kind:kind,phase:plant.phase(now),
                      celebrating:(age ?? 7) < 6,opening:Breeze.opening(age)).equatable()
                    .rotationEffect(.degrees(Breeze.tilt(seconds,kind)),anchor:UnitPoint(x:0.5,y:131/180))
            } else if seedling {
                Canvas { g,size in
                    g.scaleBy(x:size.width/150,y:size.height/180)
                    g.translateBy(x:75,y:131)
                    g.dab(.zero,pt(0,-42),4,Color.pine,bend:-6)
                    g.leaf(pt(-2,-26),pt(-39,-52),24,1)
                    g.leaf(pt(-2,-35),pt(32,-66),25,2)
                }
                .rotationEffect(.degrees(Breeze.tilt(seconds,kind)),anchor:UnitPoint(x:0.5,y:131/180))
            }
        }
        .aspectRatio(150/180,contentMode:.fit)
    }
}
