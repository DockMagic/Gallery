import DockMagicKit
import SwiftUI

struct PhosphorTerminalSkin: DockSkin {
    let id = "phosphor-terminal"
    let name = "Phosphor Terminal"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: CRT.green.opacity(0.09),
                   pressed: CRT.green.opacity(0.16), selected: CRT.green.opacity(0.11),
                   text: CRT.mint, secondaryText: CRT.secondary, separator: CRT.green.opacity(0.5))
    }

    func background(_ c: SkinContext) -> some View { Screen(c: c) }
}

enum CRT {
    static let mint = Color(red: 0.65, green: 1, blue: 0.82)
    static let secondary = Color(red: 0.39, green: 0.91, blue: 0.65)
    static let green = Color(red: 0.19, green: 1, blue: 0.55)
    static let center = Color(red: 0.025, green: 0.145, blue: 0.092)
    static let black = Color(red: 0.003, green: 0.035, blue: 0.025)

    static func blink(_ time: Double) -> Bool {
        time.truncatingRemainder(dividingBy: 1.5) < 0.875
    }

    static func sweep(_ time: Double) -> Double? {
        let phase = time.truncatingRemainder(dividingBy: 9)
        return phase < 4 ? phase / 4 : nil
    }

    static func typed(_ value: Double) -> Double {
        (min(1, max(0, value)) * 6).rounded(.up) / 6
    }

    // Find a clear rectangle in a horizontal strip, preferring the control end.
    static func gap(size: CGSize, blocked: [CGRect], rows: [CGFloat]) -> CGRect? {
        for y in rows {
            let strip = CGRect(x: 1, y: y-4, width: size.width-2, height: 8)
            guard strip.minY >= 0, strip.maxY <= size.height else { continue }
            var start = strip.minX
            var end = strip.maxX
            for r in blocked.filter({ strip.intersects($0) }).sorted(by: { $0.maxX > $1.maxX }) {
                if end - r.maxX >= 13 {
                    start = r.maxX
                    break
                }
                end = min(end, r.minX)
            }
            if end - start >= 13 {
                return CGRect(x: (start+end-11)/2, y: y-3.5, width: 11, height: 7)
            }
        }
        return nil
    }
}

private struct Screen: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }

    var body: some View {
        let size = c.size
        let bounds = CGRect(origin: .zero, size: size)
        let rows = side ? [c.pinButton?.midY ?? 9, c.addButton?.midY ?? size.height-10, size.height/2]
                        : [size.height/2, size.height/4, size.height*0.75]
        let prompt = CRT.gap(size: size, blocked: c.occupied + [c.separator].compactMap { $0 }, rows: rows)
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                let start = CGPoint(x: 0, y: 0)
                let end = CGPoint(x: side ? size.width : 0, y: side ? 0 : size.height)
                g.fill(Path(bounds), with: .linearGradient(Gradient(colors: [CRT.black, CRT.center, CRT.black]), startPoint: start, endPoint: end))
                var raster = Path()
                for y in stride(from: 1.0, to: size.height, by: 3) {
                    raster.addRect(CGRect(x: 0, y: y, width: size.width, height: 0.65))
                }
                g.fill(raster, with: .color(CRT.green.opacity(0.056)))
                g.stroke(Path(bounds.insetBy(dx: 0.5, dy: 0.5)), with: .color(CRT.green.opacity(0.32)), lineWidth: 1)
                for (i, tile) in c.tiles.enumerated() {
                    frameTile(&g, tile, active: i == c.hoveredIndex || i == c.pressedIndex)
                }
                if let p = prompt {
                    var chevron = Path()
                    chevron.move(to: CGPoint(x: p.minX, y: p.minY+1))
                    chevron.addLine(to: CGPoint(x: p.minX+3, y: p.midY))
                    chevron.addLine(to: CGPoint(x: p.minX, y: p.maxY-1))
                    g.stroke(chevron, with: .color(CRT.mint), lineWidth: 1.4)
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = rule(c.tiles[i])
                let active = c.pressedIndex == i || c.hoveredIndex == i
                Selection(progress: active ? 1 : 0)
                    .frame(width: r.width, height: r.height)
                    .position(x: r.midX, y: r.midY)
                    .animation(reduce ? nil : .linear(duration: active ? 0.16 : 0.07), value: active)
            }
            DMAnimation(c, fps: 8) { time in
                Canvas { g, _ in
                    if let p = prompt, reduce || CRT.blink(time) {
                        g.fill(Path(CGRect(x: p.maxX-5, y: p.minY, width: 5, height: 7)), with: .color(CRT.mint))
                    }
                    if !reduce, let phase = CRT.sweep(time) {
                        let h = max(13, size.height * 0.14)
                        let y = phase * (size.height+h) - h
                        let band = CGRect(x: 0, y: y, width: size.width, height: h)
                        let glow = Gradient(colors: [.clear, CRT.green.opacity(0.052), .clear])
                        g.fill(Path(band), with: .linearGradient(glow, startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: y+h)))
                    }
                }
            }
        }.frame(width: size.width, height: size.height).clipped()
    }

    func rule(_ tile: CGRect) -> CGRect {
        let pad = min(6, tile.width/5)
        return CGRect(x: tile.minX+pad, y: tile.maxY+0.5, width: tile.width-2*pad, height: 2)
    }

    func frameTile(_ g: inout GraphicsContext, _ tile: CGRect, active: Bool) {
        var pen = g
        pen.translateBy(x: tile.midX, y: tile.midY)
        let x = tile.width/2
        let y = tile.height/2
        let ink = active ? CRT.mint : CRT.green.opacity(0.78)
        for direction: CGFloat in [-1, 1] {
            var edge = pen
            edge.scaleBy(x: direction, y: 1)
            let offset: CGFloat = side ? 1.25 : 1.5
            var bracket = Path()
            bracket.move(to: CGPoint(x: x-3, y: -y-1))
            bracket.addLine(to: CGPoint(x: x+offset, y: -y-1))
            bracket.addLine(to: CGPoint(x: x+offset, y: y+1))
            bracket.addLine(to: CGPoint(x: x-3, y: y+1))
            edge.stroke(bracket, with: .color(ink.opacity(0.66)), lineWidth: 1)
            let cx = side ? x+offset : x-3
            let cy = side ? 0 : -y-1
            var plus = Path()
            plus.addRect(CGRect(x: cx-2, y: cy-0.5, width: 4, height: 1))
            plus.addRect(CGRect(x: cx-0.5, y: cy-2, width: 1, height: 4))
            edge.fill(plus, with: .color(ink))
        }
        let r = rule(tile)
        var line = Path()
        line.move(to: CGPoint(x: r.minX, y: r.midY))
        line.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        g.stroke(line, with: .color(CRT.green.opacity(0.42)), style: StrokeStyle(lineWidth: 1, dash: [3,2]))
    }
}

private struct Selection: View, Animatable {
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Rectangle().fill(CRT.green).scaleEffect(x: CRT.typed(progress), anchor: .leading)
    }
}
