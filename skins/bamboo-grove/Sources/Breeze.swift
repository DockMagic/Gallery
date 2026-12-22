import SwiftUI

extension Grove {
    static func ease(_ progress: Double) -> Double {
        let u = min(1, max(0, progress))
        return u * u * (3 - 2 * u)
    }

    struct Stem {
        let owner: CGRect
        let x, direction, width, lean, phase, joint: CGFloat
        let seed: Int
    }

    func stems(tiles: [CGRect]) -> [Stem] {
        var result: [Stem] = []
        // One continuous pair on the sides. Along the bottom each tile has a pair.
        var spaces = side ? [bounds] : tiles
        if !side {
            let start = tiles.map(\.maxX).max() ?? 0
            if size.width - start > unit * 0.55 {
                spaces.append(CGRect(x: start, y: 0, width: size.width-start, height: size.height))
            }
        }
        for (i, rect) in spaces.enumerated() {
            for j in 0...1 {
                let id = i * 2 + j
                let direction: CGFloat = j == 0 ? -1 : 1
                let margin = side ? rect.width * (j == 0 ? 0.2 : 0.19)
                    : min(rect.width * 0.27, unit * (0.27 + Self.variation(id+5) * 0.49))
                let x = j == 0 ? rect.minX + margin : rect.maxX - margin
                let width = unit * (0.085 + 0.063 * Self.variation(id + 25))
                let tilt = side ? 0.043 : min(0.25, margin / unit * 0.68)
                let lean = (Self.variation(id + 10) - 0.5) * tilt
                let joint = 0.16 + 0.66 * Self.variation(id + 61)
                result.append(Stem(owner: rect, x: x,
                                   direction: direction, width: width, lean: lean,
                                   phase: CGFloat(id)*1.34, joint: joint, seed: id))
            }
        }
        return result
    }

    func offset(_ stem: Stem, y: CGFloat, focus: CGRect?) -> CGFloat {
        guard let focus else { return 0 }
        if side {
            let beyond = max(0, abs(y - focus.midY) - focus.height * 0.24)
            let extent = unit * 0.94 + focus.height * 0.26
            return stem.direction * unit * 0.093 * Self.ease(1 - beyond / extent)
        }
        guard stem.owner.contains(CGPoint(x: focus.midX, y: focus.midY)) else { return 0 }
        let margin = min(stem.x - stem.owner.minX, stem.owner.maxX - stem.x)
        let strength = min(unit * 0.19, margin * 0.65)
        return stem.direction * strength * Self.ease(1 - y/unit)
    }

    func sway(_ stem: Stem, time: CGFloat) -> CGFloat {
        0.021 * sin(time * 0.81 + stem.phase * 0.31) + 0.009 * sin(time * 1.43 + stem.phase)
    }

    func wind(_ g: inout GraphicsContext, stems: [Stem], time: Double, focus: CGRect?,
              old: CGRect?, blend: Double) {
        for stem in stems {
            let breeze = sway(stem, time: time)
            func x(_ y: CGFloat) -> CGFloat {
                let bend = offset(stem, y: y, focus: focus) * blend
                let tail = blend == 1 ? 0 : offset(stem, y: y, focus: old) * (1 - blend)
                let wind = side ? (stem.lean + breeze) * sin(y/unit * 0.88 + stem.phase)
                                : (stem.lean + breeze) * (1 - y/unit)
                return stem.x + unit * wind + bend + tail
            }
            let step = unit * (side ? 0.83 : 0.86)
            var y = unit * stem.joint - step
            var base = x(y)
            var n = 0
            while y < size.height + unit * 0.05 {
                let end = y + step
                let next = x(end)
                let slope = (next - base) / step
                var segment = g
                segment.translateBy(x: base, y: y)
                segment.concatenate(CGAffineTransform(a: 1, b: 0, c: slope, d: 1, tx: 0, ty: 0))
                internode(&segment, stem: stem, step: step, index: n)
                n += 1
                base = next
                y = end
            }
        }
        if let falling = fallingLeaf(time) {
            g.translateBy(x: falling.position.x, y: falling.position.y)
            g.rotate(by: .radians(falling.angle))
            g.scaleBy(x: unit*0.31, y: unit*0.31*falling.turn)
            g.translateBy(x: -0.5, y: -0.045)
            g.fill(Self.leaf, with: .color(Color(red: 0.96, green: 1, blue: 0.65).opacity(falling.alpha)))
        }
    }

