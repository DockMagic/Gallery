import SwiftUI

struct Aperture {
    let lift: CGFloat
    let spread: CGFloat
    let push: CGFloat
    let swell: CGFloat

    init(_ phase: CGFloat, _ pressure: CGFloat) {
        push = pressure
        lift = max(0, min(1, phase / 0.87) - pressure * 0.42)
        spread = max(0, min(1, phase * 1.12 - 0.12))
        swell = max(0, phase - pressure * 0.45)
    }

    func travel(_ length: CGFloat) -> CGFloat {
        lift * min(length * 0.41, 9 + max(0, length - 23) * 0.25)
    }
    // A tip slides back along the rib as its outer lobe turns about a hinge.
    // Local x follows the seam and local y points into the membrane.
    var angle: CGFloat { -.pi * 42 / 180 * lift }

    func swing(length: CGFloat, inset: CGFloat, scale: CGFloat) -> CGPoint {
        guard lift > 0 else { return point(length,inset) }
        let radius = min(7*scale, length*0.30)
        let dx = radius*0.8, dy = -radius*0.6
        let fullAngle = CGFloat.pi*42/180
        let rotationTravel = dx*(1-cos(fullAngle))-dy*sin(fullAngle)
        let hinge = point(length-dx-travel(length)+rotationTravel*lift, inset-dy)
        return point(hinge.x+dx*cos(angle)-dy*sin(angle),
                     inset + (hinge.y+dx*sin(angle)+dy*cos(angle)-inset) * min(1,inset/3.95))
    }
}

