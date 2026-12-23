import SwiftUI

// Each side owns a straight run of cylindrical bolts. Travel starts at
// the left end of the top run and continues clockwise, regardless of aspect.
struct Lockwork {
    let size: CGSize
    let unit: CGFloat
    let radius: CGFloat
    let across: Int
    let down: Int
    var count: Int { 2 * (across + down) }

    init(_ size: CGSize) {
        self.size = size
        let short = min(size.width, size.height)
        let scale = min(1.1, max(0.4, short / 40))
        unit = scale
        let shoulder = min(short * 0.25, 13)
        radius = shoulder
        // Keep successive starts distinct even on a five-wide, magnified tile.
        let pitch = max(21 * scale, short * 0.49)
        func number(_ length: CGFloat) -> Int {
            max(1, Int(((length - 2 * shoulder) / pitch).rounded()) + 1)
        }
        across = number(size.width)
        down = number(size.height)
    }

    func bolt(_ index: Int) -> (point: CGPoint, side: Int) {
        let half = across + down
        let offset = index % half
        let side = (index / half) * 2 + (offset >= across ? 1 : 0)
        let length = offset < across ? size.width : size.height
        let n = offset < across ? across : down
        let i = offset < across ? offset : offset - across
        let margin = radius + 3 * unit
        let t = n == 1 ? length / 2 : margin + (length - 2 * margin) * CGFloat(i) / CGFloat(n - 1)
        switch side {
        case 0: return (CGPoint(x: t, y: 0), side)
        case 1: return (CGPoint(x: size.width, y: t), side)
        case 2: return (CGPoint(x: size.width - t, y: size.height), side)
        default: return (CGPoint(x: 0, y: size.height - t), side)
        }
    }

    static func ease(_ x: CGFloat) -> CGFloat {
        let t = max(0, min(x, 1))
        return t * t * (3 - 2 * t)
    }

    func travel(_ index: Int, at progress: CGFloat) -> CGFloat {
        let delay = 0.49 * CGFloat(index) / CGFloat(count - 1)
        return Self.ease((progress - delay) / 0.13)
    }

    static func lift(at progress: CGFloat) -> CGFloat {
        ease((progress - 0.63) / 0.37)
    }
}

