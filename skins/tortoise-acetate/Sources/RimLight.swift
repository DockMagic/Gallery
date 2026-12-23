import DockMagicKit
import SwiftUI

/// Clockwise arc length from twelve o'clock, including the four quarter circles.
struct Orbit {
    let box: CGRect
    let r: CGFloat
    var x: CGFloat { box.width - 2*r }
    var y: CGFloat { box.height - 2*r }
    var arc: CGFloat { r * .pi / 2 }
    var length: CGFloat { 2*(x+y)+4*arc }
    static func duration(reverse: Bool) -> Double { reverse ? 1.2 : 2.4 }
    static func turn(reverse: Bool) -> Double { reverse ? -0.5 : 1 }
    init(_ lens:Lens) {
        box = lens.face.insetBy(dx:-3,dy:-3)
        r = lens.radius+3
    }
    func point(_ fraction:Double) -> CGPoint {
        var d = (fraction-floor(fraction))*length + x/2
        let l = box.minX, t = box.minY, h = box.maxX, b = box.maxY
        func corner(_ cx:CGFloat, _ cy:CGFloat, _ start:CGFloat) -> CGPoint {
            let a = start + d/r
            return CGPoint(x:cx+r*cos(a),y:cy+r*sin(a))
        }
        if d < x { return CGPoint(x:l+r+d,y:t) }
        d -= x
        if d < arc { return corner(h-r,t+r,-.pi/2) }
        d -= arc
        if d < y { return CGPoint(x:h,y:t+r+d) }
        d -= y
        if d < arc { return corner(h-r,b-r,0) }
        d -= arc
        if d < x { return CGPoint(x:h-r-d,y:b) }
        d -= x
        if d < arc { return corner(l+r,b-r,.pi/2) }
        d -= arc
        if d < y { return CGPoint(x:l,y:b-r-d) }
        d -= y
        if d < arc { return corner(l+r,t+r,.pi) }
        return CGPoint(x:l+r+d-arc,y:t)
    }
}

struct RimLight: View {
    let lens: Lens
    let plate: Plate
    let preview: Bool
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var pulse = 0
    var body: some View {
        if preview || reduced {
            Transmission(lens:lens,plate:plate,reverse:pressed,progress:0.5)
        } else {
            ZStack {
                LightPass(lens:lens,plate:plate,reverse:false)
                if pulse > 0 {
                    LightPass(lens:lens,plate:plate,reverse:true).id(pulse)
                }
            }
            .onChange(of:pressed,initial:true) { _, down in
                if down { pulse += 1 }
            }
        }
    }
}

private struct LightPass: View {
    let lens: Lens
    let plate: Plate
    let reverse: Bool
    @State private var progress = 0.0
    var body: some View {
        Transmission(lens:lens,plate:plate,reverse:reverse,progress:progress)
            .onAppear {
                withAnimation(.linear(duration:Orbit.duration(reverse:reverse))) { progress = 1 }
            }
    }
}

private struct Transmission: View, Animatable {
    let lens: Lens
    let plate: Plate
    let reverse: Bool
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { ctx, _ in
            guard progress > 0, progress < 1 else { return }
            let track = Orbit(lens)
            let turn = Orbit.turn(reverse:reverse)
            let gain = min(1,progress*12,(1-progress)*7)
            let reach = min(0.54*track.length,reverse ? 148 : 330)
            let lightRadius = min(26, max(15,min(lens.cell.width,lens.cell.height)*0.31))
            let steps = Int(ceil(reach/(lightRadius*0.36)))
            ctx.translateBy(x:-lens.cell.minX,y:-lens.cell.minY)
            ctx.clip(to:plate.outline)
            var rim = Path(lens.cell)
            for cut in plate.lenses where cut.face.intersects(lens.cell) {
                rim.addPath(cut.glass)
            }
            ctx.clip(to:rim,style:FillStyle(eoFill:true))
            // The source and its tail only uncover the backlit dye. No colour
            // layer crosses the lens, even when the two passes meet.
            ctx.clipToLayer { mask in
                for i in 0...steps {
                    let u = Double(i)/Double(steps)
                    let offset = (u-0.28)*reach/track.length
                    let p = track.point(turn*progress + (reverse ? offset : -offset))
                    let w = (u-0.32)/(u<0.32 ? 0.32 : 0.68)
                    let strength = max(0,1-w*w)
                    let edge = Gradient(colors:[.white.opacity(strength),.white.opacity(strength*0.78),.clear])
                    let area = CGRect(x:p.x-lightRadius,y:p.y-lightRadius,width:2*lightRadius,height:2*lightRadius)
                    mask.fill(Path(area),with:.radialGradient(edge,center:p,startRadius:0,endRadius:lightRadius))
                }
                let area = lens.face.insetBy(dx:-18,dy:-18)
                let end = plate.side ? CGPoint(x:area.minX,y:area.maxY) : CGPoint(x:area.maxX,y:area.minY)
                let ramp = 13 / (plate.side ? area.height : area.width)
                let softEdge = Gradient(stops:[
                    .init(color:.clear,location:0),.init(color:.white,location:ramp),
                    .init(color:.white,location:1-ramp),.init(color:.clear,location:1)])
                mask.blendMode = .destinationIn
                mask.fill(Path(lens.cell), with:.linearGradient(softEdge,startPoint:area.origin,endPoint:end))
            }
            ctx.opacity = gain
            plate.sheet(AcetateStock.lit,in:&ctx)
            ctx.blendMode = .plusLighter
            ctx.opacity = gain*0.32
            plate.sheet(AcetateStock.lit,in:&ctx)
        }
    }
}
