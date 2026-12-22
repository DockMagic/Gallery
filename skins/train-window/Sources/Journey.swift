import SwiftUI

struct Daylight {
    let sky: [Color]
    let peaks, snow, foothills, pasture, wheat, bank, leaves, shade, fence: Color
    let tint: Double
    var centerOpacity: Double { tint + 0.07 }

    init(date: Date) {
        let stamp = Calendar.current.dateComponents([.hour, .minute], from: date)
        self.init(hour: Double(stamp.hour ?? 12) + Double(stamp.minute ?? 0) / 60)
    }

    // The same twilight colours run in reverse at dawn.
    static func stage(_ hour: Double) -> Double {
        switch hour {
        case 5..<6.5: return (hour - 5) / 1.5
        case 6.5..<8: return 1 + (hour - 6.5) / 1.5
        case 8..<16: return 2
        case 16..<18.5: return 2 - (hour - 16) / 2.5
        case 18.5..<21: return (21 - hour) / 2.5
        default: return 0
        }
    }

    init(hour: Double) {
        let t = Self.stage(hour)
        func tone(_ night: Int, _ sunset: Int, _ noon: Int) -> Color {
            let a = t < 1 ? night : sunset
            let b = t < 1 ? sunset : noon
            let f = t < 1 ? t : t - 1
            func channel(_ n: Int) -> Double {
                let u = Double((a >> n) & 255)
                return (u + (Double((b >> n) & 255) - u) * f) / 255
            }
            return Color(red: channel(16), green: channel(8), blue: channel(0))
        }
        sky = [tone(0x232952, 0x634281, 0x328bc6), tone(0x6469ad, 0xf88666, 0x85ddeb),
               tone(0xcd8693, 0xffdd79, 0xffedb8)]
        peaks = tone(0x393f79, 0x846083, 0x5586a6)
        snow = tone(0x929ad0, 0xffbc98, 0xe8faf8)
        foothills = tone(0x262f55, 0x563e62, 0x2e686f)
        pasture = tone(0x397680, 0xc25943, 0x83bb52)
        wheat = tone(0x777597, 0xffb33d, 0xf3c550)
        bank = tone(0x194950, 0x673047, 0x3c8649)
        leaves = tone(0x177168, 0xb4562f, 0x68a937)
        shade = tone(0x071d2d, 0x312339, 0x084539)
        fence = tone(0xb19887, 0xf2c77b, 0xffedb0)
        tint = 0.36 + min(1, t) * 0.18 + max(0, t - 1) * 0.045
    }
}

enum Journey {
    static let mountains = 1.6, hills = 3.4, grass = 6.0, corn = 8.0, trees = 10.0, rail = 14.0
    static func swing(_ time: Double) -> Double { sin(time * 2.6) }
    static func origin(_ time: Double, speed: Double, period: Double, phase: Double) -> CGFloat {
        let x = (time * speed + phase).truncatingRemainder(dividingBy: period)
        return -(x < 0 ? x + period : x)
    }
}

func polygon(_ vertices: [(CGFloat, CGFloat)]) -> Path {
    var path = Path()
    path.addLines(vertices.map { CGPoint(x: $0.0, y: $0.1) })
    path.closeSubpath()
    return path
}

struct Route {
    let bounds: CGRect
    let mask: Path
    let phase: CGFloat
    let windows: [ClosedRange<CGFloat>]
    let scale: CGFloat
    let level: CGFloat

    init(_ panes: [Pane], phase: CGFloat) {
        self.phase = phase
        var frame = CGRect.null
        var path = Path()
        for p in panes {
            frame = frame.union(p.rect)
            path.addPath(p.path)
        }
        bounds = frame
        mask = path
        let unit = max(0.01, min(frame.height / 65, frame.width / 61))
        scale = unit
        level = (frame.height - 65 * unit) * 0.52
        windows = panes.map { pane in
            let left = (pane.rect.minX - frame.minX) / unit
            return left...(left + pane.rect.width / unit)
        }
    }

    // Fade a passing silhouette before the joinery could leave only a thin slice.
    func visibility(at x: CGFloat, radius: CGFloat) -> Double {
        guard let window = windows.first(where: { $0.contains(x) }) else { return 0 }
        let margin = min(x - window.lowerBound, window.upperBound - x)
        return min(1, max(0, (margin - radius - 2) / 7))
    }

