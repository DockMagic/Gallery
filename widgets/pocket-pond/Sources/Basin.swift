import SwiftUI

// The drawing is 400 units across, centered at zero.
func centered(_ context: GraphicsContext, _ size: CGSize) -> GraphicsContext {
    var g = context
    let s = min(size.width,size.height)/400
    g.translateBy(x:size.width/2,y:size.height/2)
    g.scaleBy(x:s,y:s)
    return g
}
func circle(_ r: Double) -> Path {
    Path(ellipseIn:CGRect(x:-r,y:-r,width:2*r,height:2*r))
}
func arc(_ r: Double, _ a: Double, _ b: Double) -> Path {
    var p = Path()
    p.addArc(center:.zero,radius:r,startAngle:.radians(a),endAngle:.radians(b),clockwise:false)
    return p
}
struct Flecks {
    var state: UInt64 = 52
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1
        return Double(state >> 32)/4294967296
    }
}

struct Paper: View {
    static let fiber: CGImage? = {
        var f = Flecks()
        let bytes = (0..<(840*1100)).map { _ in UInt8(f.next()*255) }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width:840,height:1100,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:840,
                       space:CGColorSpaceCreateDeviceGray(), bitmapInfo:CGBitmapInfo(rawValue:0),
                       provider:provider,decode:nil,shouldInterpolate:false,intent:.defaultIntent)
    }()
    var body: some View {
        if let grain = Paper.fiber {
            Image(decorative:grain,scale:2).resizable().interpolation(.none)
                .blendMode(.overlay).opacity(0.19).allowsHitTesting(false)
        }
    }
}

struct Waves: View {
    var body: some View {
        Canvas { g, size in
            for row in 0..<8 {
                let y = 29+Double(row)*16
                for col in -1..<9 {
                    var fan = g
                    fan.translateBy(x:Double(col)*56+Double(row%2)*28,y:y)
                    fan.paint(circle(28),ink(0xf7efda))
                    for r in [8.0,13,18,23,28] {
                        fan.line(arc(r,.pi,2 * .pi),ink(0x759795,0.35),1.4)
                    }
                }
            }
        }.mask(LinearGradient(colors:[.clear,.black,.black,.clear],startPoint:.top,endPoint:.bottom))
    }
}

struct Basin: View {
    var detail: Bool
    var body: some View {
        Canvas { ctx, size in
            let g = centered(ctx,size)
            var rng = Flecks()
            var foot = g
            foot.translateBy(x:0,y:4)
            foot.disc(.zero,195,outline)
            g.disc(.zero,195,ink(0xe3d6ae))
            let stones = [0xbbb49b,0xd8cdb0,0xb9b6a4,0xccc2a4,0xaaa998,0xddd2b4]
            var a = -0.31
            for j in 0..<14 {
                let b = j == 13 ? 2*Double.pi-0.31 : a + 0.39+0.105*rng.next()
                var slab = arc(194,a,b)
                slab.addArc(center:.zero,radius:175,startAngle:.radians(b),endAngle:.radians(a),clockwise:true)
                slab.closeSubpath()
                g.paint(slab,ink(stones[j%6]),edge:outline,width:detail ? 1.7 : 3.5)
                if detail {
                    g.line(arc(191,a+0.018,b-0.018),ivory.opacity(0.8),2.3)
                    g.line(arc(177,a+0.009,b-0.009),outline.opacity(0.27),3.5)
                    for _ in 0...20 {
                        let x = a+(b-a)*rng.next()
                        g.line(arc(179+rng.next()*10,x,x+0.004+0.025*rng.next()),
                               rng.next()>0.45 ? outline.opacity(0.26) : ivory.opacity(0.9),0.7+rng.next()*1.7)
                    }
                    if j%3 != 1 {
                        var crack = Path()
                        crack.move(to:.unit(a+0.03)*194)
                        crack.addLine(to:.unit(a+0.05)*189)
                        crack.addLine(to:.unit(a+0.08)*188)
                        crack.addLine(to:.unit(a+0.09)*184)
                        g.line(crack,outline.opacity(0.6),1.25)
                    }
                }
                a = b
            }
            g.line(circle(194),outline,detail ? 2.6 : 5)
            g.disc(.zero,176,ink(0x122f40))
            var water = g
            water.translateBy(x:0,y:3)
            water.fill(circle(171),with:.linearGradient(Gradient(colors:[ink(0x133954),ink(0x146678),ink(0x38958f)]),
                                                        startPoint:CGPoint(x:0,y:-170),endPoint:CGPoint(x:-40,y:170)))
            if detail {
                water.clip(to:circle(171))
                for j in 0..<28 {
                    var p = Path()
                    let y = Double(j)*14-190
                    p.move(to:CGPoint(x:-180,y:y))
                    for k in 0...6 {
                        let x = -180+Double(k)*60
                        p.addQuadCurve(to:CGPoint(x:x+60,y:y),control:CGPoint(x:x+25,y:y+24*rng.next()-12))
                    }
                    water.line(p,j%3==0 ? outline.opacity(0.1) : ink(0x70e1cf,0.069),1+rng.next()*9)
                }
                for _ in 0..<96 {
                    let v = CGPoint.unit(6.28*rng.next())*(65+105*rng.next())
                    var stroke = Path()
                    stroke.move(to:v)
                    stroke.addLine(to:v+CGPoint(x:rng.next()*15,y:-0.5))
                    water.line(stroke,ink(0xc6f9de,0.12+rng.next()*0.26),0.6+rng.next())
                }
                for i in 0...15 {
                    let s = rng.next()*6.28
                    water.line(arc(145+Double(i%6)*4,s,s+0.1+rng.next()*0.38),ink(0x82d6c8,0.52),1.6)
                }
            }
        }
    }
}

