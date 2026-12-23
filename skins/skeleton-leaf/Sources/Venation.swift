import SwiftUI

enum Pigment {
    static let ink = Color(red: 0.215, green: 0.111, blue: 0.046)
    static let umber = Color(red: 0.42, green: 0.231, blue: 0.086)
    static let bark = Color(red: 0.56, green: 0.316, blue: 0.143)
    static let straw = Color(red: 0.901, green: 0.741, blue: 0.493)
    static let ivory = Color(red: 1, green: 0.967, blue: 0.869)
    static let light = Color(red: 1, green: 0.996, blue: 0.931)
}

extension GraphicsContext {
    mutating func line(_ path: Path, _ color: Color, _ width: CGFloat, dy: CGFloat = 0) {
        var g = self
        g.translateBy(x: 0, y: dy)
        g.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    mutating func wash(_ path: Path, _ colors: [Color]) {
        let r = path.boundingRect
        fill(path, with: .linearGradient(Gradient(colors: colors),
                                        startPoint: CGPoint(x:r.minX, y:r.minY),
                                        endPoint: CGPoint(x:r.minX, y:r.maxY)))
    }
}

extension Leaf {
    func paint(_ g: inout GraphicsContext) {
        g.line(outside, Pigment.umber.opacity(0.22), 1.8, dy: 0.68)
        g.wash(outside, [Pigment.ivory, Color(red:1,green:0.924,blue:0.754),
                         Pigment.light, Color(red:0.966,green:0.846,blue:0.647)])
        for sign:CGFloat in [-1,1] {
            let tip = space.point(sign*space.half,0)
            g.fill(outside,with:.radialGradient(Gradient(colors:[Pigment.straw,Pigment.straw.opacity(0)]),center:tip,startRadius:0,endRadius:11*space.scale))
        }
    }

    func veins(_ g: inout GraphicsContext) {
        var tissue = g
        tissue.clip(to: outside)
        tissue.line(twigs, Pigment.bark.opacity(0.84),0.70)
        tissue.line(ribs, Pigment.light.opacity(0.86),1.27,dy:-0.5)
        tissue.line(ribs, Pigment.umber,1.02)
        tissue.line(stem, Pigment.light,1.63,dy:-0.70)
        tissue.line(stem, Pigment.umber,1.12)
        g.line(outside, Pigment.umber,1.18)
        g.line(face, Pigment.umber.opacity(0.18),2.25,dy:0.34)
        g.line(face, Pigment.bark,1.16)
        g.fill(face, with: .color(Pigment.ivory))
        var inner = g
        inner.clip(to: face)
        inner.line(face, Pigment.umber.opacity(0.095), 2, dy: 0.6)
        inner.line(face, Pigment.light, 1.04, dy: -0.38)
    }
}

// The advancing meniscus is clipped to the cell wall. A second wave
// on press uses the same paths but a shorter capillary transit time.
struct Seep {
    let pressed: Bool
    var travel: Double { pressed ? 0.68 : 1.4 }
    var fill: Double { pressed ? 0.14 : 0.20 }
    var fade: Double { pressed ? 0.48 : 0.70 }
    var duration: Double { travel + fade }
    func progress(at seconds: Double, arrival: Double) -> Double {
        min(1, max(0, (seconds - arrival * (travel - fill)) / fill))
    }
    func opacity(at seconds: Double) -> Double {
        let t = min(1, max(0, (duration - seconds) / fade))
        return t * t * (3 - 2 * t)
    }

    func draw(_ leaf: Leaf, at seconds: Double, into context: inout GraphicsContext) {
        var g = context
        g.opacity = opacity(at: seconds)
        guard g.opacity > 0 else { return }
        g.clip(to: leaf.outside)
        g.clip(to: leaf.face, style: FillStyle(), options: .inverse)
        let amber = Color(red:0.93, green:0.60, blue:0.01)
        let sun = Color(red:1, green:0.768, blue:0.105)
        let straw = Color(red:1,green:0.918,blue:0.51)
        let light = pressed ? straw : sun
        let base = pressed ? sun : amber
        // Batch settled polygons. Only the advancing cells need individual gradients.
        var settled = Path()
        var warm = Path()
        for cell in leaf.cells {
            let f = progress(at: seconds, arrival: cell.arrival)
            guard f > 0 else { continue }
            if f >= 1 {
                if cell.tone > 0.7 { warm.addPath(cell.shape) }
                else { settled.addPath(cell.shape) }
                continue
            }
            let r = f * cell.radius
            let tint = cell.tone > 0.7 ? base.opacity(0.91) : light
            let edge = Gradient(stops:[
                .init(color:tint,location:0),
                .init(color:straw.opacity(0.89),location:0.54),
                .init(color:light.opacity(0),location:1)
            ])
            g.fill(cell.shape,with:.radialGradient(edge, center:cell.origin,
                         startRadius:max(0,r-0.58),endRadius:r+0.18))
        }
        g.fill(settled,with:.color(light))
        g.fill(warm,with:.color(base.opacity(0.91)))
    }
}

struct Membrane {
    let tissue: Tissue
    let vertical: Bool
    let size: CGSize
    func draw(_ g: inout GraphicsContext) {
        let length = vertical ? size.height : size.width
        let width = vertical ? size.width : size.height
        let rect = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
        let shell = Path(roundedRect: rect, cornerRadius: 13, style: .continuous)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            vertical ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
        }
        let colors = [Pigment.ivory, Color(red:0.974,green:0.884,blue:0.719),
                      Pigment.ivory, Color(red:0.966,green:0.85,blue:0.67)]
        g.fill(shell, with:.linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: p(0,width)))
        var field = g
        field.clip(to: shell)
        var rng = Variation(seed: vertical ? 2783 : 4457)
        var main = Path()
        var minor = Path()
        for sign: CGFloat in [-1,1] {
            var start = -width
            while start < length {
                let reach = width * (0.48 + 0.16*rng.next())
                func at(_ t:CGFloat) -> CGPoint {
                    p(start + reach*t, width*(1 + sign*t*(1.42-0.42*t))*0.5)
                }
                main.move(to:at(0))
                main.addQuadCurve(to:at(1),control:p(start+reach*0.5,width*(0.5+sign*0.355)))
                for t: CGFloat in [0.18,0.46,0.68] {
                    let root = at(t)
                    let target = start + reach*(t+0.31)
                    minor.move(to:root)
                    minor.addQuadCurve(to:p(target+11,width*(0.5+sign*0.5)),
                                       control:p(target+4,width*(0.5+sign*0.33)))
                }
                start += 23 + 14*rng.next()
            }
        }
        field.stroke(tissue.net,with:.color(Pigment.bark.opacity(0.32)),lineWidth:0.49)
        field.line(minor,Pigment.bark.opacity(0.30),0.69)
        field.line(main,Pigment.light.opacity(0.88),1.42,dy:-0.51)
        field.line(main,Pigment.bark.opacity(0.44),0.99)
        field.line(shell, Pigment.light.opacity(0.8), 4)
        g.line(shell, Pigment.bark.opacity(0.70), 1.18)
    }
}
