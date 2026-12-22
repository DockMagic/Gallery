import DockMagicKit
import SwiftUI

struct FlowCurrentsSkin: DockSkin {
    let id = "flow-currents"
    let name = "Flow Currents"

    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Color.cyan.opacity(0.085), text: .white,
                   secondaryText: Color(red: 0.81, green: 0.90, blue: 0.97),
                   separator: Color(red: 0.43, green: 0.64, blue: 0.76))
    }

    func background(_ c: SkinContext) -> some View { CurrentsView(c: c) }
}

struct CurrentsView: View {
    let c: SkinContext
    @State private var wake = Wake()
    @Environment(\.accessibilityReduceMotion) private var still

    var target: CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: clock.date)
            let hour = Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60
            let palette = CurrentPalette(hour: hour)
            let side = c.edge != .bottom
            let stream = Stream(size: c.size, side: side, right: c.edge == .right,
                                pin: c.pinButton, controls: [c.addButton, c.settingsButton, c.separator].compactMap { $0 })
            ZStack {
                LinearGradient(colors: [Ink(0.028, 0.135, 0.212).color, Ink(0.012, 0.038, 0.107).color,
                                        Ink(0.048 + 0.042 * palette.light, 0.079, 0.178).color],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                DMAnimation(c, fps: 10) { t in
                    let swirls = wake.eddies(target: target, at: Date.timeIntervalSinceReferenceDate, still: still)
                    Canvas { context, _ in
                        guard stream.depth > 4, stream.span > 4 else { return }
                        context.clip(to: Path(stream.bounds))
                        drawWind(&context, stream, palette, t, swirls)
                        softenControls(&context, stream)
                        for e in swirls {
                            drawOrbit(&context, stream, e, palette, t, c.pressedIndex != nil)
                        }
                        // Protect corner labels as well as the middle of wide tiles.
                        for tile in c.tiles {
                            let pad = min(4, min(tile.width, tile.height) * 0.1)
                            let safe = tile.insetBy(dx: pad, dy: pad)
                            context.fill(Path(roundedRect: safe, cornerRadius: pad * 1.6),
                                         with: .color(Ink(0.012, 0.036, 0.102).color.opacity(0.28)))
                        }
                    }
                }
                if let control = c.pressedControl ?? c.hoveredControl {
                    let rect = control == .pin ? c.pinButton : (control == .settings ? c.settingsButton : c.addButton)
                    if let rect {
                        Circle().fill(.cyan.opacity(c.pressedControl == nil ? 0.16 : 0.27))
                            .frame(width: rect.width, height: rect.height)
                            .position(x: rect.midX, y: rect.midY)
                    }
                }
            }
        }
        .onChange(of: target) { old, _ in
            let now = Date.timeIntervalSinceReferenceDate
            let last = wake.eddies(target: old, at: now, still: still)
            wake = Wake(start: now, remnants: Array(last.filter { c.tiles.contains($0.frame) }.suffix(3)))
        }
    }

    private func drawWind(_ g: inout GraphicsContext, _ stream: Stream, _ palette: CurrentPalette,
                          _ time: Double, _ swirls: [Eddy]) {
        // Batch all trails by weight, dye and distance from the head.
        let paths = (0..<32).map { _ in CGMutablePath() }
        for trail in Trail.field.prefix(stream.count) {
            let length = stream.lengthScale * trail.extent
            let head = trail.head(in: stream, length: length, time: time)
            let base = (trail.accent ? 16 : 0) + trail.dye * 4
            var last = CGPoint.zero
            var mid = CGPoint.zero
            for j in 0...16 {
                let s = head - length * Double(16 - j) / 16
                let p = stream.position(of: trail, at: s, time: time, eddies: swirls)
                if j > 0 {
                    let path = paths[base + (j - 1) / 4]
                    if j % 4 == 1 { path.move(to: mid) }
                    mid = CGPoint(x: (p.x + last.x) / 2, y: (p.y + last.y) / 2)
                    path.addQuadCurve(to: mid, control: last)
                    if j == 16 { path.addLine(to: p) }
                } else {
                    mid = p
                }
                last = p
            }
        }
        for (i, path) in paths.enumerated() {
            let bright = i >= 16
            let alpha = [0.14, 0.39, 0.72, 1.0][i % 4] * (bright ? 1 : 0.81)
            let color = palette.strands[i / 4 % 4].color
            g.stroke(Path(path), with: .color(color.opacity(alpha)),
                     style: StrokeStyle(lineWidth: bright ? 1.12 : 0.76, lineCap: .round, lineJoin: .round))
        }
        let ink = Ink(0.014, 0.044, 0.117).color
        let shade = Gradient(stops: [
            .init(color: ink.opacity(0.04), location: 0),
            .init(color: ink.opacity(0.14), location: 0.09),
            .init(color: ink.opacity(0.61), location: 0.24),
            .init(color: ink.opacity(0.70), location: 0.5),
            .init(color: ink.opacity(0.61), location: 0.76),
            .init(color: ink.opacity(0.14), location: 0.91),
            .init(color: ink.opacity(0.04), location: 1)
        ])
        g.fill(Path(stream.bounds), with: .linearGradient(shade, startPoint: .zero,
                   endPoint: stream.side ? CGPoint(x: stream.depth, y: 0) : CGPoint(x: 0, y: stream.depth)))
    }

    private func softenControls(_ g: inout GraphicsContext, _ stream: Stream) {
        let navy = Ink(0.018, 0.064, 0.14).color
        if stream.side {
            // Fade into the two physical ends, independently of the pin and divider.
            let fade = Gradient(stops: [
                .init(color: navy, location: 0.04),
                .init(color: navy.opacity(0.83), location: 0.25),
                .init(color: navy.opacity(0.43), location: 0.5),
                .init(color: navy.opacity(0.12), location: 0.75),
                .init(color: navy.opacity(0), location: 1)
            ])
            for end in [0.0, stream.span] {
                let dy = end == 0 ? stream.fadeDistance : -stream.fadeDistance
                let band = CGRect(x: 0, y: min(end, end + dy), width: stream.depth, height: abs(dy))
                g.fill(Path(band.insetBy(dx: 0, dy: -1)), with: .linearGradient(fade, startPoint: CGPoint(x: 0, y: end),
                                                        endPoint: CGPoint(x: 0, y: end + dy)))
            }
        }
        // Feather the ink beneath each glyph so the same strands remain visible
        // between buttons and on both sides of the separator.
        for frame in [c.pinButton, c.addButton, c.settingsButton, c.separator].compactMap({ $0 }) {
            let center = CGPoint(x: frame.midX, y: frame.midY)
            let radius = max(frame.width, frame.height) * 0.95
            guard radius > 0 else { continue }
            let area = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
            let shade = Gradient(colors: [navy.opacity(0.52), navy.opacity(0.23), navy.opacity(0)])
            g.fill(Path(area), with: .radialGradient(shade, center: center, startRadius: radius * 0.25,
                                                    endRadius: radius))
        }
    }

    private func drawOrbit(_ g: inout GraphicsContext, _ stream: Stream, _ eddy: Eddy,
                           _ palette: CurrentPalette, _ time: Double, _ pressed: Bool) {
        let orbit = Orbit(frame: eddy.frame, bounds: stream.orbitBounds)
        let tint = palette.strands[0].color
        let glow = Path(roundedRect: eddy.frame, cornerRadius: orbit.radius * 0.88)
        g.fill(glow, with: .color(tint.opacity(eddy.strength * (pressed ? 0.19 : 0.10))))
        for i in 0..<13 {
            let f = Double(i)
            let color = palette.strands[[0, 1, 2, 0, 3, 0, 2, 1, 0, 3, 0, 2, 0][i]].color
            let front = f * 0.381966 + time * (0.055 + 0.009 * Double(i % 4))
            let length = 0.29 + 0.06 * Double(i % 4)
            let emphasis = i < 7
            for band in 0..<5 {
                var line = Path()
                for j in 0...8 {
                    let u = Double(8 * band + j) / 40
                    let turn = front - length * (1 - u)
                    let radius = 1 - (1 - u) * (emphasis ? 0.19 : 0.31) - 0.055 * (1 + sin(turn * 12.566 + f))
                    let p = orbit.point(turn: turn, scale: radius)
                    if j == 0 { line.move(to: p) } else { line.addLine(to: p) }
                }
                let opacity = [0.085, 0.22, 0.46, 0.80, 1][band] * eddy.strength * (emphasis ? 1 : 0.66)
                g.stroke(line, with: .color(color.opacity(opacity)),
                         style: StrokeStyle(lineWidth: emphasis ? 1.46 : 0.97, lineCap: .round, lineJoin: .round))
            }
        }
    }
}