struct Chamber: View, Animatable {
    let side: Bool
    let index: Int
    let throat: CGFloat
    var phase: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(phase,pressure) }
        set { phase = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, size in
            let w = size.width / 2, h = size.height / 2 - 6
            g.translateBy(x: 0, y: 6)
            guard min(w,h) > 3 else { return }
            let motion = Aperture(phase,pressure)
            let scale = min(1.6, min(w,h) / 23)
            let long = !side && w > 1.45 * h
            let x = side ? min(4.3, 3.8 * scale) : (long ? 1.65 : 1.05) * scale
            let y = long ? 8.4 * scale : (side && throat == 0 ? min(4.9, 4.2 * scale) : 1.4 * scale)
            let rx = long ? min(13 * scale, w) : (side ? w*0.78 : w)
            let ry = side ? min(h*0.72, 21*scale) : h
            let face = membrane(w,h,x,y,rx,ry,motion.swell)
            let center = point(w,h)
            let resting = wash([0x071624,0x112d39,0x0d2531,0x17192e], point(w,0),point(w,2*h))

            if side {
                // A continuous underfold ties the opposing tips into the side of the hull.
                for sign in [CGFloat(1), -1] {
                    var skin = g
                    skin.translateBy(x: w, y: 0)
                    skin.scaleBy(x: sign, y: 1)
                    skin.translateBy(x: -w, y: 0)
                    let sole = Path(ellipseIn: CGRect(x: -5, y: 3, width: 12, height: 2*h - 6))
                    skin.fill(sole, with: wash([0x153c48,0x427e7c,0x174053,0x0d1a30], point(0,h), point(5,h)))
                }
            }
            g.fill(face, with: resting)
            g.stroke(face,with: .color(nacre(0x030e1c)),lineWidth: 1.25)
            if phase > 0 {
                // Light diffuses through the face, with no luminous perimeter stroke.
                var light = g
                light.opacity = min(1,phase*1.65) * (1-motion.push*0.22)
                let colors = Gradient(stops: [
                    .init(color:nacre(0x20baab), location:0),
                    .init(color:nacre(0x106869), location:0.105),
                    .init(color:nacre(0x0e3848), location:0.48),
                    .init(color:nacre(0x135865), location:0.86),
                    .init(color:nacre(0x23b5a3), location:1)
                ])
                light.fill(face,with:.linearGradient(colors,startPoint:point(w,y-1.1),
                                                      endPoint:point(w,2*h-y+1.1)))
                for edge in [CGFloat(0),2*w] {
                    let tint = Gradient(colors:[nacre(0x20d3bd).opacity(0.33),.clear])
                    light.fill(face,with:.radialGradient(tint,center:point(edge,h),startRadius:0,endRadius:0.91*h))
                }
            }
            var ribs = g
            ribs.translateBy(x: center.x,y: center.y)
            for i in 0..<4 {
                var q = ribs
                q.scaleBy(x: i == 0 || i == 3 ? 1 : -1,y: i < 2 ? 1 : -1)
                q.translateBy(x: -w,y: -h)
                let v = CGFloat((index * 13 + i * 7) % 11) / 10
                let light = i < 2
                corner(&q,w,h,x,y,scale,long,light,v,motion)
            }
            if throat > 0 {
                // The smallest gauges need a quiet arc even where two chambers meet.
                let r = throat + 0.65 * motion.lift
                let lens = Path(ellipseIn: CGRect(x:w-r,y:h-r,width:2*r,height:2*r))
                g.fill(lens, with: resting)
                if phase > 0 {
                    g.opacity = phase
                    g.fill(lens, with: .radialGradient(Gradient(colors: [nacre(0x0c3541),nacre(0x125059),nacre(0x187776)]),
                                                       center:center,startRadius:r*0.49,endRadius:r))
                }
            }
        }
    }

    func membrane(_ w: CGFloat, _ h: CGFloat, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ swell: CGFloat) -> Path {
        let dx = max(0.45, x - (w-x) * min(0.04, x/w * 0.5) * swell)
        let dy = max(0.45, y - (h-y) * 0.04 * swell)
        let ax = (rx - dx) * 0.56, ay = (ry - dy) * 0.56
        var p = Path()
        p.move(to: point(dx,ry))
        p.addCurve(to: point(rx,dy),control1: point(dx,ry-ay),control2: point(rx-ax,dy))
        p.addLine(to: point(2*w-rx,dy))
        p.addCurve(to: point(2*w-dx,ry),control1: point(2*w-rx+ax,dy),control2: point(2*w-dx,ry-ay))
        p.addLine(to: point(2*w-dx,2*h-ry))
        p.addCurve(to: point(2*w-rx,2*h-dy),control1: point(2*w-dx,2*h-ry+ay),control2: point(2*w-rx+ax,2*h-dy))
        p.addLine(to: point(rx,2*h-dy))
        p.addCurve(to: point(dx,2*h-ry),control1: point(rx-ax,2*h-dy),control2: point(dx,2*h-ry+ay))
        p.closeSubpath()
        return p
    }

    func corner(_ g: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat,
                _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ long: Bool,
                _ lit: Bool, _ v: CGFloat, _ m: Aperture) {
        let crown = m.swing(length:w,inset:long ? 1.35*s + 0.42*y : max(1.4*s,y),scale:s)
        let joint = m.swing(length:h,inset:side ? x : max(1.1*s,x),scale:s)
        let tip = crown.x
        let end = joint.x
        let depth = y - 1.8 * m.lift * s
        let nacreTop = [0x193849,0x62ada3,0xafddc4,0x43a9a0,0x1a686e,0x20384e,0x815779]
        let nacreBase = [0x19263d,0x378784,0x86c5b5,0x347b80,0x625079,0xae8198,0x2d294d]
        let palette = lit ? nacreTop : nacreBase
        func ridge(_ path: Path, _ a: CGPoint, _ b: CGPoint, _ colors: [Int]) {
            g.stroke(path,with: .color(nacre(0x051725)),style: StrokeStyle(lineWidth: 1.8*s,lineJoin: .round))
            g.fill(path,with: wash(colors,a,b))
            if m.lift > 0 {
                g.fill(path,with:.color(nacre(0x042435).opacity(0.36*m.lift)))
            }
        }
        if long {
            // Overlapping plates lean out from the joint. Each plate turns with the iris.
            let count = max(1,Int((w + 6*s) / (30*s)))
            let turn = (9 + v*5)*s
            for n in (0..<count).reversed() {
                let u = CGFloat(n) / CGFloat(count)
                let f = CGFloat(n+1) / CGFloat(count)
                let offset = n == 0 ? 0 : s * (v - 0.5) * (n % 2 == 0 ? 9 : -9)
                let root = tip*u + offset
                let reach = min(tip,tip*f + turn)
                let a = point(root,depth + (n == 0 ? 6*s : 0))
                let b = n == count-1 ? crown : point(reach,1.35*s)
                var sweep = Path()
                sweep.move(to: a)
                sweep.addCurve(to: b,control1: point(root+turn*1.55,depth*0.72),control2: point(root+turn*0.66,-2*s))
                sweep.addCurve(to: a,control1: point(reach-(12-6*m.lift)*s,depth+(3+2.0*m.lift)*s),control2: point(root+turn*0.72,depth-2*s))
                ridge(sweep,point(root,0.6*s),point(root+1.35*s,depth+3*s),palette)
            }
        } else {
            let reach = min(h*0.8,(14 + 4*v)*s)
            var crest = Path()
            crest.move(to: point(0,reach))
            let a = crown
            crest.addCurve(to: a,control1: point(1*s,1*s),control2: point(tip*0.51,(-1.5+3.4*m.lift)*s))
            crest.addCurve(to: point(0,reach),control1: point(tip*(0.43+0.26*m.lift),4*s+max(0,depth)),control2: point(7*s,reach*0.59))
            ridge(crest,point(9*s,0),point(11*s,9*s),palette)
        }
        let rootX = min(w * 0.88, (14 + 5*v)*s)
        let endX = joint.y
        let a = point(endX,end)
        let b = point(rootX, (side ? 0.8 : 2.4)*s)
        var hook = Path()
        hook.move(to: a)
        hook.addCurve(to: b,control1: point(-2.2*s,end*0.31),control2: point(0,1*s))
        hook.addCurve(to: a,control1: point(rootX*0.50,9*s),control2: point(endX+(0.6+2.0*m.lift)*s,end*(0.54+0.16*m.lift)))
        let pearl = [0x162538,0x326975,0xa0d8c8,0x6daea6,0x876388,0x392945,0x132b3c]
        ridge(hook,point(1*s,3*s),point(7.3*s,10*s),pearl)
        if side {
            var flare = Path()
            let e = point(2.1+0.3*m.lift, end)
            let f = point((8.6+v*2)*s,(6.7-1.8*m.lift)*s)
            flare.move(to: e)
            flare.addCurve(to: f,control1: point(0,end*0.57),control2: point(1*s,9*s))
            flare.addQuadCurve(to: e,control: point(endX+(0.7+1.1*m.lift)*s,end*0.60))
            ridge(flare,point(0,12*s),point(7*s,13.5*s),palette)
        }
        if m.spread > 0 {
            let veins = Vein.network(w:w,h:h,scale:s,wide:long,side:side,
                                     compact:throat > 0,variation:v,motion:m)
            Vein.illuminate(&g,veins,motion:m)
        }
    }
}
