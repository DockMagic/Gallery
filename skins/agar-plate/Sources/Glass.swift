import SwiftUI

// Stable samples keep the trapped air and the individual hairs still as the Dock redraws.
struct Scatter {
    private var state: UInt64

    init(_ seed: Int) { state = UInt64(truncatingIfNeeded: seed) }

    mutating func sample(_ low: Double = 0, _ high: Double = 1) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return low + (high - low) * Double(state >> 32) / 4294967296
    }
}

extension GraphicsContext {
    mutating func wash(_ p: Path, _ colors: [Color], _ a: CGPoint, _ b: CGPoint) {
        fill(p, with: .linearGradient(Gradient(colors: colors), startPoint: a, endPoint: b))
    }

    mutating func spot(_ center: CGPoint, _ radius: CGFloat, _ colors: [Color]) {
        let box = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        fill(Path(ellipseIn: box), with: .radialGradient(Gradient(colors: colors), center: center, startRadius: 0, endRadius: radius))
    }

    mutating func bubble(_ p: CGPoint, _ r: CGFloat) {
        let circle = Path(ellipseIn: CGRect(x: p.x-r, y: p.y-r, width: 2*r, height: 2*r))
        let tint = Gradient(colors: [ink(0x7b694e, 0.7), ink(0x938266, 0.46), .white.opacity(0.98)])
        stroke(circle, with: .linearGradient(tint, startPoint: CGPoint(x:p.x, y:p.y-r),
                                            endPoint: CGPoint(x:p.x, y:p.y+r)), lineWidth: 0.42 + r*0.16)
        var glint = Path()
        glint.addArc(center: p, radius: 0.76*r, startAngle: .degrees(204), endAngle: .degrees(245), clockwise: false)
        stroke(glint, with: .color(.white), style: StrokeStyle(lineWidth: 0.38*r, lineCap: .round))
    }

    mutating func agar(_ b: CGRect, side: Bool, controls: [CGRect]) {
        let cross = side ? b.width : b.height
        let length = side ? b.height : b.width
        let s = min(2, cross / 48)
        guard s > 0, length > 0 else { return }
        func slab(_ d: CGFloat) -> Path {
            Path(roundedRect: b.insetBy(dx: d, dy: d), cornerRadius: max(0, min(length/2, 15*s)-d))
        }
        func locate(_ along: CGFloat, _ depth: CGFloat) -> CGPoint {
            side ? CGPoint(x: depth, y: along) : CGPoint(x: along, y: depth)
        }

        wash(slab(0), [ink(0xffe2b3, 0.91), ink(0xffedc9, 0.94), ink(0xffdfac, 0.94),
                       ink(0xfbd09a, 0.91)], .zero, locate(0,cross))
        var gel = self
        gel.clip(to: slab(0.6*s))
        var scatter = Scatter(238)
        var x = 0.0
        while x < length + cross {
            let center = locate(x, scatter.sample(0.12,0.88)*cross)
            gel.spot(center, cross*1.65, [ink(0xffffed, 0.37), ink(0xfff6d9, 0.14), ink(0xfff6d9, 0)])
            x += scatter.sample(1.8,3.8)*cross
        }
        // Scatter air through the pour. The clear glass above it lets some
        // rings show through, while the cream centres cover the rest.
        for edge in 0...1 {
            var distance = scatter.sample(9,30)*s
            while distance < length - 7*s {
                let depth = scatter.sample(2.7, side ? 5.65 : 6.95)*s
                let center = locate(distance, edge == 0 ? depth : cross-depth)
                let r = scatter.sample(1.25,2.65)*s
                if !controls.contains(where: { $0.insetBy(dx: -r-1, dy: -r-1).contains(center) }) {
                    gel.bubble(center, r)
                }
                distance += (scatter.sample() < 0.28 ? scatter.sample(6,11) : scatter.sample(14,44))*s
            }
        }
        let light = Gradient(colors: [ink(0xf7ffff), ink(0xd8f5fa, 0.67), .white, ink(0xdfedf2,0.81)])
        stroke(slab(0.75*s), with: .linearGradient(light, startPoint: .zero, endPoint: locate(length,cross)), lineWidth: 1.45*s)
    }

    mutating func glass(_ d: Dish, pressed: Bool) {
        let b = d.rect
        let s = d.unit
        let tl = CGPoint(x: b.minX, y: b.minY)
        let br = CGPoint(x: b.maxX, y: b.maxY)
        let top = CGPoint(x: b.midX, y: b.minY)
        let bottom = CGPoint(x: b.midX, y: b.maxY)
        let width = d.inner - d.outer
        func rim(_ fraction: CGFloat) -> Path { d.shape(d.outer + fraction * width) }

        // The outer wall is transparent. A cool contact shadow and two
        // narrow reflections trace the gap between the wall and the lip.
        let wall = rim(0.16)
        stroke(wall.offsetBy(dx: 0.18*s, dy: 0.66*s), with: .color(ink(0x647b80, 0.26)), lineWidth: 2.1*s)
        wash(wall, [ink(0xe0f4fd,0.27), ink(0xf6ffff,0.08), ink(0xc7e4ef,0.24)], tl, br)
        let reflection = Gradient(colors: [.white, ink(0xe6faff,0.75), .white, ink(0xf4fcff,0.65), .white])
        stroke(wall, with: .linearGradient(reflection, startPoint: tl, endPoint: br), lineWidth: 1.1*s)
        let inner = rim(0.68)
        wash(inner, pressed ? [ink(0xf7d7ad), ink(0xffebcf), ink(0xfce1b9)] :
            [ink(0xffedcc), ink(0xfff7e4), ink(0xfff8e8), ink(0xfff1d4)], top, bottom)
        stroke(inner.offsetBy(dx: 0, dy: -0.32*s), with: .color(ink(0x678996,0.30)), lineWidth: 1.52*s)
        stroke(inner, with: .linearGradient(reflection, startPoint: top, endPoint: bottom), lineWidth: 0.91*s)

        var shine = self
        var band = rim(0.05)
        band.addPath(rim(0.44))
        shine.clip(to: band, style: FillStyle(eoFill: true))
        let a = CGPoint(x: b.minX + 0.54*d.radius, y: b.minY + 0.21*d.radius)
        let z = CGPoint(x: b.maxX - 0.47*d.radius, y: b.maxY - 0.22*d.radius)
        for p in [a,z] { shine.spot(p, 10*s, [.white, .white.opacity(0.81), .white.opacity(0)]) }
    }
}
