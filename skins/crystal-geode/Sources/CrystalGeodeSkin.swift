import DockMagicKit
import SwiftUI

struct CrystalGeodeSkin: DockSkin {
    let id = "crystal-geode"
    let name = "Crystal Geode"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear,
                   selected: mineral(0x9874ff, 0.10), text: .white,
                   secondaryText: .white, separator: mineral(0xe0ceff, 0.55))
    }

    func background(_ c: SkinContext) -> some View {
        GeodeView(c: c)
    }
}

func mineral(_ rgb: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: opacity)
}

func polygon(_ points: CGPoint...) -> Path {
    Path { path in
        path.addLines(points)
        path.closeSubpath()
    }
}

// Seeded independently along each edge so resizing doesn't reshuffle the stone.
struct Strata {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }
}

// A local x runs clockwise along the rock, y grows towards the cavity.
struct RockEdge {
    let size: CGSize
    let side: Int
    var length: CGFloat { side.isMultiple(of: 2) ? size.width : size.height }
    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        switch side {
        case 0: return CGPoint(x: x, y: y)
        case 1: return CGPoint(x: size.width - y, y: x)
        case 2: return CGPoint(x: size.width - x, y: size.height - y)
        default: return CGPoint(x: y, y: size.height - x)
        }
    }
}

struct Amethyst {
    let foot, left, ridge, right, baseL, baseR, tip: CGPoint
    let tone: Int
    let front: Bool

    var glintFace: Path { polygon(left, tip, ridge) }
    var prism: Path { polygon(baseL, left, ridge, foot) }

    func draw(_ g: inout GraphicsContext) {
        let lights = [0xc5abff, 0x916bff, 0xe2bdff, 0x9167e9, 0xb89bff]
        let mids = [0x8940ef, 0x5e32c0, 0xb269ff, 0x623fce, 0x8550ff]
        let darks = [0x341278, 0x22144e, 0x552299, 0x321066, 0x34168a]
        let light = mineral(lights[tone])
        let mid = mineral(mids[tone])
        let dark = mineral(darks[tone])
        g.fill(polygon(baseL, left, tip, right, baseR), with: .color(dark))
        g.fill(prism, with: .linearGradient(Gradient(colors: [light, mid]), startPoint: foot, endPoint: ridge))
        g.fill(polygon(foot, ridge, right, baseR), with: .color(mid.opacity(0.36)))
        g.fill(glintFace, with: .color(light))
        g.fill(polygon(ridge, tip, right), with: .color(tone == 3 ? dark : mid))
        let edge = CGPoint(x: left.x * 0.78 + ridge.x * 0.22, y: left.y * 0.78 + ridge.y * 0.22)
        g.fill(polygon(left, edge, tip), with: .color(.white.opacity(front ? 0.88 : 0.6)))
    }
}

struct Geode {
    let size: CGSize
    let unit: CGFloat
    let outline: Path
    let lip: [(outer: CGPoint, inner: CGPoint, quartz: CGPoint)]
    let gems: [Amethyst]

    init(size: CGSize) {
        self.size = size
        let u = min(1.8, min(size.width, size.height) / 50)
        unit = u
        var border: [(CGPoint, CGPoint, CGPoint)] = []
        var points: [Amethyst] = []
        for side in 0..<4 {
            let edge = RockEdge(size: size, side: side)
            var stone = Strata(seed: UInt64(side + 42))
            let length = edge.length / u
            var x: CGFloat = 4.5
            while true {
                let cut = min(4.8 / u, 0.06 + 3.8 * pow(stone.next(), 1.8))
                let seam = max(cut + 1.85, 3.2 + 2.2 * stone.next())
                let shift = x + stone.next() * 2 - 1
                border.append((edge.point(x*u, cut*u), edge.point(shift*u, seam*u),
                               edge.point(shift*u, (seam + 0.3 + 0.55 * stone.next())*u)))
                if x >= length - 4.5 { break }
                x = min(length - 4.5, x + 1.3 + 5.6 * stone.next())
            }

            for front in [false, true] {
                var rng = Strata(seed: UInt64(side + (front ? 65 : 7)))
                x = 3
                while x < length - 1 {
                    let w = (front ? 3.4 : 5.2) + (front ? 5.7 : 8.8) * rng.next()
                    let height = (front ? 8 : 12) + (front ? 5.5 : 9.5) * rng.next()
                    let lean = (rng.next() - 0.5) * 0.85
                    let crown = max(5, height - w * (0.34 + 0.28 * rng.next()))
                    let split = (rng.next() - 0.6) * w * 0.55
                    func p(_ dx: CGFloat, _ depth: CGFloat) -> CGPoint {
                        edge.point((x + dx + lean * depth)*u, depth*u)
                    }
                    points.append(Amethyst(foot: p(split, 1), left: p(-w*0.45, crown),
                                          ridge: p(split, crown - w*0.18),
                                          right: p(w*0.45, crown + (rng.next()-0.5)*w*0.42),
                                          baseL: p(-w*0.56, 1), baseR: p(w*0.56, 1),
                                          tip: p(split*0.6, height), tone: Int(rng.next()*5), front: front))
                    x += w * (0.53 + 0.3 * rng.next())
                }
            }
        }
        lip = border
        gems = points
        outline = Path { p in
            p.addLines(border.map { $0.0 })
            p.closeSubpath()
        }
    }

