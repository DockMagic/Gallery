import SwiftUI

func pigment(_ rgb: Int, _ opacity: Double = 1) -> Color {
    Color(.sRGB, red: Double(rgb >> 16 & 255) / 255,
          green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255, opacity: opacity)
}

func ramp(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map { pigment($0) }), startPoint: a, endPoint: b)
}

func polygon(_ points: [CGPoint]) -> Path {
    var p = Path()
    p.addLines(points)
    p.closeSubpath()
    return p
}

// A run reaches from the crease on one side of a panel to the crease
// on the other. Each repeat consists of a red face and a black return.
struct FoldRun {
    let start, end, span: Double
    let first, last: Double
    let seed: Int
    var vertical = false
    var width: Double { end - start }
    var count: Int {
        let normal = vertical ? min(34, max(25, span * 0.39)) : min(28, max(19, span * 0.303))
        return max(width >= 36 ? 2 : 1, Int((width / normal).rounded()))
    }
    var pitch: Double { width / Double(count) }
    var depth: Double { min(17, span * 0.255) }
    var turnDepth: Double { min(9.4, depth * 0.68) }
    var notch: Double { min(3.1, span * 0.044, pitch * 0.14) }
    private var reach: Double { min(3.35, Double(count - 1) / 2) }

    private func influence(_ distance: Int) -> Double {
        reach > 0 ? max(0, 1 - Double(distance) / reach) : 0
    }

    private func pressure(_ index: Int) -> Double {
        // Both endpoints of a compressed face must straighten together.
        // The rest of a long run retains its idle creases.
        let affected = Int(reach.rounded(.up))
        return max(index <= affected ? abs(first) : 0,
                   count - 1 - index <= affected ? abs(last) : 0)
    }

    // The exposed lip folds diagonally before the cloth turns down into
    // the body. On a draw these bends follow the opening fan.
    func bend(_ index: Int) -> Double {
        let rim = peak(index, rim: true)
        let inner = peak(index, rim: false)
        let fan = pressure(index)
        let direction = index.isMultiple(of: 2) ? -1.0 : 1.0
        let strength = 0.245 + 0.023 * cos(Double(seed + index) * 2.2)
        let lean = direction * min(6.8, pitch * strength) * (1 - fan)
        let result = rim + lean + (inner - rim) * fan * turnDepth / depth
        return max(start + pitch * 0.21, min(end - pitch * 0.21, result))
    }

    func peak(_ index: Int, rim: Bool) -> Double {
        let angle = Double(seed * 7 + index) * 1.85
        let tension = pressure(index)
        let rank = index % 2 == 0 ? 1.0 : -1.0
        let slant = rim ? rank * (vertical ? 0.128 : 0.083) : -rank * 0.052
        let grain = (sin(angle) * 0.037 + slant) * (1 - tension)
        let x = start + pitch * (Double(index) + 0.5 + grain)
        guard reach > 0 else { return x }
        // Let the mouth expand while the root folds back towards the seam.
        // The displaced width is taken from up to three neighbouring folds.
        func offset(_ distance: Int, _ amount: Double) -> Double {
            let weight = influence(distance)
            let open = max(0, amount)
            let press = max(0, -amount) / 0.38
            if rim {
                return weight * (-0.115 + (0.115 + reach * 0.44) * open - 0.047 * press)
            }
            return weight * (-0.255 * open + 0.19 * press)
        }
        let shift = offset(index, first) - offset(count - 1 - index, last)
        let limit = min(width * 0.22, max(4.25, pitch * 0.215))
        return min(end - limit, max(start + limit, x + pitch * shift))
    }
}

// Folded lining exposed between the two moving shoulders. Each end of
// the gap opens from a short tuck to a long V almost meeting its mate.
struct Gusset {
    let seam, left, right, span, amount: Double
    var tip: Double { span * (0.192 + 0.265 * amount) }
    var spread: Double { 0.61 + 0.39 * amount }
    var width: Double { (right - left) * spread }
    var waist: Double { min(7, span * 0.092) * (0.39 + 0.61 * amount) }

    func draw(_ g: inout GraphicsContext) {
        let original = g.opacity
        g.opacity *= min(1, 0.39 + 0.74 * amount)
        defer { g.opacity = original }
        let centre = CGPoint(x: seam, y: span / 2)
        for sign in [-1.0, 1.0] {
            let reach = (sign < 0 ? left - seam : right - seam) * spread
            guard abs(reach) > 0.2 else { continue }
            let throat = sign * min(abs(reach), waist)
            let inner = CGPoint(x: seam + throat * 0.72, y: span / 2)
            // Carry both faces of the V all the way across the exposed gap.
            // Widen the throat with the draw, preserving the seam at its centre.
            let hot = sign < 0 ? [0xff9d59,0xff3c1b,0xe00919,0x680012] :
                                 [0xe81613,0xa30016,0x690014,0x240614]
            let light = ramp(hot, centre, inner)
            for top in [true, false] {
                func pt(_ x: Double, _ y: Double) -> CGPoint {
                    CGPoint(x: seam + x, y: top ? y : span - y)
                }
                let root = pt(0, tip)
                let hinge = pt(0, 1.3)
                let edge = pt(reach, 1.3)
                let knuckle = pt(throat, tip * 0.64)
                let valley = pt(reach * 0.54, 1.3)
                let bend = pt(0, tip * 0.39)
                g.fill(polygon([hinge, edge, knuckle, inner, centre]), with: light)
                let wing = polygon([valley, edge, knuckle, root])
                g.fill(wing, with: ramp(sign < 0 ? [0xffad69,0xff3719,0xb20019,0x350415] :
                                                  [0xff5530,0xe7071a,0x810017,0x1c040c], edge, root))
                g.fill(polygon([valley, hinge, bend]),
                       with: ramp([0x080710,0x26232f,0x05040a],valley,hinge))
                g.fill(polygon([valley, bend, root]),
                       with: ramp(sign < 0 ? [0x590010,0xe40a16,0xff6738] :
                                             [0x230611,0x920014,0xff2616], valley, root))
            }
        }
    }
}

