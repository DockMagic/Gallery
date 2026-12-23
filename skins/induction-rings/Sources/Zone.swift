import SwiftUI

struct Track {
    let box: CGRect
    let radius: CGFloat
    var outline: Path { Path(roundedRect: box, cornerRadius: radius) }
    var distance: CGFloat { box.width + box.height - (4 - .pi) * radius }

    // Two equally long paths from the middle of the near edge to the far one.
    func halves(vertical: Bool) -> [Path] {
        let w = vertical ? box.height : box.width
        let h = vertical ? box.width : box.height
        var p = Path()
        p.move(to: CGPoint(x: 0, y: -h / 2))
        p.addLine(to: CGPoint(x: w / 2 - radius, y: -h / 2))
        p.addArc(center: CGPoint(x: w / 2 - radius, y: -h / 2 + radius), radius: radius,
                 startAngle: .degrees(-90), endAngle: .zero, clockwise: false)
        p.addLine(to: CGPoint(x: w / 2, y: h / 2 - radius))
        p.addArc(center: CGPoint(x: w / 2 - radius, y: h / 2 - radius), radius: radius,
                 startAngle: .zero, endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: 0, y: h / 2))
        return [CGFloat(1), -1].map { s in
            let m = vertical ? CGAffineTransform(a: 0, b: s, c: 1, d: 0, tx: box.midX, ty: box.midY)
                             : CGAffineTransform(a: s, b: 0, c: 0, d: 1, tx: box.midX, ty: box.midY)
            return p.applying(m)
        }
    }
}

struct Zone {
    let compact: Bool
    let side: Bool
    let outer: Track
    let inner: Track
    let scale: CGFloat
    let limits: CGRect

    init(tile t: CGRect, side: Bool, limits: CGRect) {
        self.side = side
        self.limits = limits
        let short = min(t.width, t.height)
        let s = min(1.18, max(0.73, short / 61))
        scale = s
        let square = !side && t.width < t.height * 1.4
        compact = square || (side && t.height < 60)
        let reach: CGFloat = compact ? 4.62 : 3.4
        let xPad = side ? 1.95 * s : -reach
        let yPad = side ? (compact ? -reach : 1.8 * s) : (square ? -2.4 : 1.65 * s)
        let box = t.insetBy(dx: xPad, dy: yPad).intersection(limits.insetBy(dx: 0.61, dy: 0.61))
        let rx = side ? min(3.53 * s, t.width * 0.065) : (square ? 2.76 : 2.8)
        let ry = side ? (compact ? 2.06 : 4.15 * s) : (square ? 1.88 : 3.72 * s)
        let fraction: CGFloat = square ? 0.4 : (side ? 0.334 : 0.29)
        let radius = min(short * fraction, 26, min(box.width, box.height) * 0.48)
        outer = Track(box: box, radius: radius)
        let inset = box.insetBy(dx: rx, dy: ry)
        inner = Track(box: inset, radius: min(radius - (rx + ry) / 2, min(inset.width, inset.height) * 0.49))
    }

    var face: Path { inner.outline }
    var protected: Track {
        let dx: CGFloat = compact ? 0.72 : (side ? 1.18 : 1.42)
        let dy: CGFloat = compact ? 0.72 : (side ? 2.8 : 3.45)
        return Track(box: inner.box.insetBy(dx: dx, dy: dy), radius: inner.radius - (dx + dy) / 2)
    }
    var vertical: Bool { side && outer.box.height >= outer.box.width }

    func registration(_ g: inout GraphicsContext, inset: CGFloat, bar: CGRect) {
        let rect = outer.box
        let d = outer.radius * 0.292893 - 2.15 * scale
        for x in [CGFloat(-1), 1] {
            for y in [CGFloat(-1), 1] {
                let p = CGPoint(x: rect.midX + x * (rect.width / 2 - d), y: rect.midY + y * (rect.height / 2 - d))
                let q = CGPoint(x: side ? bar.midX + x * (bar.width / 2 - inset) : p.x - x * 1.6,
                                y: side ? p.y - y * 1.6 : bar.midY + y * (bar.height / 2 - inset))
                let dx: CGFloat = side ? 0 : 3.8 * scale
                let dy: CGFloat = side ? 3.8 * scale : 0
                var wedge = Path()
                wedge.move(to: p)
                wedge.addLine(to: CGPoint(x: q.x + dx, y: q.y + dy))
                wedge.addLine(to: CGPoint(x: q.x - dx, y: q.y - dy))
                wedge.closeSubpath()
                let glint = Gradient(colors: [.steel(0.84, 0.4), .steel(0.63, 0.15), .steel(0.36, 0.07)])
                g.fill(wedge, with: .linearGradient(glint, startPoint: p, endPoint: q))
            }
        }
    }

    func ticks() -> Path {
        var p = Path()
        let r = outer.radius, box = outer.box
        for x in [CGFloat(-1), 1] {
            for y in [CGFloat(-1), 1] {
                let cx = box.midX + x * (box.width / 2 - r)
                let cy = box.midY + y * (box.height / 2 - r)
                func point(_ d: CGFloat) -> CGPoint {
                    CGPoint(x: cx + x * d * 0.707107, y: cy + y * d * 0.707107)
                }
                p.move(to: point(r - 1.85 * scale))
                p.addLine(to: point(r + min(4.05 * scale, r * 0.30)))
            }
        }
        return p
    }

    func draw(_ g: inout GraphicsContext) {
        let box = outer.box
        let a = CGPoint(x: box.midX - box.height * 0.08, y: box.minY)
        let b = CGPoint(x: box.midX + box.height * 0.08, y: box.maxY)
        func ink(_ levels: [Double]) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: levels.map { Color.steel($0) }), startPoint: a, endPoint: b)
        }
        let w = (side ? 1.42 : 1.25) * max(0.9, scale)
        for (i, track) in [outer, inner].enumerated() {
            let path = track.outline
            g.stroke(path, with: .color(.black.opacity(0.79)), lineWidth: w + 1.2)
            let paint = i == 0 ? ink([0.55, 0.43, 0.32, 0.48]) : ink([0.74, 0.54, 0.47, 0.66])
            g.stroke(path, with: paint, lineWidth: i == 0 ? w : w * 1.13)
        }
        let marks = ticks()
        g.stroke(marks, with: .color(.black), lineWidth: 4.05 * scale)
        g.stroke(marks, with: ink([0.76, 0.6, 0.73]), lineWidth: 2.1 * scale)
    }
}