    // Draw in a 65-point-high landscape, always with the horizon horizontal.
    func draw(_ context: GraphicsContext, _ light: Daylight, _ time: Double) {
        guard scale > 0 else { return }
        var g = context
        g.clip(to: mask)
        let width = bounds.width / scale
        if level > 0 {
            g.fill(Path(CGRect(x: bounds.minX, y: bounds.minY + level + 63 * scale,
                               width: bounds.width, height: level + 4 * scale)), with: .color(light.bank))
        }
        g.translateBy(x: bounds.minX, y: bounds.minY + level)
        g.scaleBy(x: scale, y: scale)

        func repeatLayer(_ speed: Double, _ period: Double, _ paint: (inout GraphicsContext, CGFloat) -> Void) {
            var offset = Journey.origin(time, speed: speed, period: period, phase: phase)
            while offset < width {
                var layer = g
                layer.translateBy(x: offset, y: 0)
                paint(&layer, offset)
                offset += period
            }
        }
        repeatLayer(Journey.mountains, 308) { ctx, _ in
            ctx.fill(Self.range, with: .color(light.peaks))
            ctx.fill(Self.ice, with: .color(light.snow))
        }
        repeatLayer(Journey.hills, 222) { ctx, _ in
            ctx.fill(Self.hills, with: .color(light.foothills))
        }
        repeatLayer(Journey.grass, 270) { ctx, _ in
            ctx.fill(Self.grass, with: .color(light.pasture))
        }
        repeatLayer(Journey.corn, 208) { ctx, _ in
            ctx.fill(Self.corn, with: .color(light.wheat))
        }
        repeatLayer(Journey.trees, 239) { ctx, x in
            ctx.fill(Self.front, with: .color(light.bank))
            for (pos, size) in Self.orchard {
                let center = x + pos
                if center < -10 || center > width + 10 { continue }
                let alpha = visibility(at: center, radius: size * 9)
                if alpha == 0 { continue }
                var tree = ctx
                tree.opacity = alpha
                tree.translateBy(x: pos, y: 56)
                tree.scaleBy(x: size, y: size)
                tree.fill(Self.trunk, with: .color(ink(0x281923)))
                tree.fill(Self.crown, with: .color(light.shade))
                tree.fill(Self.sunny, with: .color(light.leaves))
            }
        }
        repeatLayer(Journey.rail, 394) { ctx, x in
            let center = x + 79
            guard let window = windows.first(where: { $0.contains(center) }) else { return }
            let k = min(1, (window.upperBound - window.lowerBound) / 99)
            let alpha = visibility(at: center, radius: 27 * k)
            if alpha > 0 {
                ctx.opacity = alpha
                ctx.translateBy(x: 79, y: 63)
                ctx.scaleBy(x: k, y: k)
                ctx.fill(Self.rail, with: .color(light.fence))
            }
        }
    }

    static let range = polygon([(-1,35),(16,25),(23,26),(44,11),(64,27),(75,25),(93,35),
                                (112,23),(126,26),(150,15),(175,32),(196,23),(211,28),
                                (234,9),(257,27),(273,22),(295,30),(309,35),(309,65),(-1,65)])
    static let ice: Path = {
        var path = polygon([(27,23),(44,11),(57,21.4),(47,18),(42,22),(42,17),(36,21),(35,19)])
        path.addPath(polygon([(135,22),(150,15),(163,24),(151,20),(149,23),(146,19)]))
        path.addPath(polygon([(219,21.5),(234,9),(252,23),(238,17),(235,22),(231,16),(228,20)]))
        return path
    }()
    static let hills = polygon([(-1,40),(21,34),(34,35),(59,26),(88,33),(122,41),(138,34),
                                (156,36),(182,28),(206,33),(223,40),(223,65),(-1,65)])
    static func meadow(_ span: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: -1, y: y))
        p.addCurve(to: CGPoint(x: span+1, y: y), control1: CGPoint(x: span * 0.35, y: a),
                   control2: CGPoint(x: span * 0.68, y: b))
        p.addLine(to: CGPoint(x: span+1, y: 66))
        p.addLine(to: CGPoint(x: -1, y: 66))
        p.closeSubpath()
        return p
    }
    static let grass = meadow(270, 39, 20, 58)
    static let corn = meadow(208, 47, 66, 28)
    static let front = meadow(239, 54, 34, 74)
    static let orchard: [(CGFloat,CGFloat)] = [(18,0.8),(38,1.12),(105,0.67),(162,0.94),(179,0.66)]
    static let trunk = polygon([(-1.7,0),(-1,-16),(1,-16),(1.7,0)])
    static let crown: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 0,y: -36))
        p.addCurve(to: CGPoint(x: 0,y: -9),control1: CGPoint(x: -6,y: -36),control2: CGPoint(x: -17,y: -8))
        p.addCurve(to: CGPoint(x: 0,y: -36),control1: CGPoint(x: 17,y: -8),control2: CGPoint(x: 6,y: -36))
        return p
    }()
    static let sunny: Path = {
        var p = Path()
        p.move(to: CGPoint(x: 0,y: -36))
        p.addCurve(to: CGPoint(x: -3,y: -11),control1: CGPoint(x: -6,y: -36),control2: CGPoint(x: -15,y: -12))
        p.addQuadCurve(to: CGPoint(x: 0,y: -36),control: CGPoint(x: -6,y: -24))
        return p
    }()
    static let rail: Path = {
        var p = Path()
        p.addRect(CGRect(x: -27,y: -9,width: 54,height: 2.6))
        p.addRect(CGRect(x: -27,y: -3,width: 54,height: 2.6))
        for x in [-24,-2,20] {
            p.addRoundedRect(in: CGRect(x: x,y: -13,width: 4,height: 14),cornerSize: CGSize(width: 2,height: 2))
        }
        return p
    }()
}
