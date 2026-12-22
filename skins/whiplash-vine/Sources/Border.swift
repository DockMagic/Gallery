import SwiftUI

extension GraphicsContext {
    mutating func line(_ path: Path, _ color: Color, _ width: CGFloat) {
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}

struct Border {
    struct Rail {
        let arch, hem, thread: Path
        let color: Color
        let weight: CGFloat

        init(length: CGFloat, depth: CGFloat, side: Bool, far: Bool, map: (CGFloat, CGFloat) -> CGPoint) {
            color = far ? Ink.rose : Ink.olive
            weight = min(2.7, depth * 0.40)
            let waves = max(1, Int((length / (side ? 148 : (far ? 226 : 164))).rounded()))
            let period = length / CGFloat(waves)
            // The two rails have different wavelengths, with one uninterrupted keyline per edge.
            func wave(_ low: CGFloat, _ high: CGFloat) -> Path {
                var path = Path()
                path.move(to: map(0, low * depth))
                for i in 0..<waves {
                    let x = CGFloat(i) * period
                    func p(_ u: CGFloat, _ v: CGFloat) -> CGPoint { map(x + u*period, v*depth) }
                    path.addCurve(to: p(0.54, high), control1: p(0.19, low), control2: p(0.27, high))
                    path.addCurve(to: p(1, low), control1: p(0.82, high), control2: p(0.86, low))
                }
                return path
            }
            arch = wave(0.93, 0.13)
            var fill = arch
            fill.addLine(to: map(length, 0))
            fill.addLine(to: map(0, 0))
            fill.closeSubpath()
            hem = fill
            thread = wave(0.48, 0.035)
        }
    }

    struct Sweep {
        let path: Path
        let color: Color
        let width: CGFloat
    }

    let rails: [Rail]
    let sweeps: [Sweep]

    init(_ layout: Layout) {
        let side = layout.side, rect = layout.bounds, depth = layout.clear
        let length = side ? rect.height : rect.width
        guard length > 0, depth > 0 else { rails = []; sweeps = []; return }
        var edges = [Rail]()
        var stems = [Sweep]()
        for far in [false,true] {
            func map(_ x: CGFloat, _ d: CGFloat) -> CGPoint {
                if side { return CGPoint(x: far ? rect.width - d : d, y: x) }
                return CGPoint(x: x, y: far ? rect.height - d : d)
            }
            let rail = Rail(length: length, depth: depth, side: side, far: far, map: map)
            edges.append(rail)
            // Scrolls dive into paper between tiles, leaving the active pockets to the hover vine.
            let gaps = layout.gaps.filter { (side ? $0.height : $0.width) >= 4 }
            let runs = far || side ? Array(gaps.reversed()) : gaps
            let direction: CGFloat = far || side ? -1 : 1
            var previous: CGFloat = direction > 0 ? 0 : length
            for gap in runs {
                let x = side ? gap.midY : gap.midX
                let span = abs(x - previous)
                guard span > (side ? 42 : 92) else { continue }
                previous = x
                if layout.flanksFocus(gap) { continue }
                let radius = min((side ? gap.height : gap.width)*0.41, 9)
                let rise = min((side ? rect.width : rect.height)*0.255, depth + 15)
                let tall = min(rise*0.41, radius*1.85)
                func point(_ offset: CGFloat, _ inset: CGFloat) -> CGPoint {
                    map(x + direction*offset, inset)
                }
                var path = Path()
                path.move(to: point(-span, depth * 0.28))
                path.addCurve(to: point(-radius*3.3, depth*0.34),
                              control1: point(-span*0.68, depth*1.67),
                              control2: point(-span*0.27, -depth*0.28))
                path.addCurve(to: point(radius*0.75, depth+1),
                              control1: point(-radius*1.66, depth*0.48),
                              control2: point(radius*0.75, depth*0.18))
                path.addCurve(to: point(-radius, rise), control1: point(radius*0.75, depth+5),
                              control2: point(-radius, rise-tall*0.86))
                for i in 1...48 {
                    let f = CGFloat(i)/48
                    let theta = f * 2.85 * .pi
                    path.addLine(to: point(-radius*(1-0.87*f)*cos(theta), rise+tall*(1-0.87*f)*sin(theta)))
                }
                stems.append(Sweep(path: path, color: rail.color, width: min(2.2, radius*0.48)))
            }
        }
        rails = edges
        sweeps = stems
    }

    func printBase(in g: inout GraphicsContext) {
        for rail in rails {
            g.fill(rail.hem, with: .color(rail.color))
            g.line(rail.thread, Ink.gold, rail.weight*0.65)
        }
        for s in sweeps {
            g.line(s.path, Ink.cream, s.width + 0.55)
            g.line(s.path, s.color.opacity(0.67), s.width*0.85)
        }
        for rail in rails { g.line(rail.arch, Ink.text, rail.weight) }
    }

    static func length(at seconds: Double, index: Int) -> CGFloat {
        let cycle = 32.0 + Double(index % 3) * 4
        return 0.55 + 0.45 * cos(seconds * 2 * .pi / cycle + Double(index) * 1.91)
    }

    func trace(in g: inout GraphicsContext, time: Double) {
        for (i, s) in sweeps.enumerated() {
            let path = s.path.trimmedPath(from: 0, to: Self.length(at: time, index: i))
            g.line(path, s.color, s.width)
        }
        for (i, rail) in rails.enumerated() {
            g.line(rail.thread.trimmedPath(from: 0, to: Self.length(at: time, index: i+2)),
                   Ink.gilt, rail.weight*0.65)
        }
    }
}
