import DockMagicKit
import SwiftUI

struct ResonanceSkin: DockSkin {
    let id = "resonance"
    let name = "Resonance"

    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Color.white.opacity(0.32),
                   text: Plate.ink, secondaryText: Plate.label, separator: Plate.ink.opacity(0.65))
    }

    func background(_ c: SkinContext) -> some View { ResonanceBackground(c: c) }
}

enum Plate {
    static let ink = Color(red: 0.066, green: 0.09, blue: 0.115)
    static let label = Color(red: 0.135, green: 0.17, blue: 0.205)

    static func brush(_ g: inout GraphicsContext, size: CGSize, frames: [CGRect]) {
        let bounds = CGRect(origin: .zero, size: size)
        let horizontal = size.width > size.height
        let finish = Gradient(colors: [Color(white: 0.80), Color(white: 0.965),
            Color(red: 0.78, green: 0.81, blue: 0.84), Color(white: 0.94),
            Color(red: 0.75, green: 0.78, blue: 0.80)])
        let end = horizontal ? CGPoint(x: 3, y: size.height) : CGPoint(x: size.width, y: 3)
        g.fill(Path(bounds), with: .linearGradient(finish, startPoint: .zero, endPoint: end))
        var rng = Noise()
        for i in 0..<4 {
            var marks = Path()
            for _ in 0..<Int(size.width * size.height / 28) {
                let p = CGPoint(x: size.width * rng.unit(), y: size.height * rng.unit())
                marks.move(to: p)
                marks.addLine(to: CGPoint(x: p.x + rng.unit() * 100 + 8, y: p.y))
            }
            g.stroke(marks, with: .color(i.isMultiple(of: 2) ? ink.opacity(0.067) : .white.opacity(0.32)),
                     lineWidth: 0.44)
        }
        for r in frames {
            let button = min(r.width, r.height) < 34
            let radius = button ? min(r.width, r.height) / 2 : min(12, min(r.width, r.height) * 0.21)
            let lip = Path(roundedRect: r, cornerRadius: radius)
            g.fill(lip, with: .color(.white.opacity(button ? 0.55 : 0.20)))
            g.stroke(lip, with: .linearGradient(Gradient(colors: [.white, ink.opacity(0.26)]),
                    startPoint: r.origin, endPoint: CGPoint(x: r.minX, y: r.maxY)), lineWidth: 1.1)
        }
    }

    static func highlight(_ g: inout GraphicsContext, rect: CGRect, pressed: Bool) {
        let radius = min(12, min(rect.width, rect.height) * 0.25)
        g.fill(Path(roundedRect: rect, cornerRadius: radius),
               with: .color(pressed ? ink.opacity(0.08) : .white.opacity(0.57)))
    }
}

// A repeatable grain distribution keeps the plate still between mode changes.
struct Noise {
    var seed: UInt64 = 512341
    mutating func unit() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 32) / 4294967296
    }
    mutating func centered() -> Double { unit() * 2 - 1 }
}