    func drawRim(_ g: inout GraphicsContext) {
        var rng = Strata(seed: 19)
        let shale = [0x987e69, 0xbcb0a3, 0x695950, 0x938f8a, 0x766154, 0xc5ab90]
        for i in lip.indices {
            let a = lip[i], b = lip[(i+1)%lip.count]
            let outer = mineral(shale[Int(rng.next()*6)])
            let inner = mineral(shale[Int(rng.next()*6)])
            g.fill(polygon(a.outer,b.outer,b.quartz,a.quartz), with: .color(mineral(0xeadae2)))
            g.fill(polygon(a.outer,b.outer,b.inner,a.inner), with: .color(inner))
            g.fill(polygon(a.outer,b.outer,a.inner), with: .color(outer))
            let chip = CGPoint(x: (a.outer.x + b.outer.x + a.inner.x)/3,
                               y: (a.outer.y + b.outer.y + a.inner.y)/3)
            g.fill(polygon(chip,b.outer,b.inner), with: .color(.black.opacity(0.12 + rng.next()*0.38)))
        }
        g.stroke(outline, with: .color(mineral(0x3b3034)), lineWidth: unit*0.85)
    }

    static func contentArea(_ frames: [CGRect]) -> Path {
        Path { path in
            for frame in frames {
                path.addRect(frame.insetBy(dx: 2, dy: 2))
            }
        }
    }

    func draw(_ g: inout GraphicsContext, occupied: [CGRect]) {
        g.clip(to: outline)
        g.fill(outline, with: .color(mineral(0x100921)))
        for gem in gems { gem.draw(&g) }
        // Preserve the prismatic silhouettes as the crystal beds recede into shadow.
        let shade = Gradient(stops: [
            .init(color: mineral(0x100921, 0), location: 0),
            .init(color: mineral(0x100921, 0.1), location: 0.28),
            .init(color: mineral(0x100921, 0.62), location: 0.66),
            .init(color: mineral(0x100921, 0.98), location: 1)
        ])
        for side in 0..<4 {
            let e = RockEdge(size: size, side: side)
            let d = 21 * unit
            let strip = polygon(e.point(0,0), e.point(e.length,0), e.point(e.length,d), e.point(0,d))
            g.fill(strip, with: .linearGradient(shade, startPoint: e.point(0,4*unit), endPoint: e.point(0,d)))
        }
        drawRim(&g)
        for frame in occupied {
            let r = min(8, min(frame.width, frame.height)*0.16)
            let plate = Path(roundedRect: frame, cornerRadius: r)
            g.fill(plate, with: .color(mineral(0x0c071b, min(frame.width, frame.height) < unit*25 ? 0.82 : 0.33)))
        }
        // Cap bright facets without flattening the darker violet faces.
        g.blendMode = .darken
        g.fill(Self.contentArea(occupied), with: .color(mineral(0x6939ae)))
    }
}

struct Glint {
    let index: Int
    let intensity: Double

    init(time: Double, count: Int) {
        let turn = max(0, time) / 6.5
        let step = floor(turn)
        let phase = turn - step
        let position = (step * 0.61803398875 + 0.23).truncatingRemainder(dividingBy: 1)
        index = Int(position * Double(count))
        intensity = pow(sin(.pi * phase), 4)
    }

    static func spark(time: Double, offset: Double) -> (flight: Double, glow: Double) {
        let flight = (time / 3.8 + offset).truncatingRemainder(dividingBy: 1)
        return (flight, pow(sin(.pi * flight), 4))
    }
}

