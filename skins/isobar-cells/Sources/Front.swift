import SwiftUI
import DockMagicKit

struct FrontState {
    let progress: CGFloat
    let travel: CGFloat

    init(elapsed: Double, pressDistance: CGFloat = 0) {
        progress = min(1,max(0,elapsed/0.9))
        travel = max(0, elapsed - 0.9) * 6 + pressDistance
    }

    static func kick(_ elapsed: Double) -> CGFloat {
        let t = min(1,max(0,elapsed/0.3))
        return 10*t*t*(3-2*t)
    }
}

struct Front: View {
    let c: SkinContext
    let cell: Cell
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var began = Date.now
    @State private var pushed: Date?
    @State private var previous: CGFloat = 0
    @State private var drawing = true

    var body: some View {
        let region = cell.outer.loop.boundingRect.insetBy(dx: -11*cell.scale, dy: -11*cell.scale)
        Group {
            if c.isPreview || reduce {
                ink(region, FrontState(elapsed: c.edge == .bottom ? 1.63 : 2.67, pressDistance: pressed ? 10 : 0))
            } else {
                DMAnimation(c, fps: drawing ? 30 : 12) { _ in
                    let now = Date.now
                    let kick = pushed.map { FrontState.kick(now.timeIntervalSince($0)) } ?? 0
                    ink(region, FrontState(elapsed: now.timeIntervalSince(began),
                                           pressDistance: previous + kick))
                }
                .onChange(of: pressed, initial: true) { _, down in
                    if down {
                        if let pushed { previous += FrontState.kick(Date.now.timeIntervalSince(pushed)) }
                        pushed = Date.now
                    }
                }
                .task(id: pushed) {
                    drawing = true
                    let end = max(began.addingTimeInterval(0.9), (pushed ?? began).addingTimeInterval(0.3))
                    try? await Task.sleep(for: .seconds(max(0,end.timeIntervalSinceNow)))
                    if !Task.isCancelled { drawing = false }
                }
            }
        }
        .frame(width: region.width, height: region.height)
        .position(x: region.midX,y: region.midY)
    }

    func ink(_ region: CGRect, _ state: FrontState) -> some View {
        Canvas { g, _ in
            g.translateBy(x:-region.minX, y:-region.minY)
            FrontPen(cell: cell, state: state, pressed: pressed).paint(in:&g)
        }
    }
}

struct FrontPen {
    let cell: Cell
    let state: FrontState
    let pressed: Bool

    func paint(in g: inout GraphicsContext) {
        let line = cell.outer
        let s = cell.scale
        let half = line.length/2
        let extent = state.progress*half
        let count = max(2,Int((half / (23.5*s)).rounded()))
        let pitch = half/CGFloat(count)
        for cold in [true, false] {
            let direction: CGFloat = cold ? 1 : -1
            let color = cold ? Ink.cold : Ink.warm
            let segment = line.arc(state.travel, direction*extent)
            var symbols = Path()
            for j in 0..<count {
                let k = CGFloat(j)
                let center = (k+0.5+0.074*sin(1.8*k))*pitch
                let amount = min(1,(extent-center+5*s)/(10*s))
                if amount <= 0 { break }
                let offset = state.travel + direction*center
                let width = min(0.60*pitch, s*(13+1.4*sin(2.32*k+direction)))
                symbols.addPath(symbol(at:offset, width:width, cold:cold, amount:amount))
            }
            let brush = StrokeStyle(lineWidth: (pressed ? (cell.compact ? 3.0 : 3.8) : 2.32)*s, lineCap:.round, lineJoin:.round)
            var offset = g
            offset.translateBy(x:0, y:0.55*s)
            offset.fill(symbols, with:.color(Ink.umber.opacity(0.46)))
            g.stroke(segment, with:.color(color),style:brush)
            g.fill(symbols,with:.color(color))
            g.stroke(symbols,with:.color(Ink.slate.opacity(0.46)),
                     style:StrokeStyle(lineWidth:0.55*s,lineJoin:.round))
        }
    }

    // The base follows the same curved path as the pen. Reduce projection
    // locally near a neighbour or paper edge, without clipping a symbol.
    func symbol(at d: CGFloat, width: CGFloat, cold: Bool, amount: CGFloat) -> Path {
        var shape = Path()
        let line = cell.outer
        let half = width * amount / 2
        let height = half * (cold ? 1.24 : 1.04)
        for j in 0...20 {
            let x = CGFloat(j)/10 - 1
            let t = d + half*x
            let p = line.at(t)
            let n = (line.at(t+4*cell.scale)-line.at(t-4*cell.scale)).normal
            let profile = cold ? (1-abs(x)) : sqrt(max(0,1-x*x))
            let bounds = cell.clearance(atX:p.x)
            var h = height
            if n.x > 0.01 { h = min(h,(bounds.maxX-p.x)/n.x) }
            if n.x < -0.01 { h = min(h,(bounds.minX-p.x)/n.x) }
            if n.y > 0.01 { h = min(h,(bounds.maxY-p.y)/n.y) }
            if n.y < -0.01 { h = min(h,(bounds.minY-p.y)/n.y) }
            let point = p + n * (profile*max(0,h))
            if j == 0 { shape.move(to:point) } else { shape.addLine(to:point) }
        }
        for j in 1...6 { shape.addLine(to:line.at(d+half*(1-CGFloat(j)/3))) }
        shape.closeSubpath()
        return shape
    }
}
