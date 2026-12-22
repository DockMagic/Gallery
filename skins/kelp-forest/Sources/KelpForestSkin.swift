import DockMagicKit
import SwiftUI

struct KelpForestSkin: DockSkin {
    let id = "kelp-forest"
    let name = "Kelp Forest"

    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: Water.foam.opacity(0.035),
                   pressed: Color.black.opacity(0.16), selected: Water.foam.opacity(0.09),
                   text: Water.cream, secondaryText: Water.linen, separator: Water.foam.opacity(0.35))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack {
            Water(side: c.edge != .bottom)
            Current(c: c, inFront: false)
            // A graduated shade under tile content leaves the outer canopy bright.
            Canvas { g, size in
                for n in 0...2 {
                    var shade = Path()
                    for frame in c.occupied {
                        let u = min(frame.width, frame.height)
                        let d = Double(n) * u * 0.046
                        let rect = frame.insetBy(dx: d, dy: d)
                        shade.addRoundedRect(in: rect, cornerSize: CGSize(width: u * 0.14, height: u * 0.14))
                    }
                    g.fill(shade, with: .color(Color(sea: 0x000e18).opacity([0.13, 0.14, 0.315][n])))
                }
            }
        }.clipped()
    }

    func foreground(_ c: SkinContext) -> some View {
        Current(c: c, inFront: true).clipped()
    }
}

extension Color {
    init(sea rgb: Int) {
        self.init(.sRGB, red: Double(rgb >> 16) / 255,
                  green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct Water: View {
    let side: Bool
    static let cream = Color(sea: 0xfff5d9)
    static let linen = Color(sea: 0xf6edcf)
    static let foam = Color(sea: 0x96ffec)
    static let depths = [0x086668, 0x05525c, 0x043140, 0x031725]

    // The surface, distant forest and shafts of sunlight stay still.
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let unit = max(1, side ? w : h)
            let bounds = CGRect(origin: .zero, size: size)
            let depth = CGPoint(x: 0, y: h)
            g.fill(Path(bounds), with: .linearGradient(Gradient(colors: Self.depths.map { Color(sea: $0) }),
                                                      startPoint: .zero, endPoint: depth))
            let reach = min(h, unit * 4.8)
            for i in 0...Int(w / unit) + 2 {
                let x = (Double(i) - 0.5 + seed(i) * 0.62) * unit
                let spread = unit * (side ? 0.24 : 0.52)
                for j in 0..<3 {
                    let left = x + [0, 0.33, 0.5][j] * spread
                    let width = [0.26, 0.07, 0.58][j] * spread
                    let offset = reach * (side ? 0.18 : 0.58)
                    var ray = Path()
                    ray.move(to: CGPoint(x: left, y: 0))
                    ray.addLine(to: CGPoint(x: left + width, y: 0))
                    ray.addLine(to: CGPoint(x: left - offset + 1.6 * width, y: reach))
                    ray.addLine(to: CGPoint(x: left - offset, y: reach))
                    let shade = Self.foam.opacity([0.18, 0.1, 0.07][j])
                    g.fill(ray, with: .linearGradient(Gradient(colors: [shade, shade.opacity(0)]),
                                                      startPoint: .zero, endPoint: CGPoint(x: 0, y: reach)))
                }
            }
            var ripples = Path(), dust = Path(), bed = Path()
            let n = Int(w / unit * 14) + 1
            bed.move(to: CGPoint(x: 0, y: h))
            for i in 0...n {
                let x = w * Double(i) / Double(n)
                let y = unit * seed(i+20) * 0.046
                ripples.addEllipse(in: CGRect(x: x, y: y, width: unit * seed(i+4) * 0.22, height: 0.65))
                let ridge = (0.06 + 0.04 * sin(x / unit * 4) + seed(i+31) * 0.04) * unit
                bed.addLine(to: CGPoint(x: x, y: h - ridge))
            }
            bed.addLine(to: CGPoint(x: w, y: h))
            for i in 0...Int(w*h/(unit*unit)*10) {
                let r = 0.45 + 0.92 * seed(i + 77)
                dust.addEllipse(in: CGRect(x: w * seed(i+70), y: h * seed(i+16), width: r, height: r))
            }
            g.fill(ripples, with: .color(Self.foam.opacity(0.48)))
            g.fill(dust, with: .color(Self.foam.opacity(0.48)))
            var forest = Forest(size: size, side: side, t: 0, wake: Wake())
            forest.draw(&g, layer: .far)
            g.fill(bed, with: .color(Color(sea: 0x02141c).opacity(0.9)))
        }
    }
}

// Stable variation across frames and when the user resizes the bar.
func seed(_ i: Int) -> Double {
    let s = sin(Double(i) * 78.233 + 3.72) * 43758.5453
    return s - floor(s)
}

struct Wake {
    struct Change {
        let from: CGRect?
        let to: CGRect?
        let start: Double
    }
    var target: CGRect?
    var changes: [Change] = []
    var now = 0.0
    static let duration = 0.88

