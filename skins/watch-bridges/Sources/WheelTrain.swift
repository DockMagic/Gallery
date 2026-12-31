import SwiftUI

// The two rows meet the same end wheels. An even number of pinions
// makes the reflected path arrive in the same tooth phase at the far end.
struct Train {
    let wheels: [Wheel]
    let links: [(Int,Int)]
    let horizontal: Bool
    let shaftPairs: [(Int,Int)]

    init(_ fit: Fit, phase: CGFloat) {
        let across = fit.w >= fit.h
        horizontal = across
        let length = max(fit.w,fit.h)
        let breadth = min(fit.w,fit.h)
        let mid = breadth/2
        func center(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
            across ? pt(u,v) : pt(v,u)
        }
        let start = phase * .pi/9
        let ratio = length/breadth
        if ratio < 1.16 {
            // Let the tips pass behind the case lip. Even the shortest
            // opening then shows the inner bevel of the gear ring.
            let r = length/2-1.1
            wheels = [Wheel(center:center(length/2,mid), count:18, module:r/9, angle:start)]
            shaftPairs = []
            links = []
            return
        }
        if ratio < 1.80 {
            // A short bridge has room for two stacked wheels. Their
            // smaller coaxial pinions meet halfway between the arbors.
            let r = mid-0.8
            let a = center(mid-0.5,mid)
            let b = center(length-mid+0.5,mid)
            let spacing = length-breadth+1
            let module = spacing/8
            let first = Wheel(center:a,count:8,module:module,angle:start)
            let second = first.mate(at:b,count:8)
            wheels = [first,second,
                      Wheel(center:a,count:18,module:r/9,angle:first.angle),
                      Wheel(center:b,count:18,module:r/9,angle:second.angle)]
            shaftPairs = [(0,2),(1,3)]
            links = [(0,1)]
            return
        }
        shaftPairs = []
        if ratio < 2.26 {
            let module = length/37
            let r = 9*module
            let first = Wheel(center:center(length/2-r,mid),count:18,module:module,angle:start)
            wheels = [first,first.mate(at:center(length/2+r,mid),count:18)]
            links = [(0,1)]
            return
        }

        let inset = mid-0.5
        let span = length-2*inset
        let rail = min(6.6,breadth*0.085)
        let rise = mid-rail
        let layout = Self.layout(span:span,rise:rise,breadth:breadth)
        let first = Wheel(center:center(inset,mid),count:layout.large,
                          module:layout.module,angle:phase*2 * .pi/CGFloat(layout.large))
        var all = [first]
        var mesh = [(Int,Int)]()
        let step = CGFloat(layout.small)*layout.module
        for y in [rail,breadth-rail] {
            var prior = 0
            for k in 0..<layout.number {
                let u = length/2 + (CGFloat(k) - CGFloat(layout.number-1)/2)*step
                let next = all[prior].mate(at:center(u,y),count:layout.small)
                mesh.append((prior,all.count))
                all.append(next)
                prior = all.count-1
            }
            if y == rail {
                mesh.append((prior,all.count))
                all.append(all[prior].mate(at:center(length-inset,mid),count:layout.large))
            } else {
                mesh.append((prior,layout.number+1))
            }
        }
        wheels = all
        links = mesh
    }

    struct Layout {
        let number, large, small: Int
        let module: CGFloat
    }

    // Solve for one pitch across the entire train. The end links run
    // diagonally and the remaining links are one pinion diameter apart.
    static func layout(span: CGFloat,rise: CGFloat,breadth: CGFloat) -> Layout {
        var best = Layout(number:2,large:18,small:8,module:breadth/18)
        var error = CGFloat.infinity
        let limit = max(2,Int(span/breadth*3))
        for n in stride(from:2,through:limit,by:2) {
            for big in 16...18 {
                for small in 7...12 {
                    let arm = CGFloat(big+small)/2
                    let run = CGFloat((n-1)*small)
                    // span = run*m + 2*sqrt((arm*m)^2 - rise^2)
                    guard span > run*rise/arm else { continue }
                    let c = span*span+4*rise*rise
                    let root = sqrt(max(0,4*arm*arm*c-4*run*run*rise*rise))
                    let m = c/(span*run+root)
                    let d = CGFloat(big)*m
                    let idler = CGFloat(small)*m
                    let score = abs(d-breadth+1.8) + abs(idler-breadth*0.48)*0.14
                              + CGFloat(18-big)*0.19
                    if score < error && idler+1.3*m < rise*2 {
                        error = score
                        best = Layout(number:n,large:big,small:small,module:m)
                    }
                }
            }
        }
        return best
    }
}

struct Wheel {
    let center: CGPoint
    let count: Int
    let module: CGFloat
    let angle: CGFloat
    var pitch: CGFloat { 2 * .pi / CGFloat(count) }
    var radius: CGFloat { CGFloat(count)*module/2 }
    var tip: CGFloat { radius + 0.56*module }
    var root: CGFloat { radius - 0.67*module }
    var inner: CGFloat { root - 0.69*module }

    func mate(at p: CGPoint,count teeth: Int) -> Wheel {
        let axis = atan2(p.y-center.y,p.x-center.x)
        let incoming = (axis-angle)/pitch
        let turn = axis + .pi + (incoming-0.5)*2 * .pi/CGFloat(teeth)
        return Wheel(center:p,count:teeth,module:module,angle:turn)
    }