func pad(_ ctx: GraphicsContext, _ center: CGPoint, _ radius: Double, _ angle: Double,
         _ color: Int, _ detail: Bool, _ bloom: Bool = false) {
    var g = ctx
    g.translateBy(x:center.x,y:center.y)
    g.rotate(by:.radians(angle))
    var leaf = arc(radius,0.23,6.07)
    leaf.addLine(to:CGPoint(x:radius*0.07,y:0))
    leaf.closeSubpath()
    if detail {
        var shadow = g
        shadow.translateBy(x:1,y:5)
        shadow.paint(leaf,ink(0x052435,0.54))
    }
    g.paint(leaf,ink(color),edge:outline,width:detail ? 1.7 : 4)
    if !detail { return }
    g.line(arc(radius-2,1.2,4.4),ink(0xe8ed9f,0.62),1.5)
    for j in 1...8 {
        let a = Double(j)*0.70
        var vein = Path()
        vein.move(to:.zero)
        vein.addQuadCurve(to:.unit(a)*radius*0.81,control:.unit(a+0.22)*radius*0.55)
        g.line(vein,ink(0x164c45,0.56),1)
    }
    g.disc(CGPoint(x:0,y:radius*0.55),2.2,ink(0xe5ffd4,0.85))
    if bloom {
        g.translateBy(x:-7,y:-4)
        for j in 0...13 {
            let r = j<8 ? 20.0 : 13.0
            var petal = Path()
            petal.move(to: .zero)
            petal.addQuadCurve(to:CGPoint(x:r,y:0),control:CGPoint(x:r*0.51,y:-10))
            petal.addQuadCurve(to:.zero,control:CGPoint(x:r*0.51,y:10))
            g.paint(petal,j<8 ? ink(0xffada4) : ink(0xffe2ca),edge:ink(0x853d46),width:1)
            g.rotate(by:.degrees(j<8 ? 45 : 60))
        }
        g.disc(.zero,5,yolk)
        g.disc(.zero,2,ink(0xb84925))
    }
}

func rings(_ ctx: GraphicsContext, _ center: CGPoint, _ elapsed: Double, _ size: Double = 1, width: Double = 1.75) {
    guard elapsed >= 0 && elapsed < 2.5 else { return }
    var g = ctx
    g.translateBy(x:center.x,y:center.y)
    for j in 0...2 {
        let u = (elapsed-0.26*Double(j))/1.98
        if u<0 || u>=1 { continue }
        let r = (5+60*u)*size
        g.line(circle(r),ink(0xb1f5e5,(1-u)*0.85),width)
        g.line(arc(r+1.8,0.4+u,1.57+u),ivory.opacity(1-u),1.6)
    }
}