struct ResonanceBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var migrating = false
    @State private var previous: Int?
    @State private var changed: Date?

    private func sand(_ layout: LayoutMap, at now: Date) -> some View {
        let phase = Phase(time: reduceMotion ? 0 : now.timeIntervalSince(start),
                          age: reduceMotion ? 2 : changed.map { now.timeIntervalSince($0) } ?? 2,
                          focus: c.pressedIndex ?? c.hoveredIndex, previous: previous)
        return SandView(map: layout, phase: phase, pressed: c.pressedIndex != nil).equatable()
    }

    var body: some View {
        let layout = LayoutMap(c)
        let focus = c.pressedIndex ?? c.hoveredIndex
        let button = c.pressedControl ?? c.hoveredControl
        let control = button == .add ? c.addButton : button == .settings ? c.settingsButton :
            button == .pin ? c.pinButton : nil
        ZStack {
            Canvas { g, size in
                Plate.brush(&g, size: size, frames: c.occupied)
                if let control {
                    Plate.highlight(&g, rect: control, pressed: c.pressedControl != nil)
                }
            }
            if !reduceMotion && (migrating || changed != nil) {
                DMAnimation(c, fps: changed == nil ? 8 : 12) { _ in sand(layout, at: Date()) }
            } else {
                sand(layout, at: Date())
            }
        }
        .onChange(of: focus) { old, _ in
            previous = old
            changed = reduceMotion ? nil : Date()
        }
        .task(id: changed) {
            guard let changed else { return }
            let remaining = Phase.duration + changed.timeIntervalSinceNow
            if remaining > 0 { try? await Task.sleep(for: .seconds(remaining)) }
            if !Task.isCancelled { self.changed = nil }
        }
        // Remove the animation view entirely while the sand is at rest.
        // Only wake at the two boundaries, even on long Docks.
        .task(id: reduceMotion) {
            migrating = false
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                let step = Phase.schedule(at: Date().timeIntervalSince(start))
                migrating = step.moving
                try? await Task.sleep(for: .seconds(step.delay))
            }
        }
    }
}

// Shallow relief carries the mode across the metal under the translucent
// faces. Only the free openings receive actual high-contrast grains.
extension Plate {
    static func relief(_ g: inout GraphicsContext, tile: CGRect, phase: Phase,
                       strength: Double, progress: Double, pressed: Bool) {
        let depth = min(tile.width, tile.height)
        let span = max(tile.width, tile.height)
        let cells = max(1, Int((span/depth).rounded()))
        let pitch = span/Double(cells)
        let blue = Color(red: 0.06, green: 0.24, blue: 0.34)
        var etching = Path()
        if strength < 1 {
            for i in 0..<cells {
                let offset = (Double(i)+0.5)*pitch
                let center = tile.width > tile.height
                    ? CGPoint(x:tile.minX+offset, y:tile.midY)
                    : CGPoint(x:tile.midX, y:tile.minY+offset)
                let w = (tile.width > tile.height ? pitch : depth) - 2
                let h = (tile.width > tile.height ? depth : pitch) - 2
                for branch in [-1.0,1.0] {
                    for j in 0...96 {
                        let t = Double(j)*Double.pi/48
                        let p = phase.reliefNode(t, branch:branch)
                        let q = CGPoint(x:center.x+p.x*w/2, y:center.y+p.y*h/2)
                        if j == 0 { etching.move(to:q) } else { etching.addLine(to:q) }
                    }
                }
            }
            g.stroke(etching, with: .color(ink.opacity(0.205*(1-strength))), lineWidth: 2.35)
            g.stroke(etching.offsetBy(dx:0,dy:1.35), with: .color(.white.opacity(0.82*(1-strength))), lineWidth: 1.3)
        }
        guard strength > 0 else { return }
        let lip = Path(roundedRect:tile, cornerRadius:min(12,depth*0.21))
        let tint = pressed ? Color(red:0.54,green:0.78,blue:0.86) : Color(red:0.78,green:0.93,blue:0.99)
        g.fill(lip,with:.color(tint.opacity(0.8*strength)))
        var echoes = Path()
        for r in [0.30,0.52,0.74,0.96] {
            let radius = r * (0.14 + 0.86 * (strength*0.28 + progress*0.72))
            let h = radius*depth
            let w = h + (span-depth)*pow(radius,3)
            let size = tile.width > tile.height ? CGSize(width:w,height:h) : CGSize(width:h,height:w)
            let origin = CGPoint(x:tile.midX-size.width/2,y:tile.midY-size.height/2)
            echoes.addEllipse(in:CGRect(origin:origin,size:size))
        }
        g.stroke(echoes, with:.color(blue.opacity(0.25*strength)),lineWidth:1.8)
        g.stroke(echoes.offsetBy(dx:0,dy:1.25), with:.color(.white.opacity(0.92*strength)),lineWidth:1.15)
    }
}
