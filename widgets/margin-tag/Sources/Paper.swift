import SwiftUI

// The cord is stationary. Only the paper rotates around the punched hole.
struct Hanging: ViewModifier {
    let pivot: CGPoint
    let figures: [Double]
    var amplitude: Double
    var tilt: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var pulse = false
    @State private var last: [Double]?
    func body(content: Content) -> some View {
        content
            .offset(x:-pivot.x,y:-pivot.y)
            .keyframeAnimator(initialValue:0.0,trigger:pulse) { view, angle in
                view.rotationEffect(.degrees(reduced ? 0 : tilt + angle*amplitude),anchor:.topLeading)
            } keyframes: { _ in
                CubicKeyframe(1.0,duration:0.14,endVelocity:0)
                CubicKeyframe(-0.48,duration:0.23,endVelocity:0)
                CubicKeyframe(0.16,duration:0.18,endVelocity:0)
                CubicKeyframe(0.0,duration:0.16,endVelocity:0)
            }
            .offset(x:pivot.x,y:pivot.y)
            .task(id:figures) {
                guard !reduced, last != nil, !figures.isEmpty else { last = figures; return }
                guard last != figures else { return }
                do { try await Task.sleep(for:.milliseconds(120)) } catch { return }
                last = figures
                pulse.toggle()
            }
    }
}
extension Quote {
    var figures:[Double] { [cost,price,fees,tax] }
}
struct Tear:Shape {
    func path(in r:CGRect)->Path {
        var p = Path()
        p.move(to:CGPoint(x:0,y:r.midY))
        p.addLine(to:CGPoint(x:r.width,y:r.midY))
        return p
    }
}
struct Fiber:View {
    var depth:CGFloat
    var across = false
    var stub:CGFloat = 0
    var body:some View {
        Canvas { ctx,s in
            let w = s.width, h = s.height
            let span = across ? h:w
            let neck = min(span*0.16,depth*0.44)
            func pt(_ along:CGFloat,_ cross:CGFloat)->CGPoint {
                across ? CGPoint(x:along,y:cross):CGPoint(x:cross,y:along)
            }
            var shape = Path()
            shape.addLines([pt(depth,0),pt(0,span/2-neck),pt(0,span/2+neck),pt(depth,span),CGPoint(x:w,y:h),pt(across ? w:h,0)])
            shape.closeSubpath()
            ctx.clip(to:shape)
            ctx.fill(shape,with:.linearGradient(Gradient(colors:[Color(red:0.91,green:0.75,blue:0.51),paper,Color(red:0.985,green:0.905,blue:0.75)]),startPoint:.zero,endPoint:CGPoint(x:w*0.75,y:h)))
            var seed:UInt64 = 41
            func noise()->CGFloat {
                seed = seed &* 1664525 &+ 1013904223
                return CGFloat((seed >> 12) & 65535)/65536
            }
            var fibers = Path()
            for _ in 0..<min(9000,Int(w*h*0.24)) {
                let a = CGPoint(x:noise()*w,y:noise()*h)
                fibers.move(to:a)
                fibers.addLine(to:CGPoint(x:a.x+noise()*1.8,y:a.y+noise()-0.5))
            }
            ctx.stroke(fibers,with:.color(Color.brown.opacity(0.15)),lineWidth:0.55)
            ctx.stroke(shape,with:.color(brass.opacity(0.7)),lineWidth:1.2)
            if stub > 0 {
                var seam = Path()
                let end = (across ? w:h)-stub
                seam.move(to:pt(end,1))
                seam.addLine(to:pt(end,span-1))
                ctx.stroke(seam,with:.color(ink.opacity(0.56)),style:StrokeStyle(lineWidth:0.9,dash:[3,2]))
            }
        }.allowsHitTesting(false)
    }
}
struct Twine:View {
    let radius:CGFloat
    let reach:CGFloat
    var across = false
    var body:some View {
        Canvas { ctx,_ in
            let r = radius
            ctx.translateBy(x:reach+2,y:reach+2)
            if across { ctx.rotate(by:.degrees(-90)) }
            func ring(_ k:CGFloat,_ color:Color) {
                let a = r*k
                ctx.fill(Path(ellipseIn:CGRect(x:-a,y:-a,width:a*2,height:a*2)),with:.color(color))
            }
            ring(1,Color.brown)
            ring(0.89,brass)
            ring(0.68,paper)
            ring(0.56,ink)
            var loop = Path()
            let top = -reach
            loop.move(to:CGPoint(x:-0.2*r,y:0))
            loop.addCurve(to:CGPoint(x:0,y:top),control1:CGPoint(x:-0.35*r,y:-r),control2:CGPoint(x:-1.45*r,y:top+r*0.14))
            loop.addCurve(to:CGPoint(x:0.22*r,y:0),control1:CGPoint(x:1.3*r,y:top),control2:CGPoint(x:0.5*r,y:-r))
            let width = max(1.25,r*0.34)
            ctx.stroke(loop,with:.color(Color(red:0.44,green:0.25,blue:0.11)),style:StrokeStyle(lineWidth:width,lineCap:.round))
            ctx.stroke(loop,with:.color(Color(red:1,green:0.82,blue:0.51)),style:StrokeStyle(lineWidth:width*0.62,dash:[1.6,0.6]))
        }.frame(width:2*reach+4,height:2*reach+4).frame(width:2*radius,height:2*radius).allowsHitTesting(false)
    }
}
