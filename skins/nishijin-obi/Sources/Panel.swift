import SwiftUI

struct Panel: View, Animatable {
    let loom: Loom
    let tile: CGRect
    var tie: CGFloat
    let pressed: Bool
    var animatableData: CGFloat {
        get { tie }
        set { tie = newValue }
    }
    var body: some View {
        Canvas { g, _ in
            let m = PanelCut(loom: loom, tile: tile)
            if tie > 0 {
                var halo = g
                halo.translateBy(x: 2 - tile.minX, y: 0)
                halo.opacity = tie
                halo.blendMode = .plusLighter
                let gold = loom.weave.lattice(from: tile.minX, to: tile.maxX)
                halo.stroke(gold, with: .color(silk(0xFFE197, 0.77)), lineWidth: loom.weave.pitch * 0.19)
            }
            g.translateBy(x: 2, y: 0)
            drawFold(&g, m)
            for right in [false, true] {
                var side = g
                if right {
                    side.translateBy(x: tile.width, y: 0)
                    side.scaleBy(x: -1, y: 1)
                }
                wrap(&side, m)
            }
            let knot = m.knot(tie)
            if knot > 0 {
                g.translateBy(x: tile.width / 2, y: m.top * 0.57)
                let k = m.knotScale
                g.scaleBy(x: k * (pressed ? 0.83 : 1), y: k * (pressed ? 0.83 : 0.91))
                flatKnot(&g, progress: knot)
            }
        }
    }

    func drawFold(_ g: inout GraphicsContext, _ m: PanelCut) {
        let u = m.u
        let w = tile.width
        let h = loom.depth
        let b = m.top
        let outer = CGRect(x: 1.8 * u, y: b, width: w - 3.6 * u, height: h - 2 * b)
        let panel = Path(roundedRect: outer, cornerRadius: 3 * u)
        g.stroke(panel.offsetBy(dx: 0, dy: 1.3 * u), with: .color(silk(0x020717, 0.66)), lineWidth: 4 * u)
        g.stroke(panel, with: .color(silk(0x050D20)), lineWidth: 3 * u)
        g.fill(panel, with: dye([0x030A19, 0x182E53, 0x102142, 0x0B1B37, 0x122443, 0x040D21], 0, b, 0, h - b))
        if pressed { g.fill(panel, with: .color(silk(0x030813, 0.48))) }
        for bottom in [false, true] {
            var f = g
            if bottom {
                f.translateBy(x: w, y: h)
                f.scaleBy(x: -1, y: -1)
            }
            let edge = Path(CGRect(x: 1.5 * u, y: b - u, width: w - 3 * u, height: 4.5 * u))
            let tones = bottom ? [0x6D3919, 0xD8A049, 0xFFE39A, 0xA56F32, 0x1C1821] :
                                  [0xB48340, 0xFFF0A9, 0xE6B85C, 0x955C26, 0x3D2A22]
            f.fill(edge, with: dye(tones, 0, b - u, 0, b + 3.5 * u))
            // Interrupted reflections along the spun metal hem.
            var sheen = f
            sheen.clip(to: edge)
            let shine = Gradient(colors: [silk(0x5A2307, 0.35), silk(0xFFEBAC, 0.35), .clear, silk(0x623114, 0.30)])
            sheen.fill(edge, with: .linearGradient(shine,
                       startPoint: CGPoint(x: 0, y: b), endPoint: CGPoint(x: 62 * u, y: b + 8 * u), options: .mirror))
            var twists = Path()
            for i in 0..<Int(w / (2.4 * u)) {
                let x = CGFloat(i) * 2.4 * u
                twists.addPath(line(x, b + 2.5 * u, x + 1.7 * u, b - u))
            }
            f.stroke(twists, with: .color(silk(0x552908, 0.48)), lineWidth: 0.65 * u)
            if tie > 0 { f.fill(edge, with: .color(silk(0xFFF0AC, 0.47 * tie))) }
            if loom.turn == 0 {
                f.stroke(line(3 * u, b + 4.6 * u, w - 3 * u, b + 4.6 * u), with: .color(silk(0xFFDF97, 0.55)), lineWidth: 0.86 * u)
            }
            f.stroke(line(3 * u, b + 5.6 * u, w - 3 * u, b + 5.6 * u), with: .color(silk(0x03091B)), lineWidth: u)
            // The silk doubles back under the binding.
            for right in [false, true] {
                var corner = f
                if right {
                    corner.translateBy(x: w, y: 0)
                    corner.scaleBy(x: -1, y: 1)
                }
                let a = min(w / 4, 13 * u)
                let fold = shape([(0, b + 3.5 * u), (a, b + 3.5 * u), (0, b + 3.5 * u + a)])
                corner.fill(fold, with: dye([0x5A7293, 0x142746, 0x051024], 0, b, 0, b + a))
                corner.stroke(line(0, b + 3.5 * u + a, a, b + 3.5 * u), with: .color(silk(0xFFDB80, 0.82)), lineWidth: 1.35 * u)
            }
        }
    }

