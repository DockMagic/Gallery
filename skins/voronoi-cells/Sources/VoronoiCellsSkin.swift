import DockMagicKit
import SwiftUI

struct VoronoiCellsSkin: DockSkin {
    let id = "voronoi-cells"
    let name = "Voronoi Cells"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear, selected: .white.opacity(0.06),
                   text: .white, secondaryText: Color(red: 0.85, green: 0.91, blue: 0.95),
                   separator: Color(red: 0.74, green: 0.83, blue: 0.88))
    }

    func background(_ c: SkinContext) -> some View { VoronoiCellsSkinBackground(c: c) }
}

struct Wash {
    let frame: CGRect
    let start: Double
    var end: Double?
    static let drainDuration = 0.90

    static func moved(_ active: [Wash], to target: CGRect?, at now: Double) -> [Wash] {
        // Retain only a short fading trail when the pointer crosses multiple tiles.
        var result: [Wash] = active.suffix(3).compactMap { w in
            let end = w.end ?? now
            guard now - end < drainDuration else { return nil }
            return Wash(frame: w.frame, start: w.start, end: end)
        }
        if let target { result.append(Wash(frame: target, start: now)) }
        return result
    }

    static func ease(_ x: Double) -> Double {
        let u = min(1, max(0, x))
        return u * u * (3 - 2 * u)
    }

    func amount(_ arrival: Mosaic.Arrival?, now: Double) -> Double {
        guard let arrival, arrival.strength > 0 else { return 0 }
        let delay = min(0.76, Double(arrival.hop) * 0.068)
        let peak = Self.ease(((end ?? now) - start - delay + 0.20) / 0.26)
        let fade = end.map { Self.ease((now - $0 - delay * 0.45) / 0.52) } ?? 0
        return peak * (1 - fade) * arrival.strength
    }
}

struct Slate {
    static let tones = [0x2d455a, 0x384f61, 0x223547, 0x405869, 0x2e4457, 0x1d3042,
                        0x536d7f, 0x2a3d50, 0x226b73, 0x43888a, 0x956951, 0x344d62, 0x23384a]
    static let warm = [0xffbc80, 0xf39862, 0xd87047, 0xffcf99, 0xdf8456, 0xf6a064]
    static let plate = color(0x111f2c)
    static func color(_ hex: Int, to target: Int = 0, amount: Double = 0) -> Color {
        func channel(_ shift: Int) -> Double {
            let a = Double((hex >> shift) & 255)
            let b = Double((target >> shift) & 255)
            return (a + amount * (b - a)) / 255
        }
        return Color(red: channel(16), green: channel(8), blue: channel(0))
    }
}

struct VoronoiCellsSkinBackground: View {
    let c: SkinContext
    @State private var washes: [Wash]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func target(_ c: SkinContext) -> CGRect? {
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default:
            guard let index = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(index) else { return nil }
            return c.tiles[index]
        }
    }

    init(c: SkinContext) {
        self.c = c
        _washes = State(initialValue: Self.target(c).map { [Wash(frame: $0, start: -1)] } ?? [])
    }

    var body: some View {
        let target = Self.target(c)
        let pressed = c.pressedIndex != nil || c.pressedControl != nil
        ZStack {
            Slate.color(0x1a2e3d)
            DMAnimation(c, fps: 8) { t in
                let now = Date.timeIntervalSinceReferenceDate
                let live = reduceMotion ? target.map { [Wash(frame: $0, start: -1)] } ?? [] : washes
                Canvas { g, size in
                    drawMosaic(&g, size: size, time: t, washes: live, now: now)
                }
            }
            Canvas { g, size in
                for f in c.tiles {
                    let inset = min(4.4, min(f.width, f.height) * 0.091)
                    let radius = min(10, min(f.width, f.height) * 0.21)
                    let along = min(2.6, inset)
                    let core = f.insetBy(dx: c.edge == .bottom ? along : inset,
                                         dy: c.edge == .bottom ? inset : along)
                    let shape = Path(roundedRect: core, cornerRadius: radius)
                    g.fill(Path(roundedRect: f, cornerRadius: radius + inset), with: .color(Slate.plate.opacity(0.38)))
                    g.fill(shape, with: .color(pressed && f == target ? Slate.color(0x472d26) : Slate.plate))
                }
                for f in [c.addButton, c.settingsButton, c.pinButton].compactMap({ $0 }) {
                    let plate = Path(roundedRect: f.insetBy(dx: -0.6, dy: -0.6), cornerRadius: f.height * 0.26)
                    g.fill(plate, with: .color(target == f ? Slate.color(pressed ? 0x703e29 : 0x553328) : Slate.plate))
                }
                if let f = c.separator {
                    g.fill(Path(roundedRect: f.insetBy(dx: -1.8, dy: -1.8), cornerRadius: 2), with: .color(Slate.plate))
                }
                let frame = CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5)
                g.stroke(Path(roundedRect: frame, cornerRadius: 12.5), with: .color(.white.opacity(0.35)), lineWidth: 1)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .circular))
        .onChange(of: target) { _, next in
            washes = Wash.moved(washes, to: next, at: Date.timeIntervalSinceReferenceDate)
        }
    }

    private func drawMosaic(_ g: inout GraphicsContext, size: CGSize, time: Double,
                            washes live: [Wash], now: Double) {
        guard size.width > 0, size.height > 0 else { return }
        let mesh = Mosaic(size: size, time: time)
        var heat = [Double](repeating: 0, count: mesh.facets.count)
        for w in live where now - (w.end ?? now) < Wash.drainDuration {
            let wave = mesh.wave(from: w.frame)
            for i in heat.indices {
                heat[i] = max(heat[i], w.amount(wave[i], now: now))
            }
        }
        // Batch settled cells into one path per colour. Only the advancing
        // and receding fronts need individually interpolated fills.
        let palette = Slate.tones + Slate.warm
        var fills = Array(repeating: Path(), count: palette.count)
        var seams = Path()
        for (i, facet) in mesh.facets.enumerated() {
            let value = Mosaic.noise(2911 + i)
            let tone = Int(value * Double(Slate.tones.count))
            let warm = Int(value * Double(Slate.warm.count))
            if heat[i] == 0 {
                facet.trace(into: &fills[tone])
            } else if heat[i] == 1 {
                facet.trace(into: &fills[Slate.tones.count + warm])
            } else {
                var path = Path()
                facet.trace(into: &path)
                let color = Slate.color(Slate.tones[tone], to: Slate.warm[warm], amount: heat[i])
                g.fill(path, with: .color(color))
                seams.addPath(path)
            }
        }
        for (i, path) in fills.enumerated() where !path.isEmpty {
            g.fill(path, with: .color(Slate.color(palette[i])))
            seams.addPath(path)
        }
        g.stroke(seams, with: .color(Slate.color(0xd4ecf4).opacity(0.86)),
                 style: StrokeStyle(lineWidth: 0.68, lineJoin: .round))
    }
}

private extension Facet {
    func trace(into path: inout Path) {
        for (j, vertex) in corners.enumerated() {
            let pt = CGPoint(x: vertex.point.x, y: vertex.point.y)
            if j == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
    }
}
