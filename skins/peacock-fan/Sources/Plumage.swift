import SwiftUI
import DockMagicKit

extension Color {
    static func plume(_ rgb: Int) -> Color {
        Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
              blue: Double(rgb & 255) / 255)
    }
}

// Local coordinates run down the quill. A perpendicular width vector keeps
// the eyes round even on the outermost feathers of a broad display.
struct Feather {
    var tip: CGPoint
    var root: CGPoint
    var width: CGFloat
    var jade: Bool = false
    var bright: Bool = false
    var height: CGFloat { root.y - tip.y }
    var transform: CGAffineTransform {
        let dx = root.x-tip.x
        let scale = width / (60 * max(1,hypot(height,dx)))
        return CGAffineTransform(a: height*scale, b: -dx*scale, c: dx/100,
                                 d: height/100, tx: tip.x, ty: tip.y)
    }

    func paint(_ canvas: inout GraphicsContext, display: Bool = false) {
        var g = canvas
        g.concatenate(transform)
        let dark = Color.plume(0x00333c)
        let light = Color.plume(jade ? 0x7dffad : 0x55fff5)
        let middle = Color.plume(jade ? 0x03e578 : 0x00b2bb)
        let gold = Color.plume(0xffd278)
        let p = { (x:CGFloat,y:CGFloat) in CGPoint(x:x,y:y) }
        func band(_ colors: [Color], _ a:CGPoint, _ b:CGPoint) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors:colors), startPoint:a,endPoint:b)
        }
        // Two lobes with a long tapered base, and an asymmetric seam of light.
        var vane = Path()
        vane.move(to:p(0,0))
        vane.addCurve(to:p(0,100), control1:p(-48,15),control2:p(-23,54))
        vane.addCurve(to:p(0,0), control1:p(19,61),control2:p(51,18))
        g.fill(vane,with:band([dark,middle,dark,middle.opacity(0.88),dark],p(-29,40),p(29,40)))
        g.stroke(vane,with:.color(display ? gold : dark),lineWidth:display ? 2.65 : 1.8)
        // Curved, pointed barbs grow from the shaft and sweep past the eye.
        for side:CGFloat in [-1,1] {
            var silk = Path()
            var shade = Path()
            let count = bright ? 6 : 13
            for i in 0..<count {
                let t = CGFloat(i)/CGFloat(count-1)
                let y = 48 + t*50
                let x = (18 + 16*sin(.pi*t) - t*5)*side
                let end = p(x, 2 + t*66)
                var barb = Path()
                barb.move(to:p(0,y))
                barb.addCurve(to:end, control1:p(x*0.57,y-8),control2:p(x*1.03,end.y+14))
                barb.addCurve(to:p(0,y+4.3),control1:p(x*0.95,end.y+18),control2:p(x*0.72,y-9))
                if i%3 == 1 { shade.addPath(barb) } else { silk.addPath(barb) }
            }
            g.fill(shade,with:.color(dark.opacity(0.86)))
            g.fill(silk,with:band([light,light.opacity(0.56),middle,light.opacity(0.68)],
                                  p(0,5),p(side*15,94)))
            var rim = Path()
            rim.move(to:p(0,82))
            rim.addCurve(to:p(side*11,3),control1:p(side*27,53),control2:p(side*35,23))
            g.stroke(rim,with:.color((display ? gold : light).opacity(0.86)),lineWidth:display ? 2.5 : 2.3)
        }
        var shaft = Path()
        shaft.move(to:p(0,100))
        shaft.addQuadCurve(to:p(-2.4,41),control:p(-2.8,68))
        shaft.addLine(to:p(2,42))
        shaft.closeSubpath()
        g.fill(shaft,with:band([gold,display ? gold : light],p(0,47),p(0,94)))

        // Tall copper-gold border, turquoise crescent and split indigo heart.
        func eye(_ radius: CGFloat, _ y: CGFloat, _ bottom: CGFloat) -> Path {
            let h = bottom-y
            var a = Path()
            a.move(to:p(0,y))
            a.addCurve(to:p(0,bottom),control1:p(-radius*1.47,y+h*0.01),control2:p(-radius*1.17,bottom-h*0.19))
            a.addCurve(to:p(0,y),control1:p(radius*1.17,bottom-h*0.19),control2:p(radius*1.47,y+h*0.01))
            return a
        }
        if bright {
            g.translateBy(x:0,y:-1)
            g.scaleBy(x:1.25,y:1.09)
        }
        g.fill(eye(21,4,56),with:.color(dark))
        g.fill(eye(19,6,53),with:band([.plume(0xaf5920),.plume(0xffeb90),.plume(0xf4a837),.plume(0x9e5218),gold],
                                        p(-17,18),p(17,37)))
        g.fill(eye(15,10,46),with:band([.plume(0x064743),.plume(0x07dfbc),.plume(0xaaffb6)],p(0,10),p(0,46)))
        g.fill(eye(13.6,12,42),with:band([.plume(0x2223cf),.plume(0x008bff),.plume(0x36eaff)],p(0,12),p(0,41)))
        var heart = Path()
        heart.move(to:p(0,29))
        heart.addCurve(to:p(0,15),control1:p(-13,44),control2:p(-13,15))
        heart.addCurve(to:p(0,29),control1:p(13,15),control2:p(13,44))
        g.fill(heart,with:.color(.plume(0x090a4a)))
    }

    // Only these short arcs change between frames.
    func shimmer(_ canvas: inout GraphicsContext, phase: Double) {
        var g = canvas
        g.concatenate(transform)
        if bright {
            g.translateBy(x:0,y:-1)
            g.scaleBy(x:1.25,y:1.09)
        }
        let wave = CGFloat(sin(phase))
        let shine = (0.5+0.5*cos(phase))
        g.opacity *= (0.25 + 0.75*shine) * (bright ? 1 : 0.30)
        g.lineCapArc(radius:16.7, y:27, shift:wave, color:.plume(0xfff6b0), line:3.4)
        g.lineCapArc(radius:10.8, y:26, shift:-wave, color:.plume(0x70ffff), line:3)
    }
}

private extension GraphicsContext {
    mutating func lineCapArc(radius:CGFloat, y:CGFloat, shift:CGFloat, color:Color, line:CGFloat) {
        let center = -90 + 75*shift
        var arc = Path()
        arc.addArc(center:CGPoint(x:0,y:y),radius:radius,startAngle:.degrees(center-39),
                   endAngle:.degrees(center+39),clockwise:false)
        stroke(arc,with:.color(color),style:StrokeStyle(lineWidth:line,lineCap:.round))
    }
}
