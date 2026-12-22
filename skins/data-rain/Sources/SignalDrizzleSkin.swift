import DockMagicKit
import SwiftUI

struct SignalDrizzleSkin: DockSkin {
    let id = "signal-drizzle"
    let name = "Signal Drizzle"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 15) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: Rain.mint.opacity(0.135),
                   pressed: Rain.mint.opacity(0.21), selected: Rain.lilac.opacity(0.17),
                   text: .white, secondaryText: .white.opacity(0.83),
                   separator: Rain.lilac.opacity(0.46))
    }
    func background(_ c: SkinContext) -> some View { DrizzleView(c: c) }
}

enum Rain {
    static let mint = Color(red: 0.29, green: 0.96, blue: 0.88)
    static let lilac = Color(red: 0.68, green: 0.55, blue: 1)
    static let ink = Color(red: 0.059, green: 0.064, blue: 0.185)
    static func lanes(_ size: CGSize, _ occupied: [CGRect]) -> [CGFloat] {
        guard size.width > 5 else { return [] }
        var points: [CGFloat] = [2, size.width - 2]
        let frames = occupied.sorted { $0.minX < $1.minX }
        for (a,b) in zip(frames, frames.dropFirst()) where b.minX - a.maxX >= 2 {
            points.append((a.maxX + b.minX) / 2)
        }
        for x in stride(from: CGFloat(8), to: size.width - 4, by: 7)
            where !points.contains(where: { abs(x - $0) < 4 }) {
            points.append(x)
        }
        return points
    }
    // Fade only the marks, leaving one continuous indigo surface.
    static func visibility(_ x: CGFloat, _ y: CGFloat, _ frames: [CGRect]) -> Double {
        var depth: CGFloat = 0
        for r in frames {
            depth = max(depth, min(x - r.minX, r.maxX - x, y - r.minY, r.maxY - y))
        }
        let t = min(1, Double(depth) / 4.5)
        return 1 - 0.74 * t * t * (3 - 2 * t)
    }
    static func band(_ tiles: [CGRect], _ index: Int, _ height: CGFloat) -> Range<CGFloat> {
        let top = index == 0 ? 0 : (tiles[index-1].maxY + tiles[index].minY)/2
        let bottom = index+1 == tiles.count ? height : (tiles[index].maxY + tiles[index+1].minY)/2
        return top..<max(top, bottom)
    }
    static func cycle(_ position: Double, _ length: Double) -> Double {
        position - floor(position / length) * length
    }
    static func fade(_ y: Double, _ height: Double) -> Double {
        min(1, max(0, y / max(1, height)))
    }
    static func speed(_ i: Int) -> Double { 6 + Double(i * 17 % 13) * 0.42 }
    static func reach(_ width: Double, _ phase: Double) -> Double {
        max(0, width - 8) * (0.52 + 0.48 * phase * (2 - phase))
    }
}

// Retain the extra travel on exit so drops never jump back to their old positions.
final class RainClock {
    private var last: Double?
    private var offsets: [Int: Double] = [:]
    func tick(_ time: Double, active: Int?) -> Double {
        let dt = min(0.25, max(0, time - (last ?? time)))
        last = time
        guard let active else { return 0 }
        offsets[active, default: 0] += dt * 0.38
        return offsets[active] ?? 0
    }
    func extra(_ i: Int) -> Double { offsets[i] ?? 0 }
}