    // Reuse the same tapered shapes for all segments, scaled at draw time.
    private static let cane: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -0.5, y: 0))
        p.addQuadCurve(to: CGPoint(x: -0.5, y: 1.02), control: CGPoint(x: -0.4, y: 0.56))
        p.addLine(to: CGPoint(x: 0.5, y: 1.02))
        p.addQuadCurve(to: CGPoint(x: 0.5, y: 0), control: CGPoint(x: 0.4, y: 0.44))
        p.closeSubpath()
        return p
    }()
    private static let stripe: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -0.34, y: 0))
        p.addLine(to: CGPoint(x: -0.24, y: 1))
        p.addLine(to: CGPoint(x: -0.19, y: 0))
        p.closeSubpath()
        return p
    }()
    private static let collar: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -0.62, y: -0.08))
        p.addQuadCurve(to: CGPoint(x: 0.62, y: -0.13), control: CGPoint(x: 0, y: 0.16))
        return p
    }()
    private static let ink = Color(red: 0.027, green: 0.20, blue: 0.139)
    private static let green = Color(red: 0.39, green: 0.62, blue: 0.23)
    private static let lime = Color(red: 0.77, green: 0.89, blue: 0.46)
    private static let shade = Gradient(colors: [ink, green, green, ink, pine])

    private func internode(_ g: inout GraphicsContext, stem: Stem, step: CGFloat, index: Int) {
        var body = g
        body.scaleBy(x: stem.width, y: step)
        body.fill(Self.cane, with: .linearGradient(Self.shade, startPoint: CGPoint(x: -0.5, y: 0),
                                                   endPoint: CGPoint(x: 0.5, y: 0)))
        body.fill(Self.stripe, with: .color(Self.lime.opacity(0.52)))
        if index == 0 { return }
        var joint = g
        joint.scaleBy(x: stem.width, y: stem.width)
        joint.stroke(Self.collar, with: .color(Self.pine), lineWidth: 0.43)
        joint.translateBy(x: 0, y: -0.09)
        joint.stroke(Self.collar, with: .color(Self.lime), lineWidth: 0.17)
        if (side && (index+stem.seed*2) % 3 == 1) || (!side && stem.seed % 3 == 0) {
            let reach = unit * (0.53 + 0.24 * Self.variation(stem.seed + index))
            g.scaleBy(x: -stem.direction * reach, y: reach)
            g.fill(Self.frond, with: .color(Self.ink.opacity(0.60)))
        }
    }

    struct FallingLeaf {
        let position: CGPoint
        let angle, turn, alpha: Double
    }

    func fallingLeaf(_ time: Double) -> FallingLeaf? {
        let cycle = floor(time / 16)
        let t = time - cycle * 16
        let duration = side ? 8.0 : 5.6
        guard t < duration else { return nil }
        let u = t / duration
        let seed = Int(cycle.truncatingRemainder(dividingBy: 257))
        let span = min(size.height, 3.6 * unit)
        let start = Self.variation(seed + 88) * (size.height - span)
        let center = side ? 0.5 : 0.25 + 0.5 * Self.variation(seed + 12)
        let x = center * size.width + sin(10 * u) * min(size.width * 0.21, unit * 0.34)
        let y = start + span * u
        return FallingLeaf(position: CGPoint(x: x, y: y), angle: 5*u + 0.55*sin(10*u),
                           turn: 0.72 + 0.48 * cos(16*u), alpha: Self.ease(min(u, 1-u)*6))
    }
}