extension Geode {
    func flare(_ g: inout GraphicsContext, frame: CGRect, pressed: Bool, safeArea: Path) {
        g.clip(to: outline)
        let r = min(8, min(frame.width, frame.height)*0.16)
        let plate = Path(roundedRect: frame, cornerRadius: r)
        g.fill(plate, with: .color(mineral(pressed ? 0x6633bd : 0x5420a2, 0.38)))
        // The facets inside the plate light up violet. Only the exposed edges flash white.
        let area = frame.insetBy(dx: -6*unit, dy: -6*unit)
        let nearby = gems.filter { area.contains($0.ridge) }
        var tint = g
        tint.clip(to: plate)
        for gem in nearby {
            tint.fill(gem.glintFace, with: .color(mineral(0x7539b8, 0.48)))
        }
        g.clip(to: safeArea, options: .inverse)
        let border = mineral(0xdabcff)
        g.stroke(plate, with: .color(border.opacity(0.25)), lineWidth: 3*unit)
        g.stroke(plate, with: .color(pressed ? .white : border), lineWidth: 1.15*unit)

        g.clip(to: Path(area))
        for gem in nearby {
            g.fill(gem.prism, with: .color(mineral(0xc994ff, gem.front ? 0.68 : 0.4)))
            g.fill(gem.glintFace, with: .color(mineral(0xffebff, 0.95)))
        }
    }

    func sparkle(_ g: inout GraphicsContext, at p: CGPoint, strength: CGFloat) {
        let radius = unit * (1.4 + 2.8 * strength)
        let glow = Gradient(colors: [mineral(0xfff4ff, 0.86), mineral(0xbf7dff, 0)])
        let halo = CGRect(x: p.x - radius*2, y: p.y - radius*2, width: radius*4, height: radius*4)
        g.fill(Path(ellipseIn: halo), with: .radialGradient(glow, center: p, startRadius: 0, endRadius: radius*2))
        var star = Path()
        for i in 0..<8 {
            let a = CGFloat(i) * .pi / 4
            let d = i.isMultiple(of: 2) ? radius : radius * 0.24
            let q = CGPoint(x: p.x + d * cos(a), y: p.y + d * sin(a))
            if i == 0 { star.move(to: q) } else { star.addLine(to: q) }
        }
        star.closeSubpath()
        g.fill(star, with: .color(.white))
    }

    func animate(_ g: inout GraphicsContext, time: Double, target: CGRect?, vertical: Bool, safeArea: Path) {
        let flash = Glint(time: time, count: gems.count)
        guard flash.intensity > 0.01 || target != nil else { return }
        g.clip(to: safeArea, options: .inverse)
        if flash.intensity > 0.01 {
            let gem = gems[flash.index]
            var light = g
            light.opacity = flash.intensity
            light.fill(gem.prism, with: .color(mineral(0xcca4ff, 0.23)))
            light.fill(gem.glintFace, with: .color(mineral(0xf9ecff, 0.55)))
            let span = hypot(gem.ridge.x - gem.foot.x, gem.ridge.y - gem.foot.y)
            let t = min(1, min(3.8 * unit, vertical ? 2.4 : 4.3) / max(1, span))
            let p = CGPoint(x: gem.foot.x + (gem.ridge.x - gem.foot.x) * t,
                            y: gem.foot.y + (gem.ridge.y - gem.foot.y) * t)
            sparkle(&light, at: p, strength: 0.55)
        }
        guard let frame = target else { return }
        for (i, x) in [0.19, 0.64, 0.84].enumerated() {
            let (flight, glow) = Glint.spark(time: time, offset: Double(i) * 0.32)
            if glow < 0.01 { continue }
            let depth = (1.5 - 4 * flight) * unit
            let p: CGPoint
            if vertical {
                p = CGPoint(x: i == 1 ? frame.maxX - depth : frame.minX + depth,
                            y: frame.minY + frame.height*x)
            } else {
                p = CGPoint(x: frame.minX + frame.width*x,
                            y: i == 1 ? frame.maxY - depth : frame.minY + depth)
            }
            var light = g
            light.opacity = min(1, glow*1.85)
            sparkle(&light, at: p, strength: glow)
        }
    }
}

struct StoneBed: View, Equatable {
    let geode: Geode
    let frames: [CGRect]

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.geode.size == rhs.geode.size && lhs.frames == rhs.frames
    }
    var body: some View {
        Canvas { g, _ in geode.draw(&g, occupied: frames) }
    }
}

struct GeodeView: View {
    let c: SkinContext

    var focus: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .pin: return c.pinButton
        case .settings: return c.settingsButton
        default: return nil
        }
    }

    var body: some View {
        if c.size.width > 0, c.size.height > 0 {
            let geode = Geode(size: c.size)
            let target = focus
            let safeArea = Geode.contentArea(c.occupied)
            let pressed = c.pressedIndex != nil || c.pressedControl != nil
            ZStack {
                StoneBed(geode: geode, frames: c.occupied).equatable()
                if let target {
                    Canvas { g, _ in geode.flare(&g, frame: target, pressed: pressed, safeArea: safeArea) }
                }
                DMAnimation(c, fps: 8) { time in
                    Canvas { g, _ in
                        geode.animate(&g, time: time, target: target, vertical: c.edge != .bottom, safeArea: safeArea)
                    }
                }
            }
        }
    }
}
