import SwiftUI

struct Sunrise: View {
    let sky: Landscape
    let rose: Double

    func tint(_ day: Int, _ evening: Int) -> Color {
        Color(rgb: day, toward: evening, mix: rose)
    }

    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let s = min(w, h)
            let blue = tint(0x76c4ee, 0x919bde)
            let horizon = tint(0xffb276, 0xff7d91)
            let wash = Gradient(stops: [
                .init(color: blue, location: 0),
                .init(color: tint(0xbce3f3, 0xf4b3ca), location: 0.28),
                .init(color: tint(0xffdeb3, 0xffb5aa), location: 0.55),
                .init(color: horizon, location: 0.78),
                .init(color: tint(0xff9965, 0xee7190), location: 1)
            ])
            g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(wash, startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            let r = sky.radius
            let p = sky.sun
            if r > 0 {
                func disc(_ scale: CGFloat) -> Path {
                    Path(ellipseIn: CGRect(x: p.x - r * scale, y: p.y - r * scale, width: r * 2 * scale, height: r * 2 * scale))
                }
                g.fill(disc(3.8), with: .radialGradient(Gradient(colors: [Color(rgb: 0xffbd44), Color(rgb: 0xffcc65).opacity(0)]), center: p, startRadius: r * 0.6, endRadius: r * 3.8))
                g.fill(disc(1.45), with: .color(Color(rgb: 0xffdf80).opacity(0.45)))
                g.fill(disc(1), with: .linearGradient(Gradient(colors: [Color(rgb: 0xfffef0), Color(rgb: 0xffe574)]), startPoint: CGPoint(x: p.x, y: p.y-r), endPoint: CGPoint(x: p.x, y: p.y+r)))
            }
            if sky.vertical {
                cloud(&g, at: CGPoint(x: w * 0.35, y: h * 0.165), width: s * 0.56)
                cloud(&g, at: CGPoint(x: w * 0.68, y: h * 0.39), width: s * 0.69)
                cloud(&g, at: CGPoint(x: w * 0.27, y: h * 0.625), width: s * 0.52)
            } else {
                let n = max(1, Int(w / max(1, s * 3.3)))
                for i in 0..<n {
                    let x = w * (CGFloat(i) + 0.69) / CGFloat(n)
                    let y = h * (i.isMultiple(of: 2) ? 0.32 : 0.46)
                    cloud(&g, at: CGPoint(x: x, y: y), width: min(s * 1.06, w * 0.44))
                }
            }
            hills(&g, size: size)
        }
    }

    func cloud(_ g: inout GraphicsContext, at point: CGPoint, width: CGFloat) {
        let frame = CGRect(x: point.x - width / 2, y: point.y - width * 0.24,
                           width: width, height: width * 0.24)
        guard !sky.obstacles.contains(where: { $0.intersects(frame) }) else { return }
        var c = g
        c.translateBy(x: point.x, y: point.y)
        c.scaleBy(x: width / 100, y: width / 100)
        let path = Path { p in
            p.move(to: CGPoint(x: -50, y: 0))
            p.addQuadCurve(to: CGPoint(x: -29, y: -6), control: CGPoint(x: -46, y: -8))
            p.addCurve(to: CGPoint(x: 7, y: -12), control1: CGPoint(x: -26, y: -24), control2: CGPoint(x: -3, y: -27))
            p.addQuadCurve(to: CGPoint(x: 27, y: -6), control: CGPoint(x: 21, y: -17))
            p.addQuadCurve(to: CGPoint(x: 50, y: 0), control: CGPoint(x: 46, y: -6))
            p.closeSubpath()
        }
        c.fill(path, with: .color(Color.white.opacity(0.80)))
    }

    func hills(_ g: inout GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        let depth = sky.vertical ? min(h * 0.34, (h - sky.sun.y) * 1.08) : h * 0.40
        let colors = [tint(0xbc96ad, 0xb475a0), tint(0x758fac, 0x876fa2), tint(0x357390, 0x575f91)]
        for layer in 0..<3 {
            let i = CGFloat(layer)
            let amplitude = depth * (sky.vertical ? 0.104 : 0.18 - 0.038 * i)
            let period = sky.vertical ? w * (1.68 - 0.18 * i) : h * (4.58 - 0.82 * i)
            func ridge(_ x: CGFloat) -> CGFloat {
                let a = x * 2 * .pi / max(1, period) + i * 2.6 + (sky.vertical ? 4.8 : 0)
                let wave = cos(a) + 0.43 * sin(a * 1.72 + i) + 0.17 * cos(a * 3.3)
                return h - depth * (0.77 - 0.26 * i) + amplitude * wave
            }
            var path = Path()
            path.move(to: CGPoint(x: 0, y: h))
            for x in stride(from: CGFloat.zero, through: w, by: 2) {
                path.addLine(to: CGPoint(x: x, y: ridge(x)))
            }
            path.addLine(to: CGPoint(x: w, y: ridge(w)))
            path.addLine(to: CGPoint(x: w, y: h))
            path.closeSubpath()
            let base = colors[layer]
            let mist = layer == 2 ? base : tint(0xffe5c8, 0xffced0)
            g.fill(path, with: .linearGradient(Gradient(colors: [base, mist]),
                startPoint: CGPoint(x: 0, y: h - depth * (0.91 - i * 0.26)),
                endPoint: CGPoint(x: 0, y: h - depth * (0.26 - i * 0.24))))
        }
    }
}