    static func amount(_ age: Double) -> Double {
        let u = min(1, max(0, age / duration))
        return u * u * (3 - 2 * u)
    }

    // Push towards opposite margins. For a side Dock only bend the
    // section of each stipe that runs alongside the hovered Widget.
    func push(_ x: Double, _ y: Double, _ unit: Double, side: Bool) -> Double {
        func offset(_ focus: CGRect?) -> Double {
            guard let f = focus else { return 0 }
            let dx = x - f.midX
            let distance = side ? abs(y - f.midY) - f.height/2 : abs(dx) - f.width/2
            let gain = Self.amount(Self.duration * (1 - max(0, distance) / (unit * 0.72)))
            let gap = min(unit * 0.76, max(0, f.width/2 + unit * (side ? 0.27 : 0.11) - abs(dx) * 0.83))
            return (dx < 0 ? -1 : 1) * gain * gap
        }
        // Each change relaxes independently, even if the pointer has
        // already moved to a third tile before the first bend settles.
        var result = offset(target)
        for change in changes {
            let residual = 1 - Self.amount(now - change.start)
            result += residual * (offset(change.from) - offset(change.to))
        }
        return result
    }
}

private struct Current: View {
    let c: SkinContext
    let inFront: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var changes: [Wake.Change] = []

    var focus: CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }

    var body: some View {
        DMAnimation(c, fps: inFront ? 6 : 9) { t in
            let now = Date.timeIntervalSinceReferenceDate
            let active = changes.filter { !reduceMotion && now - $0.start < Wake.duration }
            let wake = Wake(target: focus, changes: active, now: now)
            Canvas { g, size in
                let side = c.edge != .bottom
                var forest = Forest(size: size, side: side, t: t, wake: wake)
                if inFront {
                    // Keep the faint foreground clear of the label area.
                    var margins = Path(CGRect(origin: .zero, size: size))
                    for tile in c.occupied {
                        let d = min(tile.width, tile.height) * 0.12
                        margins.addRoundedRect(in: tile.insetBy(dx: d, dy: d), cornerSize: CGSize(width: d, height: d))
                    }
                    g.clip(to: margins, style: FillStyle(eoFill: true))
                    forest.draw(&g, layer: .near)
                } else {
                    forest.draw(&g, layer: .middle)
                    Shoal.draw(&g, size: size, side: side, t: t, tiles: c.tiles)
                    if let frame = focus {
                        Upwelling.draw(&g, frame: frame, side: side, t: t, pressed: c.pressedIndex != nil)
                    }
                }
            }
        }
        .onChange(of: focus) { old, new in
            let now = Date.timeIntervalSinceReferenceDate
            changes.removeAll { now - $0.start >= Wake.duration }
            changes.append(Wake.Change(from: old, to: new, start: now))
        }
    }
}