    // Trapezoidal teeth, a small chamfer at the tips and a flat land
    // at the bottom of each space. Coordinates are local to the shaft.
    func profile() -> Path {
        var path = Path()
        let r = radius, high = tip, low = root, step = pitch
        for i in 0..<count {
            func point(_ f: CGFloat,_ radial: CGFloat) -> CGPoint {
                let a = (CGFloat(i)+f)*step
                return pt(cos(a)*radial,sin(a)*radial)
            }
            if i == 0 { path.move(to:point(-0.5,low)) }
            path.addLine(to:point(-0.32,low))
            path.addLine(to:point(-0.233,r))
            path.addLine(to:point(-0.183,high-module*0.075))
            path.addLine(to:point(-0.155,high))
            path.addLine(to:point(0.155,high))
            path.addLine(to:point(0.183,high-module*0.075))
            path.addLine(to:point(0.233,r))
            path.addLine(to:point(0.32,low))
            path.addLine(to:point(0.5,low))
        }
        path.closeSubpath()
        path.addEllipse(in:CGRect(x:-inner,y:-inner,width:inner*2,height:inner*2))
        return path
    }

    func spider() -> Path {
        let arms = count >= 16 ? 6 : 5
        var p = Path()
        for i in 0..<arms {
            let a = CGFloat(i)*2 * .pi/CGFloat(arms)
            let c = cos(a), s = sin(a)
            func local(_ u: CGFloat,_ v: CGFloat) -> CGPoint { pt(c*u-s*v,s*u+c*v) }
            let neck = 0.56*module
            let elbow = min(inner*0.32,module)
            p.move(to:local(0,-neck))
            p.addLine(to:local(inner-elbow,-neck))
            p.addQuadCurve(to:local(inner,-neck-elbow),control:local(inner,-neck))
            p.addLine(to:local(inner,neck+elbow))
            p.addQuadCurve(to:local(inner-elbow,neck),control:local(inner,neck))
            p.addLine(to:local(0,neck))
            p.closeSubpath()
        }
        return p
    }
}

struct Gearwork {
    struct Part {
        let wheel: Wheel
        let rim, arms: Path
        let direction: CGFloat
        func turn(at phase: CGFloat) -> CGFloat {
            wheel.angle + direction*phase*wheel.pitch
        }
    }
    let parts: [Part]
    init(_ fit: Fit) {
        let train = Train(fit,phase:0)
        var signs = [CGFloat](repeating:1,count:train.wheels.count)
        for (a,b) in train.links { signs[b] = -signs[a] }
        for (pinion,face) in train.shaftPairs {
            signs[face] = signs[pinion]
            signs[pinion] *= train.wheels[face].pitch/train.wheels[pinion].pitch
        }
        parts = train.wheels.enumerated().map { index,wheel in
            Part(wheel:wheel,rim:wheel.profile(),arms:wheel.spider(),direction:signs[index])
        }
    }

    func draw(_ g: inout GraphicsContext, phase: CGFloat) {
        for part in parts {
            let wheel = part.wheel
            let r = wheel.radius
            let turn = part.turn(at:phase)
            let main = wheel.count >= 16
            let light = (main || part.direction > 0) ? [0xd6881e,0xffec8e,0xf8c549,0xb3670e,0xffda5a,0xfff5ae,0xe49927,0xd6881e]
                             : [0x924609,0xe59c27,0xffcc58,0xb05b0d,0xdf8624,0xffcc63,0xb65c0e,0x924609]
            let gold = turned(light,0,0,-turn)
            var face = g
            face.translateBy(x:wheel.center.x,y:wheel.center.y)
            var floor = face
            floor.translateBy(x:0.24,y:1.12)
            floor.rotate(by:.radians(turn))
            floor.fill(part.rim,with:.color(ink(0x673509)),style:FillStyle(eoFill:true))
            floor.fill(part.arms,with:.color(ink(0x693709)))
            floor.stroke(part.rim,with:.color(ink(0x2d1909)),lineWidth:0.7)
            face.rotate(by:.radians(turn))
            face.fill(part.arms,with:gold)
            face.stroke(part.arms,with:.color(ink(0xffeda0)),lineWidth:0.43)
            face.fill(part.rim,with:gold,style:FillStyle(eoFill:true))
            let gloss = linear([0xfff9bd,0xffe984,0xa4560b],pt(-r*sin(turn),-r*cos(turn)),pt(r*sin(turn),r*cos(turn)))
            // Leave a contrasting edge where the pinions touch.
            face.stroke(part.rim,with:.color(ink(0x4a270b)),lineWidth:1.08)
            var edge = face
            edge.clip(to:part.rim,style:FillStyle(eoFill:true))
            edge.stroke(part.rim,with:gloss,lineWidth:1.55)
            face.stroke(disc(0,0,wheel.inner+0.65),with:.color(ink(0x9b5309).opacity(0.74)),lineWidth:0.64)
            let hub = wheel.module*(main ? 1.6 : 1.15)
            face.fill(disc(0,0,hub),with:gold)
            face.stroke(disc(0,0,hub),with:gloss,lineWidth:0.7)
            face.fill(disc(0,0,hub*0.57),with:.color(ink(0x482b14)))
            face.fill(disc(0,0,hub*0.40),with:turned(nickel,0,0,turn))
        }
    }
}