func flowerFall(_ g: GraphicsContext, _ t: Double, _ detail: Bool) {
    let cycle = floor(t/16)
    let seconds = t-cycle*16
    guard seconds < 10 else { return }
    let air = min(1,seconds/2.8)
    let drift = max(0,seconds-2.8)
    let end = CGPoint(x:67*sin(2.4*cycle),y:30+52*cos(1.8*cycle))
    let pos = end + CGPoint(x:23*sin(air*3*Double.pi)+drift*3,y:(air-1)*162+drift*1.6)
    rings(g,end,seconds-2.8,0.72)
    var p = g
    p.opacity = min(1,10-seconds,seconds*2)
    p.translateBy(x:pos.x,y:pos.y)
    p.rotate(by:.radians(8*air+0.27*drift))
    p.scaleBy(x:detail ? 1 : 2,y:detail ? 1 : 2)
    var shape = Path()
    shape.move(to:CGPoint(x:-9,y:0))
    shape.addQuadCurve(to:CGPoint(x:7,y:-3),control:CGPoint(x:4,y:-11))
    shape.addLine(to:CGPoint(x:5,y:0))
    shape.addLine(to:CGPoint(x:8,y:1))
    shape.addQuadCurve(to:CGPoint(x:-9,y:0),control:CGPoint(x:5,y:9))
    p.paint(shape,ink(0xffb9ad),edge:ink(0x883751),width:0.9)
}

struct Surface: View {
    let pair: [Koi]
    let growth: Double
    let drops: [Drop]
    let time: Double
    var detail = true
    var wake: Double = 10
    var wakePoint: CGPoint = .zero

    var body: some View {
        Canvas { ctx, size in
            let t = time
            var g = centered(ctx,size)
            g.clip(to:circle(172))
            if detail {
                for i in 0...2 {
                    let angle = 1.9*Double(i)+0.38
                    let u = (t+Double(i)*3.73).truncatingRemainder(dividingBy:12)
                    var ripple = g
                    ripple.opacity = 0.38
                    rings(ripple,.unit(angle)*133,u,0.6)
                }
            }
            for i in 0...1 {
                let pose = drops.last?.pose(i,t) ?? Pose.glide(i,t)
                let age = t - (drops.last?.time ?? -10)
                let pulse = min(1,max(0,age),max(0,5-age))
                let beat = t*3.1+Double(i)*2.8+pulse*sin(age*3)*0.68
                let size = (i==0 ? 1.0 : 0.91)*growth*(detail ? 1 : 1.32)
                FishPrint(pose:pose,pattern:pair[i].pattern,beat:beat,scale:size,detail:detail).draw(g)
            }
            let wind = 5*sin(t*0.37)
            let sway = 3*cos(t*0.44)
            if detail {
                pad(g,CGPoint(x:57+wind,y:-132),22,1.1+sway/10,0x5b9967,true)
                pad(g,CGPoint(x:125+wind,y:-69),18,2.9+wind/15,0x91b865,true)
                pad(g,CGPoint(x:-61+sway,y:132+wind),19,-1.7+sway/10,0x699859,true)
            }
            pad(g,CGPoint(x:96+wind,y:-99+sway),detail ? 33 : 28,2.18+wind/20,0x83ac60,detail,true)
            pad(g,CGPoint(x:-102+sway,y:93+wind),27,-0.54+sway/12,0xb1c964,detail)
            flowerFall(g,t,detail)
            for drop in drops {
                let age = t-drop.time
                if age<0 || age>4 { continue }
                rings(g,drop.point,age,width:max(2,270/min(size.width,size.height)))
                let food = drop.point.limited(159)
                for j in 0...5 {
                    let eaten = drop.arrivals[j%2]+Double(j)*0.053
                    if age >= eaten { continue }
                    let v = food + CGPoint.unit(Double(j)*2.4)*(Double(j)*1.9*ease(age/0.48))
                    let r = 3.9*min(1,(eaten-age)*5)
                    g.disc(v,r+0.9,outline)
                    g.disc(v,r,ink(0xffb643))
                    g.disc(v+CGPoint(x:-1,y:-1),r*0.46,ivory)
                }
                for a in drop.arrivals { rings(g,food,age-a,0.41) }
            }
            rings(g,wakePoint,wake,1.6,width:max(2,300/min(size.width,size.height)))
        }
    }
}