struct BellowsLayout {
    var runs: [FoldRun] = []
    var gaps: [Gusset] = []

    func lipProfile() -> [CGPoint] {
        var points: [CGPoint] = []
        for run in runs where run.width > 0 {
            points.append(CGPoint(x: run.start, y: 1.3 + run.notch))
            for j in 0..<run.count {
                let x = run.peak(j, rim: true)
                if j > 0 {
                    let valley = (x + run.peak(j-1, rim: true)) / 2
                    points.append(CGPoint(x: valley, y: 1.3 + run.notch))
                }
                points.append(CGPoint(x: x, y: 1.3))
            }
        }
        if let last = runs.last { points.append(CGPoint(x: last.end, y: 1.3 + last.notch)) }
        return points
    }

    init(tiles: [CGRect], vertical: Bool, bounds: CGRect, span: Double, openings: Openings) {
        guard let first = tiles.first else {
            runs = [FoldRun(start: bounds.minX, end: bounds.maxX, span: span,
                            first: 0, last: 0, seed: 0, vertical: vertical)]
            return
        }

        // The first crease lies just before the first panel, leaving the
        // pin end on the same fabric. At the other end the run continues
        // through the divider and the two control seats.
        let inset = vertical ? 3.0 : 5.0
        let leading = max(bounds.minX, (vertical ? first.minY : first.minX) - inset)
        var joints = [leading]
        for i in tiles.indices {
            let end = vertical ? tiles[i].maxY : tiles[i].maxX
            let next = i+1 < tiles.count ? (vertical ? tiles[i+1].minY : tiles[i+1].minX) : end + 2*inset
            joints.append(min(bounds.maxX, (end + next) / 2))
        }

        func pressure(_ i: Int) -> Double {
            let a = openings[i-1], b = openings[i]
            return abs(a) > abs(b) ? a : b
        }
        let boundaries = [bounds.minX] + joints + [bounds.maxX]
        for i in 0..<(boundaries.count-1) {
            let run = FoldRun(start: boundaries[i], end: boundaries[i+1], span: span,
                              first: i == 0 ? 0 : pressure(i-1),
                              last: i == joints.count ? 0 : pressure(i),
                              seed: max(0,i-1), vertical: vertical)
            if let previous = runs.last {
                let left = previous.peak(previous.count-1, rim: true)
                gaps.append(Gusset(seam: run.start, left: left, right: run.peak(0, rim: true),
                                    span: span, amount: run.first))
            }
            runs.append(run)
        }
    }
}

struct FoldField: View, Animatable {
    let tiles: [CGRect]
    let vertical: Bool
    var openings: Openings
    var animatableData: Openings {
        get { openings }
        set { openings = newValue }
    }

