import SwiftUI

typealias Point = CGPoint
func pt(_ x: CGFloat,_ y: CGFloat) -> Point { Point(x:x,y:y) }

enum Bloom {
    static let open = 0.46
    static let close = 1.65
    static func unfolding(_ progress: CGFloat) -> CGFloat {
        min(1,max(0,(progress-0.08)/0.58))
    }
}

struct RoseFace: View, Animatable {
    let shoot: Shoot
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { g,s in
            let compact = min(s.width,s.height) < 14
            let f = Bloom.unfolding(progress)
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:s.width/2,y:s.height/2)
            g.rotate(by:.radians(shoot.tilt * (1 - progress*0.6)))
            if f < 1 {
                var bud = g
                bud.scaleBy(x:compact ? 1.31 : 1.14,y:1.09)
                bud.opacity = 1-f*f
                drawBud(&bud)
            }
            if f > 0 {
                let k = 0.39+0.61*progress
                g.opacity = f
                g.scaleBy(x:k,y:k)
                if compact { smallRose(&g) } else { drawRose(&g) }
            }
        }
    }

    var deep: Color { ink(shoot.blush ? 0xAD305A : 0xAD2535) }
    var mid: Color { ink(shoot.blush ? 0xF46693 : 0xF3493D) }
    var bright: Color { ink(shoot.blush ? 0xFFB5C8 : 0xFF9879) }
    var edge: Color { ink(shoot.blush ? 0xFFF2EC : 0xFFE0B9) }

    // At gap size a single pale spiral reads more clearly than twelve folds.
    func smallRose(_ g: inout GraphicsContext) {
        var petals = Path()
        for i in 0..<5 {
            let angle = CGFloat(i)*2*CGFloat.pi/5
            let p = pt(0.45*sin(angle),-0.45*cos(angle))
            petals.addEllipse(in:CGRect(x:p.x-0.54,y:p.y-0.54,width:1.08,height:1.08))
        }
        g.fill(petals,with:.linearGradient(Gradient(colors:[bright,mid,deep]),
                                          startPoint:pt(0,-1),endPoint:pt(0,0.8)))
        g.fill(Path(ellipseIn:CGRect(x:-0.59,y:-0.57,width:1.18,height:1.14)),with:.color(deep))
        var curl = Path()
        curl.move(to:pt(0.67,0.12))
        curl.addCurve(to:pt(-0.56,-0.16),control1:pt(0.43,0.91),control2:pt(-0.73,0.61))
        curl.addCurve(to:pt(0.27,0.03),control1:pt(-0.42,-0.83),control2:pt(0.53,-0.47))
        curl.addQuadCurve(to:pt(-0.13,0.03),control:pt(0.09,0.3))
        g.stroke(curl,with:.color(edge),style:StrokeStyle(lineWidth:0.2,lineCap:.round))
    }

    func drawBud(_ g: inout GraphicsContext) {
        var cup = Path()
        cup.move(to:pt(-0.06,0.59))
        cup.addCurve(to:pt(-0.38,-0.52),control1:pt(-0.66,0.36),control2:pt(-0.63,-0.2))
        cup.addQuadCurve(to:pt(0.16,-0.82),control:pt(-0.19,-0.8))
        cup.addCurve(to:pt(0.22,0.49),control1:pt(0.58,-0.61),control2:pt(0.75,0.15))
        cup.closeSubpath()
        g.fill(cup,with:.linearGradient(Gradient(colors:[bright,mid,deep]),startPoint:pt(-0.35,-0.52),endPoint:pt(0.33,0.33)))
        g.stroke(cup,with:.color(deep),lineWidth:0.055)
        var fold = Path()
        fold.move(to:pt(-0.33,0.31))
        fold.addCurve(to:pt(0.23,-0.72),control1:pt(-0.27,-0.36),control2:pt(0.27,-0.29))
        fold.addQuadCurve(to:pt(-0.33,0.31),control:pt(-0.45,-0.17))
        g.fill(fold,with:.color(edge))
        var sepals = Path()
        sepals.move(to:pt(0,0.78))
        sepals.addQuadCurve(to:pt(-0.58,0),control:pt(-0.58,0.42))
        sepals.addQuadCurve(to:pt(-0.08,0.37),control:pt(-0.38,0.27))
        sepals.addLine(to:pt(0.08,0.03))
        sepals.addLine(to:pt(0.16,0.36))
        sepals.addQuadCurve(to:pt(0.59,-0.14),control:pt(0.48,0.19))
        sepals.addQuadCurve(to:pt(0,0.78),control:pt(0.55,0.52))
        g.fill(sepals,with:.linearGradient(Gradient(colors:[ink(0x83AB4B),ink(0x155638)]),startPoint:pt(-0.4,0),endPoint:pt(0.3,0.52)))
    }

    func drawRose(_ g: inout GraphicsContext) {
        // Cupped outer petals, followed by tighter overlapping whorls.
        var petal = Path()
        petal.move(to:pt(-0.48, -0.12))
        petal.addCurve(to:pt(-0.14,-0.96),control1:pt(-0.85,-0.58),control2:pt(-0.55,-1.01))
        petal.addCurve(to:pt(0.66,-0.42),control1:pt(0.13,-0.87),control2:pt(0.66,-0.99))
        petal.addQuadCurve(to:pt(0.16,0.13),control:pt(0.58,-0.08))
        petal.closeSubpath()
        var lip = Path()
        lip.move(to:pt(-0.56,-0.68))
        lip.addCurve(to:pt(0.57,-0.65),control1:pt(-0.29,-1.1),control2:pt(0.19,-0.72))
        lip.addQuadCurve(to:pt(-0.56,-0.68),control:pt(-0.08,-0.99))
        for row in 0..<3 {
            let n = 5-row
            var layer = g
            let k = [1.0,0.71,0.46][row]
            layer.scaleBy(x:k,y:k)
            layer.rotate(by:.radians(Double(row)*0.91 + (shoot.blush ? 0.7 : 0)))
            for j in 0..<n {
                layer.rotate(by:.radians(2 * .pi / Double(n)))
                let colors = [j%2 == 0 ? bright : edge, mid, deep]
                layer.fill(petal,with:.linearGradient(Gradient(colors:colors),startPoint:pt(0,-0.98),endPoint:pt(0,-0.18)))
                layer.stroke(petal,with:.color(deep.opacity(0.72)),lineWidth:0.037/k)
                layer.fill(lip,with:.color(edge))
            }
        }
        g.fill(Path(ellipseIn:CGRect(x:-0.25,y:-0.26,width:0.51,height:0.5)),with:.color(deep))
        var heart = Path()
        heart.move(to:pt(0.3,0))
        heart.addCurve(to:pt(-0.2,-0.12),control1:pt(0.2,0.35),control2:pt(-0.32,0.17))
        heart.addCurve(to:pt(0.07,0.02),control1:pt(-0.1,-0.35),control2:pt(0.29,-0.15))
        g.stroke(heart,with:.color(bright),style:StrokeStyle(lineWidth:0.085,lineCap:.round))
    }
}