struct Door: View, Animatable {
    let size: CGSize
    var progress: CGFloat
    let pressed: Bool
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { g, _ in
            guard min(size.width, size.height) > 8 else { return }
            let lock = Lockwork(size)
            let tile = CGRect(origin: .zero, size: size)
            let u = lock.unit
            let r = lock.radius
            let lift = Lockwork.lift(at: progress)
            let z = pressed ? -0.22 : lift
            // Save space near the ends for labels and around the square gauge.
            let extra = min(1.35, max(0, (size.height - 40) / 8 + (size.width - size.height) / 48)) * u
            let seat = tile.insetBy(dx: 0, dy: extra)
            g.translateBy(x: 4, y: 4)

            // Recess cut into the steel and the lower contact shadow.
            let elevation = max(0, z)
            let shade = seat.inset(-0.95 - 1.35 * elevation)
                .offsetBy(dx: 0.62 * elevation, dy: 0.65 + elevation)
            g.fill(shade.rounded(r + 1.5), with: .color(.black.opacity(0.36 + 0.34 * elevation)))
            g.fill(seat.inset(-0.42).rounded(r + 0.42), with: .color(metal(0x09121b)))
            for index in 0..<lock.count {
                let bolt = lock.bolt(index)
                var local = g
                local.translateBy(x: bolt.point.x, y: bolt.point.y)
                local.rotate(by: .degrees(Double(bolt.side) * 90))
                local.scaleBy(x: u, y: min(1, u))
                cylinder(in: &local, travel: lock.travel(index, at: progress))
            }

            let inset = (0.45 - z * 0.85) * u
            let plate = tile.insetBy(dx: inset, dy: inset + extra + 0.4 * u)
                .offsetBy(dx: 0, dy: -z * 0.88 * u)
            let shoulder = r - inset
            if lift > 0 {
                var light = g
                light.opacity = pressed ? lift * 0.42 : lift
                let gap = tile.inset(-2.32 * u).offsetBy(dx: -0.25, dy: -0.20)
                light.fill(gap.rounded(r + 2 * u), with: light.sheen(
                    [0xe1851e,0xffcf61,0xfff0ae,0xff9f2d,0xffda78,0xd27813],
                    gap.origin, CGPoint(x: gap.maxX, y: gap.maxY)))
                light.stroke(gap.rounded(r + 2 * u), with: .color(metal(0xff9926).opacity(0.45)), lineWidth: 1.45)
            }
            let depth = (0.65 + elevation * 1.54) * u
            let side = plate.offsetBy(dx: 0.38 * elevation, dy: depth).inset(-0.4)
            g.fill(side.rounded(shoulder + 0.4), with: .color(metal(0x070b10)))
            if elevation > 0 {
                var bevel = g
                bevel.opacity = elevation
                bevel.fill(side.inset(0.7).rounded(shoulder - 0.3), with: bevel.sheen(
                    [0x462912,0x96622f,0x31251d,0x17110c,0x855124,0x1c1109], side.origin,
                    CGPoint(x: side.maxX, y: side.minY)))
            }
            rim(in: &g, rect: plate, radius: shoulder, unit: u, light: pressed ? 0.85 : lift)
        }
        .frame(width: size.width + 8, height: size.height + 8)
    }

    // The socket stays fixed. The round nose slides under the shoulder.
    private func cylinder(in g: inout GraphicsContext, travel: CGFloat) {
        let socket = CGRect(x: -4.45, y: -2.98, width: 8.9, height: 7)
        g.fill(socket.rounded(2.8), with: .color(metal(0x0b1118)))
        guard travel < 1 else { return }
        let y = -2.56 + 5.4 * travel
        let shaft = CGRect(x: -3.65, y: y, width: 7.3, height: 8)
        let polish = g.sheen([0x364757,0xc5d3e0,0xffffff,0xc5d0d9,0x637180,0x27323e,0x9cabba],
                             shaft.origin, CGPoint(x: shaft.maxX, y: y))
        g.fill(shaft.rounded(2.4), with: polish)
        let end = CGRect(x: -3.3, y: y, width: 6.6, height: 2.45)
        g.fill(Path(ellipseIn: end), with: g.sheen([0xffffff,0xa2b5c3,0x3d4d5a], end.origin, CGPoint(x:0, y:end.maxY)))
        g.stroke(Path(ellipseIn: end), with: .color(.white.opacity(0.8)), lineWidth: 0.38)
    }

    private func rim(in g: inout GraphicsContext, rect: CGRect, radius: CGFloat, unit: CGFloat, light: CGFloat) {
        func step(_ d: CGFloat) -> Path {
            rect.inset(d * unit).rounded(radius - d * unit)
        }
        let a = rect.origin
        let b = CGPoint(x: rect.maxX, y: rect.maxY)
        let low = CGPoint(x: a.x, y: b.y)
        g.fill(step(0), with: g.sheen([0xffffff,0xa4b1bd,0x374350,0x798994], a, low))
        g.fill(step(0.55), with: g.sheen([0x7d8894,0xffffff,0x455261,0xcbd7de,0xffffff,0x526173,0xdbecfa], a, b))
        g.fill(step(1.52), with: .color(metal(0x0e1822)))
        g.fill(step(2.1), with: g.sheen([0x94a7b7,0xf8fcff,0x738190,0xeaf3f8], a, low))
        g.fill(step(2.7), with: .color(metal(0x070d13)))
        if light > 0 {
            var reflection = g
            reflection.opacity = light
            reflection.stroke(step(1.2), with: reflection.sheen([0xfff4c1,0xce8a41,0xfff7d5,0xe89c34], a, b),
                              lineWidth: 1.4 * unit)
        }
        g.fill(step(3.35), with: g.sheen(pressed ? [0x13181d,0x1b2026] : [0x242a31,0x171c23], a, low))
        if light > 0 {
            g.fill(step(3.35), with: .color(metal(0xf9ae4a).opacity(pressed ? 0.025 : light * 0.10)))
        }
    }
}