    var body: some View {
        Canvas { g, size in
            let length = vertical ? size.height : size.width
            let span = vertical ? size.width : size.height
            guard length > 8, span > 8 else { return }
            if vertical { g.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0)) }
            let bounds = CGRect(x: 3, y: 1.3, width: length - 6, height: span - 2.6)
            let outline = Path(roundedRect: bounds, cornerRadius: min(9, span * 0.13))
            g.clip(to: outline)
            let layout = BellowsLayout(tiles: tiles, vertical: vertical, bounds: bounds,
                                       span: span, openings: openings)
            let shell = g
            if !vertical {
                let top = layout.lipProfile()
                let bottom = top.reversed().map { CGPoint(x: $0.x, y: span - $0.y) }
                g.clip(to: polygon(top + bottom))
            }
            g.fill(outline, with: .color(pigment(0x130910)))
            for run in layout.runs where run.width > 0 { drawRun(&g, run) }
            for gap in layout.gaps { gap.draw(&g) }
            g.stroke(outline, with: ramp([0x51303a,0x17131a,0x07070b], .zero, CGPoint(x: 0,y: span)), lineWidth: 1.6)
            g = shell
            endClips(&g, bounds)
        }
    }

    func drawRun(_ g: inout GraphicsContext, _ run: FoldRun) {
        let span = run.span
        let depth = run.depth
        // The light source hits the raised edge, leaving the foot in shadow.
        // Dark cloth takes the same area and has its own cool reflected light.
        for j in 0..<run.count {
            let x = run.peak(j, rim: false)
            let edge = run.peak(j, rim: true)
            for red in [true, false] {
                let neighbor = red ? j - 1 : j + 1
                let boundary = red ? run.start : run.end
                let inside = (0..<run.count).contains(neighbor)
                let foot = inside ? (run.peak(neighbor,rim: true) + edge) / 2 : boundary
                let valley = inside ? (run.peak(neighbor,rim: false) + x) / 2 : boundary
                let low = CGPoint(x: valley, y: depth)
                let high = CGPoint(x: x, y: depth)
                let redShade = j % 3 == 0 ? 0xff2425 : 0xed0e1d
                let cloth = red ? [0x3c0211,0xb00014,redShade,0xff7352] :
                                  [0x020207,0x08070d,0x1b1b26,0x484555]
                let face = polygon([low, high, CGPoint(x:x,y:span-depth), CGPoint(x:valley,y:span-depth)])
                g.fill(face, with: ramp(cloth,low,high))

                for top in [true,false] {
                    func pt(_ x: Double, _ y: Double) -> CGPoint {
                        CGPoint(x:x,y:top ? y : span-y)
                    }
                    let outer = pt(foot, 1.3)
                    let rim = pt(edge, 1.3)
                    let crest = pt(x,depth)
                    let root = pt(valley,depth)
                    if !run.vertical {
                        let joint = run.bend(j)
                        let trough = inside ? (joint + run.bend(neighbor)) / 2 : boundary
                        let knee = pt(joint, run.turnDepth)
                        let base = pt(trough, run.turnDepth)
                        let lower = polygon([base, knee, crest, root])
                        // Project the valley perpendicular to the ridge, so
                        // the highlight follows the slope on both long edges.
                        let dx = knee.x - rim.x
                        let dy = knee.y - rim.y
                        let scale = (trough - joint) * dy / (dx * dx + dy * dy)
                        let dark = CGPoint(x: knee.x + dy * scale, y: knee.y - dx * scale)
                        let facets = red ? [0xffc195,0xff5333,redShade,0xb40118,0x3c000c] :
                                           [0x91848a,0x393541,0x171420,0x08080f,0x020206]
                        g.fill(polygon([outer,rim,knee,base]), with: ramp(facets, knee, dark))
                        let notch = pt(foot, 1.3 + run.notch)
                        // Each valley folds back to the raised corner, leaving
                        // a triangular facet set at an angle to the next one.
                        let returnFace = polygon([notch, base, knee])
                        g.fill(returnFace, with: ramp(red ? [0x22010d,0x850011,0xf3291a] :
                                                           [0x010105,0x0a0810,0x3e3745], notch, knee))
                        let lowerDX = crest.x - knee.x
                        let lowerDY = crest.y - knee.y
                        let k = (trough - joint) * lowerDY / (lowerDX * lowerDX + lowerDY * lowerDY)
                        let shadow = CGPoint(x: knee.x + lowerDY * k, y: knee.y - lowerDX * k)
                        g.fill(lower, with: ramp(Array(cloth.reversed()), knee, shadow))
                        continue
                    }
                    let heel = pt(foot, min(5.7, depth * 0.38))
                    let folded = polygon([outer, rim, crest, root])
                    g.fill(folded, with: ramp(cloth, outer, rim))
                    let turn = polygon([outer, rim, heel])
                    g.fill(turn, with: ramp(red ? [0x490317,0x910312,0xf92921] :
                                                  [0x050509,0x161722,0x494556],heel,rim))
                    let shoulder = polygon([heel,rim,crest])
                    let highlight = red ? [0xff714c,0xf31820,0x940113,0x370211] :
                                          [0x74717c,0x2c2d37,0x0c0c14,0x020206]
                    g.fill(shoulder, with: ramp(highlight,rim,pt(foot,depth * 0.70)))
                }
            }
        }
    }

    // The bar has four metal corners. The other clips are the four
    // shoulder fittings drawn with each panel, independent of pitch.
    func endClips(_ g: inout GraphicsContext, _ bounds: CGRect) {
        let size = min(10, bounds.height * 0.15, bounds.width * 0.19)
        for leading in [true, false] {
            for top in [true, false] {
                func pt(_ u: Double, _ v: Double) -> CGPoint {
                    CGPoint(x: leading ? bounds.minX + u * size : bounds.maxX - u * size,
                            y: top ? bounds.minY + v * size : bounds.maxY - v * size)
                }
                var cap = Path()
                cap.move(to: pt(0,1.19))
                cap.addLine(to: pt(0,0))
                cap.addLine(to: pt(1.28,0))
                cap.addLine(to: pt(1.04,0.49))
                cap.addQuadCurve(to: pt(0.48,1.04), control: pt(0.58,0.49))
                cap.closeSubpath()
                g.stroke(cap, with: .color(pigment(0x150e16)),lineWidth: 2)
                g.fill(cap, with: ramp([0x3c3740,0xded9ca,0xffffff,0x787680,0x343846,0xe3d8c6],
                                       pt(0,0.24), pt(0.88,0.98)))
            }
        }
    }
}
