import SwiftUI
import DockMagicKit

struct Response {
    var rise = 0.0
    var aside = 0.0
    var fire = 0.0

    func blend(to b: Self, by t: Double) -> Self {
        Self(rise: rise + (b.rise - rise) * t, aside: aside + (b.aside - aside) * t,
             fire: fire + (b.fire - fire) * t)
    }
}

// Retain the current displacement when the pointer passes quickly between tiles.
struct Breeze {
    var previous: [Response] = []
    var began: TimeInterval?

    func state(_ i: Int, fleet: [Aerostat], focus: Int?, now: TimeInterval) -> Response {
        let age = max(0, now - (began ?? (now - 1)))
        let old = previous.indices.contains(i) ? previous[i] : Response()
        guard let focus, fleet.indices.contains(focus) else {
            return old.blend(to: Response(), by: Dawn.smooth(age / 1.25))
        }
        if i == focus {
            let rise = Dawn.smooth(age / 0.87)
            let settle = Dawn.smooth((age - 1.15) / 2.0)
            let heat = 1 - 0.16 * Dawn.smooth((age - 0.94) / 0.68)
            return Response(rise: (old.rise + (1 - old.rise) * rise) * (1 - settle),
                            aside: old.aside * (1 - rise),
                            fire: old.fire + (heat - old.fire) * Dawn.smooth(age / 0.19))
        }
        let dx = fleet[i].center.x - fleet[focus].center.x
        let direction = dx == 0 ? (i < focus ? -1.0 : 1.0) : (dx < 0 ? -1.0 : 1.0)
        return old.blend(to: Response(aside: direction), by: Dawn.smooth(age / 1.0))
    }

    mutating func redirect(fleet: [Aerostat], from old: Int?, now: TimeInterval) {
        previous = fleet.indices.map { state($0, fleet: fleet, focus: old, now: now) }
        began = now
    }
}

struct Flight: View {
    let c: SkinContext
    let sky: Landscape
    let focus: Int?
    @State private var breeze = Breeze()
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        DMAnimation(c, fps: 8) { t in
            let time = reduce ? 0 : t
            let now = Date.timeIntervalSinceReferenceDate
            let wind = reduce ? Breeze() : breeze
            Canvas { g, _ in
                for (i, balloon) in sky.balloons.enumerated() {
                    let response = wind.state(i, fleet: sky.balloons, focus: focus, now: now)
                    let p = balloon.position(time: time, response: response)
                    var local = g
                    local.translateBy(x: p.x, y: p.y)
                    local.scaleBy(x: balloon.height / 100, y: balloon.height / 100)
                    local.opacity = min(1, 0.86 + balloon.depth * 0.16 + response.fire)
                    draw(&local, style: balloon.style, fire: response.fire, time: time)
                }
            }
        }
        .onChange(of: c.pressedIndex ?? c.hoveredIndex) { index, _ in
            let old = index.flatMap { c.tiles.indices.contains($0) ? sky.nearest(to: c.tiles[$0]) : nil }
            breeze.redirect(fleet: sky.balloons, from: old, now: Date.timeIntervalSinceReferenceDate)
        }
    }

    // Each gore follows the envelope's curve from crown to throat.
    static func gore(_ left: CGFloat, _ right: CGFloat) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 0, y: -50))
            p.addCurve(to: CGPoint(x: 33 * left, y: -19), control1: CGPoint(x: 19 * left, y: -50), control2: CGPoint(x: 33 * left, y: -38))
            p.addCurve(to: CGPoint(x: 9 * left, y: 22), control1: CGPoint(x: 33 * left, y: -2), control2: CGPoint(x: 16 * left, y: 11))
            p.addLine(to: CGPoint(x: 9 * right, y: 22))
            p.addCurve(to: CGPoint(x: 33 * right, y: -19), control1: CGPoint(x: 16 * right, y: 11), control2: CGPoint(x: 33 * right, y: -2))
            p.addCurve(to: CGPoint(x: 0, y: -50), control1: CGPoint(x: 33 * right, y: -38), control2: CGPoint(x: 19 * right, y: -50))
            p.closeSubpath()
        }
    }
    static let envelope = gore(-1, 1)
    static let panels = [gore(-0.76, -0.27), gore(0.27, 0.76)]
    static let colors = [(0xff633c,0xd13d52), (0x0ebfba,0x217997), (0xffad17,0xf14023), (0xb36aca,0x8b52a2)]
    static let ropes = Path { p in
        for x in [-10.0, 10.0] {
            p.move(to: CGPoint(x: x, y: 20))
            p.addLine(to: CGPoint(x: x * 0.68, y: 39))
        }
    }
    static let basket = Path(roundedRect: CGRect(x: -9, y: 36, width: 18, height: 14), cornerRadius: 3)
    static let flame = Path { p in
        p.move(to: CGPoint(x: 4, y: -10))
        p.addCurve(to: CGPoint(x: -12, y: 21), control1: CGPoint(x: 2, y: 2), control2: CGPoint(x: -13, y: 9))
        p.addCurve(to: CGPoint(x: 12, y: 21), control1: CGPoint(x: -12, y: 38), control2: CGPoint(x: 12, y: 38))
        p.addCurve(to: CGPoint(x: 4, y: -10), control1: CGPoint(x: 12, y: 11), control2: CGPoint(x: 5, y: 6))
        p.closeSubpath()
    }

    func draw(_ g: inout GraphicsContext, style: Int, fire: Double, time: Double) {
        let pair = Self.colors[style]
        let dark = Color(rgb: 0xa86b4b)
        g.stroke(Self.ropes, with: .color(dark), lineWidth: 3.2)
        g.fill(Self.basket, with: .color(dark))
        g.fill(Self.envelope, with: .linearGradient(Gradient(colors: [Color(rgb: pair.0), Color(rgb: pair.1)]),
                    startPoint: CGPoint(x: -14, y: -45), endPoint: CGPoint(x: 19, y: 17)))
        for path in Self.panels {
            g.fill(path, with: .color(Color(rgb: 0xfff5c9)))
        }
        g.stroke(Self.envelope, with: .color(Color(rgb: pair.1).opacity(0.66)), lineWidth: 2)
        if fire > 0.01 {
            g.opacity = fire
            let heat = CGPoint(x: 0, y: 16)
            let radius = 33 + 3 * sin(time * 5)
            let flare = Gradient(colors: [Color(rgb: 0xffe851), Color(rgb: 0xff8512).opacity(0.82), Color(rgb: 0xff7923).opacity(0)])
            g.fill(Path(ellipseIn: CGRect(x: -36, y: -20, width: 72, height: 72)), with: .radialGradient(flare, center: heat, startRadius: 0, endRadius: radius))
            g.stroke(Self.flame, with: .color(Color(rgb: 0xef4107)), style: StrokeStyle(lineWidth: 6, lineJoin: .round))
            g.fill(Self.flame, with: .linearGradient(Gradient(colors: [Color(rgb: 0xffbe0d), Color(rgb: 0xffffce)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: 25)))
        }
    }
}