    func wrap(_ g: inout GraphicsContext, _ m: PanelCut) {
        let u = m.u
        let x = m.outer
        let b = m.top
        let w = m.braid
        let end = loom.depth - b + 1.6 * u
        let t = m.travel(tie)
        let y = b - 1.6 * u - (b * 0.43 - 1.6 * u) * t
        let long = (tile.width / 2 - x) * t
        if t > 0 {
            var run = g
            run.translateBy(x: x, y: y)
            run.rotate(by: .degrees(-90))
            let band = w * 0.82
            braid(&run, x: -band / 2, y: 0, width: band, length: max(long, w), shift: t * 9 * u)
        }
        let start = y - t * w * 0.41
        braid(&g, x: x, y: start, width: w, length: end - start, shift: -t * 9 * u)
        let peak = start + w
        let corner = shape([(x, start), (x + w, start), (x + w, peak)])
        g.fill(corner, with: dye([0xFFBD6C, 0xEA5931, 0x8A2016], x + w, start, x, peak))
        g.stroke(line(x, start, x + w, peak), with: .color(silk(0x631819)), lineWidth: u)
        g.stroke(line(x, end - w, x + w, end), with: .color(silk(0xFFBA64)), lineWidth: 1.45 * u)
    }

    // Two banks of diagonal strands meet down the centre of each flat braid.
    func braid(_ g: inout GraphicsContext, x: CGFloat, y: CGFloat, width w: CGFloat, length l: CGFloat, shift: CGFloat) {
        let rect = CGRect(x: x, y: y, width: w, height: l)
        let band = Path(roundedRect: rect, cornerRadius: w * 0.18)
        g.stroke(band, with: .color(silk(0x210819, 0.9)), lineWidth: w * 0.29)
        g.fill(band, with: dye([0x782015, 0xFF9250, 0xE5441C, 0xF9652A, 0xB02B14, 0x681318], x, 0, x + w, 0))
        var strands = g
        strands.clip(to: band)
        let step = w * 0.70
        let center = rect.midX
        var dark = Path()
        var bright = Path()
        for i in -2...Int(l / step) + 2 {
            let p = y + CGFloat(i) * step + shift.truncatingRemainder(dividingBy: step)
            dark.move(to: CGPoint(x: x, y: p))
            dark.addLine(to: CGPoint(x: center, y: p + step * 0.65))
            dark.addLine(to: CGPoint(x: x + w, y: p))
            bright.addPath(line(x, p + step * 0.28, center, p + step * 0.93))
            bright.addPath(line(center, p + step * 0.93, x + w, p + step * 0.28))
        }
        strands.stroke(dark, with: .color(silk(0x711520, 0.78)), lineWidth: w * 0.17)
        strands.stroke(bright, with: .color(silk(0xFFCC7B, 0.93)), lineWidth: w * 0.14)
        strands.stroke(line(x + w * 0.14, y, x + w * 0.14, y + l), with: .color(silk(0xFFCD73, 0.72)), lineWidth: w * 0.1)
        strands.fill(Path(CGRect(x: x, y: y, width: w, height: l)), with: .color(silk(0xF5480A, 0.20 + tie * 0.09)))
        strands.fill(Path(CGRect(x: x, y: y + l - w * 0.54, width: w, height: w * 0.54)), with: dye([0xFF8B3E, 0xA32715, 0x48101B], 0, y + l - w * 0.54, 0, y + l))
    }

    func flatKnot(_ g: inout GraphicsContext, progress: CGFloat) {
        let bend = min(1, progress / 0.74)
        let tighten = max(0, (progress - 0.55) / 0.45)
        for sign in [1.0, -1.0] {
            var loop = g
            loop.scaleBy(x: sign, y: sign)
            loop.translateBy(x: -4 * (1 - tighten), y: 2 * (1 - bend))
            loop.scaleBy(x: 0.4 + 0.6 * bend, y: 0.23 + 0.77 * bend)
            loop.opacity = bend
            let turn = shape([(-3, -3), (-11, -6.4), (-16, -4.7), (-18, 1), (-13, 6), (-8, 6), (4, -1), (1, -5), (-10, 2), (-13, 0), (-11, -2), (-4, 1)])
            loop.stroke(turn, with: .color(silk(0x310C1D)), style: StrokeStyle(lineWidth: 2.3, lineJoin: .round))
            loop.fill(turn, with: dye([0xFFCE7B, 0xFF7434, 0xAC2717, 0xFF8042, 0xA31F0C], 0, -6, 0, 6))
            loop.stroke(line(-14, -3, -10, -4.4), with: .color(silk(0xFFE2A2)), lineWidth: 1.2)
            loop.stroke(line(-11, 4, -3, -0.6), with: .color(silk(0xFFCB74)), lineWidth: 1.1)
        }
        guard tighten > 0 else { return }
        g.rotate(by: .degrees(54 * (1 - tighten)))
        g.scaleBy(x: tighten, y: tighten)
        let cinch = shape([(-6, -4), (-1, -6.7), (6, 3.5), (0, 6.6)])
        g.stroke(cinch, with: .color(silk(0x5A1311)), lineWidth: 2)
        g.fill(cinch, with: dye([0xB23812, 0xFFAF54, 0xFF5620, 0xBC2317], 0, -6, 0, 6))
        g.stroke(line(-3.4, -5, 3, 5), with: .color(silk(0xFFE799)), lineWidth: 1.7)
    }
}

struct PanelCut {
    let u, top, outer, braid, knotScale: CGFloat
    init(loom: Loom, tile: CGRect) {
        let scale = loom.unit
        u = scale
        top = loom.border
        outer = loom.turn == 0 ? -min(1.25 * scale, 1.5) : 0.20 * scale
        braid = min(tile.width * 0.125, (loom.turn == 0 ? 6.15 : 7.6) * scale)
        knotScale = min(tile.width / 47, loom.border / 12.7)
    }

    func travel(_ t: CGFloat) -> CGFloat { min(1, t / 0.60) }
    func knot(_ t: CGFloat) -> CGFloat {
        let start: CGFloat = 0.56
        return min(1, max(0, (t - start) / (1 - start)))
    }
}