// A tapered leaf with a lighter folded face and a curved midrib.
func leaf(_ context: GraphicsContext, _ base: Point, _ tip: Point, light: Bool = false) {
    var g = context
    let dx = tip.x-base.x, dy = tip.y-base.y
    let k = hypot(dx,dy)
    g.translateBy(x:base.x,y:base.y)
    g.rotate(by:.radians(atan2(dy,dx)))
    g.scaleBy(x:k,y:k)
    var blade = Path()
    blade.move(to:.zero)
    blade.addCurve(to:pt(1,0),control1:pt(0.19,-0.43),control2:pt(0.67,-0.32))
    blade.addCurve(to:.zero,control1:pt(0.64,0.12),control2:pt(0.37,0.44))
    g.fill(blade,with:.color(ink(light ? 0x588833 : 0x186043)))
    var vein = Path()
    vein.move(to:.zero)
    vein.addQuadCurve(to:pt(1,0),control:pt(0.49,-0.12))
    var top = vein
    top.addCurve(to:.zero,control1:pt(0.67,-0.32),control2:pt(0.19,-0.43))
    g.fill(top,with:.color(ink(light ? 0xAAC854 : 0x579346)))
    g.stroke(vein,with:.color(ink(0xEAF1AF,0.76)),lineWidth:0.04)
}