struct DrizzleView: View {
    let c: SkinContext
    @State private var clock = RainClock()
    var body: some View {
        let lanes = Rain.lanes(c.size, c.occupied)
        let occupied = c.occupied
        let crossings = lanes.map { x in occupied.filter { x >= $0.minX && x <= $0.maxX } }
        let active = c.pressedIndex ?? c.hoveredIndex
        let target = active.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        ZStack {
            LinearGradient(colors: [Color(red: 0.065, green: 0.12, blue: 0.235), Rain.ink,
                                    Color(red: 0.146, green: 0.085, blue: 0.294)],
                           startPoint: .top, endPoint: .bottom)
            DMAnimation(c, fps: 8) { time in
                Canvas { ctx, size in
                    let extra = clock.tick(time, active: active)
                    if c.edge == .bottom || c.tiles.isEmpty {
                        for (i,x) in lanes.enumerated() {
                            let lane = c.tiles.firstIndex { x >= $0.minX - 3 && x <= $0.maxX + 3 }
                            let offset = lane.map { clock.extra($0) } ?? 0
                            stream(&ctx, x, i, crossings[i], 0..<size.height, time + offset)
                        }
                    } else {
                        for k in c.tiles.indices {
                            let band = Rain.band(c.tiles, k, size.height)
                            for (i,x) in lanes.enumerated() {
                                stream(&ctx, x, i, crossings[i], band, time + clock.extra(k))
                            }
                        }
                    }
                    if let target { ripple(&ctx, target, extra) }
                }
            }
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(LinearGradient(colors: [Rain.mint.opacity(0.52), Rain.lilac.opacity(0.56)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        }
    }

    func stream(_ ctx: inout GraphicsContext, _ x: CGFloat, _ i: Int, _ frames: [CGRect], _ band: Range<CGFloat>, _ time: Double) {
        let pitch = 5.0 + Double(i % 3) * 0.65
        let period = pitch * Double(6 + i % 3)
        let start = band.lowerBound + Rain.cycle(time * Rain.speed(i) + Double(i * 31) - band.lowerBound, period)
        let height = c.size.height

        for head in stride(from: start, to: band.upperBound + period, by: period) {
            for n in 0..<(5 + i % 3) {
                let y = head - Double(n) * pitch
                guard band.contains(y) else { continue }
                let visibility = Rain.visibility(x, y, frames)
                let width = (i % 3 == 0 ? 1.45 : 1.2) + visibility * 0.65
                let length = n == 1 || (n == 4 && i % 2 == 0) ? 3.5 + visibility : width
                let dot = CGRect(x: x - width/2, y: y - length/2, width: width, height: length)
                let p = Rain.fade(y, height)
                let tint = Color(red: 0.24 + 0.41*p, green: 0.98 - 0.48*p, blue: 0.87 + 0.13*p)
                let opacity = visibility * (0.98 - Double(n) * 0.095) * (i % 4 == 1 ? 0.85 : 1)
                ctx.fill(Path(roundedRect: dot, cornerRadius: width/2), with: .color(tint.opacity(opacity)))
            }
        }
    }

    func ripple(_ ctx: inout GraphicsContext, _ tile: CGRect, _ time: Double) {
        let phase = Rain.cycle(time, 1.14) / 1.14
        let y = min(c.size.height - 2, tile.maxY - 1)
        let center = tile.midX
        // A leading bead meets the persistent pool as the next wave starts.
        let dropY = y - min(36, tile.height - 3) * (1 - phase)
        for n in 0..<3 {
            let py = dropY - Double(n) * 4
            guard py > tile.minY + 1 else { continue }
            let alpha = (0.31 - Double(n) * 0.09) * min(1, phase * 6)
            ctx.fill(Path(ellipseIn: CGRect(x: center-0.8, y: py-0.8, width: 1.6, height: 1.6)),
                     with: .color(Rain.mint.opacity(alpha)))
        }
        for j in 0...2 {
            let radius = Rain.reach(tile.width, j == 2 ? phase : 1) / 2
            let h = [8.0, 3.0, 1.25][j]
            let a = [0.12, 0.32, 0.94 * (1 - phase * phase)][j]
            let shape = CGRect(x: center-radius, y: y-h/2, width: 2*radius, height: h)
            ctx.fill(Path(ellipseIn: shape), with: .linearGradient(
                Gradient(colors: [Rain.lilac.opacity(0), Rain.lilac.opacity(a*0.7), Rain.mint.opacity(a),
                                   Rain.lilac.opacity(a*0.7), Rain.lilac.opacity(0)]),
                startPoint: CGPoint(x: shape.minX, y: y), endPoint: CGPoint(x: shape.maxX, y: y)))
        }
    }
}
