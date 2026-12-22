import SwiftUI

func pigment(_ hex: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: opacity)
}

struct Koi {
    let pose: Pose
    let variety: Int

    // Coordinates along the spine, with a travelling wave growing towards the tail.
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        let u = max(0,(33 - x) / 94)
        let bend = 14 * u * u * sin(pose.phase - 3.75 * u) + 3 * sin(.pi * u) * sin(pose.phase * 0.45)
        return CGPoint(x: x,y: y + bend)
    }

    var body: Path {
        Path { b in
            b.move(to: p(-37,-3.6))
            b.addCurve(to: p(21,-16),control1: p(-20,-5),control2: p(-6,-18))
            b.addCurve(to: p(56,-7),control1: p(38,-16),control2: p(50,-14))
            b.addCurve(to: p(56,7),control1: p(61,-3),control2: p(61,3))
            b.addCurve(to: p(21,16),control1: p(50,14),control2: p(38,16))
            b.addCurve(to: p(-37,3.6),control1: p(-6,18),control2: p(-20,5))
            b.addQuadCurve(to: p(-37,-3.6),control: p(-42,0))
        }
    }
    var tail: Path {
        Path { b in
            b.move(to:p(-32,-3))
            b.addCurve(to:p(-61,-14),control1:p(-45,-3),control2:p(-47,-14))
            b.addCurve(to:p(-51,0),control1:p(-59,-8),control2:p(-56,-3))
            b.addQuadCurve(to:p(-61,14),control:p(-56,4))
            b.addCurve(to:p(-32,3),control1:p(-45,13),control2:p(-46,3))
            b.closeSubpath()
        }
    }

    func draw(in context: GraphicsContext) {
        var g = context
        g.translateBy(x:pose.origin.x, y:pose.origin.y)
        var shade = g
        shade.translateBy(x:1,y:3.3)
        for shadow in [true,false] {
            var layer = shadow ? shade : g
            layer.rotate(by: .radians(pose.angle))
            layer.scaleBy(x:pose.scale, y:pose.scale)
            if shadow {
                layer.fill(body,with:.color(pigment(0x075665,0.27)))
                layer.fill(tail,with:.color(pigment(0x075665,0.19)))
            } else {
                paint(&layer)
            }
        }
    }

    private func paint(_ g: inout GraphicsContext) {
        let pearl = pigment(0xfffdf3)
        let sumi = pigment(0x162032)
        let orange = pigment(variety == 2 ? 0xff850a : 0xff5103)
        let red = pigment(0xe33206)
        let fin = variety == 2 ? pigment(0xffb03c) : pearl
        let outline = pigment(0x265562,0.64)
        let flaring = sin(pose.phase * 0.81) * 2
        g.fill(tail,with:.color(fin))
        g.stroke(tail,with:.color(outline),lineWidth:0.95)
        for d: CGFloat in [-1,1] {
            var wing = Path()
            wing.move(to:p(29,d*12))
            wing.addCurve(to:p(5,d*(28+flaring)),control1:p(23,d*24),control2:p(14,d*(30+flaring)))
            wing.addQuadCurve(to:p(11,d*13),control:p(3,d*21))
            g.fill(wing,with:.color(fin.opacity(0.96)))
            g.stroke(wing,with:.color(outline),lineWidth:0.9)
            var rays = Path()
            for i: CGFloat in [0,1,2] {
                rays.move(to:p(23,d*14))
                rays.addQuadCurve(to:p(6+4*i,d*(22+flaring+2*i)),control:p(19,d*(18+2*i)))
                rays.move(to:p(-35,0))
                rays.addQuadCurve(to:p(-52-3*i,d*(5+i*3)),control:p(-46,d*4))
            }
            g.stroke(rays,with:.color(pigment(0xb57e53,0.55)),lineWidth:0.85)
        }

        let shape = body
        g.fill(shape,with:.color(pearl))
        var skin = g
        skin.clip(to:shape)
        // Asymmetrical saddles with scalloped edges, following the moving spine.
        func marking(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ paint: Color) {
            func a(_ i: CGFloat, _ j: CGFloat) -> CGPoint { p(x+w*i,y+h*j) }
            var b = Path()
            b.move(to:a(-1,0))
            b.addCurve(to:a(-0.18,-0.86),control1:a(-1.14,-0.64),control2:a(-0.7,-1.25))
            b.addCurve(to:a(0.86,-0.51),control1:a(0.03,-1.06),control2:a(0.89,-0.8))
            b.addCurve(to:a(0.52,0.81),control1:a(1.22,0.17),control2:a(0.92,0.88))
            b.addQuadCurve(to:a(-0.49,0.68),control:a(-0.15,1.24))
            b.addQuadCurve(to:a(-1,0),control:a(-1.08,0.73))
            skin.fill(b,with:.color(paint))
        }
        switch variety {
        case 0:
            marking(43,-2,12,11,red)
            marking(15,6,16,16,orange)
            marking(6,-9,10,8,red)
            marking(-17,-5,11,11,orange)
            marking(24,-12,6,6,sumi)
            marking(-6,10,7,6,sumi)
        case 1:
            marking(34,-7,16,13,orange)
            marking(44,5,9,6,red)
            marking(17,9,13,11,sumi)
            marking(7,-10,12,12,sumi)
            marking(-10,3,12,10,red)
            marking(-28,0,6,8,sumi)
        case 2:
            marking(10,0,47,27,orange)
            marking(41,4,9,10,red)
            marking(19,-11,11,12,sumi)
            marking(10,-3,7,6,sumi)
            marking(-12,5,14,9,sumi)
            marking(-21,-6,7,5,pearl)
        default:
            marking(-25,-4,9,9,red)
            marking(2,4,12,18,orange)
            marking(18,11,6,8,red)
            marking(42,0,10,10,red)
        }
        skin.fill(shape,with:.linearGradient(Gradient(colors:[pigment(0x223452,0.23),.clear,
                  .white.opacity(0.21),.clear,pigment(0x4e3728,0.24)]),startPoint:p(0,-16),endPoint:p(0,16)))
        g.stroke(shape,with:.color(outline),lineWidth:0.86)
        var ridge = Path()
        ridge.move(to:p(19,0))
        ridge.addQuadCurve(to:p(-17,0),control:p(1,-6))
        ridge.addQuadCurve(to:p(19,0),control:p(1,2))
        g.fill(ridge,with:.color(pearl.opacity(0.7)))
        for d: CGFloat in [-1,1] {
            var arc = Path()
            arc.move(to:p(31,d*14))
            arc.addQuadCurve(to:p(28,d*6),control:p(26,d*11))
            g.stroke(arc,with:.color(pigment(0x643b2c,0.52)),lineWidth:1)
            let eye = CGRect(x:45.3,y:d*10-2.5,width:5,height:5)
            g.fill(Path(ellipseIn:eye.insetBy(dx:-0.7,dy:-0.7)),with:.color(pearl))
            g.fill(Path(ellipseIn:eye),with:.color(sumi))
            var feeler = Path()
            feeler.move(to:p(57,d*5))
            feeler.addQuadCurve(to:p(54,d*11),control:p(60,d*8))
            g.stroke(feeler,with:.color(outline),lineWidth:1.1)
        }
    }
}
