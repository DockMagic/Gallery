import DockMagicKit
import SwiftUI

struct BenchGlasswareSkin: DockSkin {
    let id = "bench-glassware"
    let name = "Bench Glassware"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: ink(0xdef2f4), separator: ink(0xa8b8bf))
    }
    func background(_ c: SkinContext) -> some View { Bench(c: c) }
}

func ink(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255,
          blue: Double(hex & 255)/255, opacity: alpha)
}

extension CGRect {
    var top: CGPoint { CGPoint(x: midX, y: minY) }
    var foot: CGPoint { CGPoint(x: midX, y: maxY) }
    func pad(_ d: CGFloat) -> CGRect { insetBy(dx: d, dy: d) }
    func round(_ r: CGFloat) -> Path { Path(roundedRect: self, cornerRadius: max(0,r)) }
}
extension GraphicsContext {
    mutating func wash(_ path: Path, _ colors: [Color], _ a: CGPoint, _ b: CGPoint) {
        fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: a, endPoint: b))
    }
    mutating func line(_ p: Path, _ color: Color, _ w: CGFloat) {
        stroke(p, with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
}
func poly(_ points: [CGPoint], closed: Bool = false) -> Path {
    Path { p in
        p.addLines(points)
        if closed { p.closeSubpath() }
    }
}

struct Glass {
    let box: CGRect
    let well: CGRect
    let radius: CGFloat
    let innerRadius: CGFloat
    let gauge: Bool
    let phase: Double
    let side: Bool

    // Share the gap between neighbours and leave a sliver of exposed stone.
    static func margin(for tile: CGRect, in size: CGSize, occupied: [CGRect]) -> CGFloat {
        var room = min(tile.minX, size.width-tile.maxX) - 3
        for other in occupied where other.maxY > tile.minY && other.minY < tile.maxY {
            let gap = max(tile.minX-other.maxX,other.minX-tile.maxX)
            if gap >= 0 { room = min(room, gap/2-1) }
        }
        return min(4.05,max(0,room))
    }

    init(_ r: CGRect, side: Bool, index: Int, margin: CGFloat = 4.05) {
        self.side = side
        phase = Double(index) * 2.397 + r.width * 0.08
        let square = !side && r.width < r.height * 1.045
        let tight = side && r.height < 0.83 * r.width
        let dx = side ? 0.45 : (r.width < r.height*1.25 ? min(3.2,margin) : margin)
        gauge = tight || square
        let dy = side ? (tight ? 2.95 : 0.35) : (square ? 2.4 : 2.05)
        box = r.insetBy(dx: -dx, dy: -dy)
        radius = min(15, min(box.width,box.height)*0.22)

        if gauge {
            // The slot proportions distinguish compact gauges from longer cells.
            // Reserve the rim first so the dark opening never breaks through it.
            let short = min(box.width,box.height)
            let ring = min(r.width,r.height)*(side ? 0.38 : 0.36)
            innerRadius = min(ring+2.55,short/2-6.15)
            well = CGRect(x:r.midX-innerRadius, y:r.midY-innerRadius,
                          width:2*innerRadius, height:2*innerRadius)
        } else {
            let ix = side ? min(7.4,r.width*0.1) : (r.width < r.height*1.25 ? 5 : 1.9)
            well = r.insetBy(dx:ix,dy:min(7.35,r.height*0.15))
            innerRadius = min(radius*0.49,min(well.width,well.height)*0.25)
        }
    }

    var cavity: Path { gauge ? Path(ellipseIn:well) : well.round(innerRadius) }

    var channel: Path {
        var p = box.round(radius)
        p.addPath(cavity)
        return p
    }
}

struct Thermal {
    var start: Double = 0
    var since: Double = 0
    var warming = false
    var strike: Double = -.infinity
    func level(_ now: Double) -> Double {
        let dt = max(0,now-since)
        return warming ? min(1,start+dt/0.9) : max(0,start-dt/1.2)
    }
    mutating func change(_ active: Bool, at now: Double) {
        start = level(now)
        since = now
        warming = active
    }
}

private struct Bench: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var events: [Int: Thermal] = [:]
    @State private var cooling = false

    var body: some View {
        let side = c.edge != .bottom
        let occupied = c.occupied + [c.separator].compactMap { $0 }
        let glasses = c.tiles.enumerated().map { index, rect in
            Glass(rect, side:side, index:index,
                  margin:side ? 0 : Glass.margin(for:rect,in:c.size,occupied:occupied))
        }
        let active = c.pressedIndex ?? c.hoveredIndex
        let still = reduced || c.isPreview
        // Only the reacting cells need to be polished below moving bubbles.
        let reacting = still ? Set([active].compactMap { $0 }) : Set(events.keys)
        ZStack {
            Canvas { g, size in
                stone(&g, c, glasses)
                for v in glasses { v.seat(&g) }
            }
            DMAnimation(c, fps: active != nil || cooling ? 30 : 6) { t in
                Canvas { g,_ in
                    let now = Date.timeIntervalSinceReferenceDate
                    for (i,v) in glasses.enumerated() {
                        let e = events[i] ?? Thermal()
                        let fixed = active == i ? (c.isPreview ? 0.68 : 1.0) : 0.0
                        let heat = still ? fixed : e.level(now)
                        let impulse = still ? (i == c.pressedIndex ? 0.5 : 2) : (now-e.strike)/0.4
                        let seconds = still ? 1.23 : t
                        v.pour(&g, time: seconds, heat: heat, impulse: impulse, down: c.pressedIndex == i)
                        if reacting.contains(i) {
                            v.polish(&g,heat:heat)
                            if heat > 0 { v.bubbles(&g,time:seconds,heat:heat) }
                        }
                    }
                }
            }
            Canvas { g,_ in
                for (i,v) in glasses.enumerated() where !reacting.contains(i) { v.polish(&g) }
            }
        }
        .onChange(of: still) { _, fixed in
            events.removeAll()
            cooling = false
            if !fixed, let active { events[active] = Thermal(start:1, warming:true) }
        }
        .onChange(of: active, initial: true) { old, new in
            guard !still else { return }
            let now = Date.timeIntervalSinceReferenceDate
            if let old, old != new { events[old,default: Thermal()].change(false, at: now) }
            if let new { events[new,default: Thermal()].change(true, at: now) }
            cooling = old != nil
        }
        .onChange(of: c.pressedIndex) { _, i in
            if let i, !still { events[i,default: Thermal()].strike = Date.timeIntervalSinceReferenceDate }
        }
        .task(id: active) {
            guard !still, !events.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(1230))
            if !Task.isCancelled {
                cooling = false
                events = events.filter { $0.key == active }
            }
        }
    }
}
