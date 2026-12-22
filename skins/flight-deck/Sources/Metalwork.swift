import SwiftUI

extension GraphicsContext {
    mutating func wash(_ path: Path, _ rect: CGRect, _ colors: [Color]) {
        fill(path, with: .linearGradient(Gradient(colors: colors),
                                       startPoint: CGPoint(x: rect.midX, y: rect.minY),
                                       endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
    }

    mutating func line(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat,
                       _ color: Color, _ width: CGFloat = 1) {
        var p = Path()
        p.move(to: CGPoint(x: x1, y: y1))
        p.addLine(to: CGPoint(x: x2, y: y2))
        stroke(p, with: .color(color), lineWidth: width)
    }
}

struct Metalwork {
    let day: Double
    let axis: DeckAxis
    let amber = Lighting.amber.color
    let coal = Ink(0x060709).color

    func backplate(_ g: inout GraphicsContext) {
        let r = CGRect(x: 0, y: 0, width: axis.length, height: axis.depth)
        let mid = Ink(0x33373a).mix(Ink(0x53575c), day).color
        g.wash(Path(r), r, [Ink(0x64696e).color, mid, Ink(0x27282b).color, mid, coal])
        // Short hairlines in a repeatable pattern. The moving layer never redraws the grain.
        var seed: UInt32 = 74
        func noise() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 16) / 65536
        }
        for pass in 0..<4 {
            var lines = Path()
            for _ in 0..<Int(r.width * r.height / 125) {
                let x = noise() * (r.width + 90) - 90
                let y = noise() * r.height
                lines.move(to: CGPoint(x: x, y: y))
                lines.addLine(to: CGPoint(x: x + 12 + noise() * 80, y: y))
            }
            g.stroke(lines, with: .color(pass < 2 ? .white.opacity(0.085) : .black.opacity(0.19)),
                     lineWidth: 0.38)
        }
        g.stroke(Path(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), cornerRadius: 7),
                 with: .color(.black.opacity(0.9)), lineWidth: 1)
        g.line(6, 1.3, r.maxX - 6, 1.3, .white.opacity(0.43), 0.7)
    }

    func bay(_ g: inout GraphicsContext, _ r: CGRect, active: Bool, down: Bool) {
        let scale = min(1, min(r.width, r.height) / 38)
        let pad: CGFloat = (axis.vertical ? 1.45 : 2) * scale
        let frame = CGRect(x: r.minX - pad, y: r.minY - pad, width: r.width + pad * 2,
                           height: r.height + pad + 0.25)
        let outer = Path(roundedRect: frame, cornerRadius: 5.5 * scale)
        let metal = Ink(0x525960).mix(Ink(0x747b82), day).color
        g.wash(outer, frame, active ? [amber, Ink(0xbd611d).color, Ink(0x813708).color, amber] :
                [Ink(0x969a9c).color, metal, Ink(0x363c41).color, Ink(0x565b60).color])
        g.stroke(outer, with: .color(coal), lineWidth: 1.15)

        let opening = r.insetBy(dx: 1.8 * scale, dy: 1.55 * scale)
        let lip = Path(roundedRect: opening, cornerRadius: 5 * scale)
        g.wash(lip, opening, active ? [Ink(0x71320a).color, amber] : [coal, coal, Ink(0x878b8c).color])
        let window = opening.insetBy(dx: 1.25 * scale, dy: 1.25 * scale)
        let glass = Path(roundedRect: window, cornerRadius: 4 * scale)
        let face = Lighting.face(day: day, active: active, down: down)
        g.wash(glass, window, face.map { $0.color })
        g.stroke(glass, with: .color(active ? amber : .black.opacity(0.85)), lineWidth: active ? 1.25 : 1)
        if active {
            let source = CGPoint(x: window.midX, y: window.minY)
            g.fill(glass, with: .radialGradient(Gradient(colors: [amber.opacity(Lighting.floodOpacity), .clear]),
                                                center: source, startRadius: 0, endRadius: window.height))
        }
        for i in 0..<4 {
            let x = i % 2 == 0 ? r.minX - 0.2 : r.maxX + 0.2
            let y = i < 2 ? r.minY + 3.8 * scale : r.maxY - 4.5 * scale
            screw(&g, x, y, scale, diagonal: i == 0 || i == 3)
        }
        let y = r.minY + 1.4 * scale
        g.line(r.midX - 10*scale, y, r.midX + 10*scale, y, coal, 3.4*scale)
        g.line(r.midX - 9*scale, y, r.midX + 9*scale, y, Ink(0x979696).color, scale)
        g.line(r.midX - 6*scale, y, r.midX + 6*scale, y, Ink(0x34363a).color, 2*scale)
        g.line(r.midX - 3*scale, y, r.midX + 3*scale, y, Ink(0xb39870).color, scale)
    }

    func screw(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ s: CGFloat, diagonal: Bool) {
        let hole = CGRect(x: x - 2.25*s, y: y - 2.25*s, width: 4.5*s, height: 4.5*s)
        g.fill(Path(ellipseIn: hole), with: .color(coal))
        let head = hole.insetBy(dx: 0.53*s, dy: 0.53*s)
        g.wash(Path(ellipseIn: head), head, [Ink(0xfff8ea).color, Ink(0x95999e).color, Ink(0x343940).color])
        let dy = diagonal ? 0.78*s : -0.78*s
        g.line(x - s, y - dy, x + s, y + dy, coal, 0.8*s)
    }

    func button(_ g: inout GraphicsContext, _ r: CGRect, _ hover: Bool, _ down: Bool) {
        let edge = Path(roundedRect: r, cornerRadius: 4)
        g.wash(edge, r, Lighting.face(day: day, active: hover, down: down).map { $0.color })
        g.stroke(edge, with: .color(hover || down ? amber : coal), lineWidth: 1.5)
        g.line(r.minX + 3, r.maxY, r.maxX - 3, r.maxY, .white.opacity(0.36), 0.7)
    }

    func socket(_ g: inout GraphicsContext, _ r: CGRect, single: Bool) {
        let bezel = Path(ellipseIn: r)
        g.wash(bezel, r, [coal, coal, Ink(0xa6a59e).color])
        g.stroke(bezel, with: .color(coal), lineWidth: 0.6)
        guard single, axis.depth >= 42 else { return }
        for sign: CGFloat in [-1, 1] {
            let y = r.midY + sign * (r.height / 2 + 4)
            g.line(r.midX, y, r.midX, y + 5*sign, coal.opacity(0.7), 1.5)
        }
    }
}

// A small hinged safety cover. Only this layer moves during the flip.
struct GuardCover: View, Animatable {
    var lift: CGFloat
    let rise: CGFloat

    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }

    var body: some View {
        Canvas { mark, _ in
            guard lift > 0 else { return }
            let amber = Lighting.amber.color
            let coal = Ink(0x060709).color
            mark.translateBy(x: 11, y: 8)
            mark.scaleBy(x: 1, y: sin(lift * .pi / 2))
            var cover = Path()
            cover.move(to: CGPoint(x: -7, y: 0))
            cover.addLine(to: CGPoint(x: -5, y: -rise))
            cover.addLine(to: CGPoint(x: 5, y: -rise))
            cover.addLine(to: CGPoint(x: 7, y: 0))
            cover.closeSubpath()
            mark.fill(cover, with: .color(coal))
            mark.stroke(cover, with: .color(amber), lineWidth: 1.35)
            for x: CGFloat in [-4, 0, 4] {
                mark.line(x - 1, -0.9, x + 1, -rise + 0.8, amber, 1.6)
            }
            mark.line(-3, 1.4, 3, 1.4, .white, 1.3)
        }
    }
}
