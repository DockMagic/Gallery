import SwiftUI

enum Paper {
    static let sheet = Color(red: 0.992, green: 0.977, blue: 0.915)
    static let ink = Color(red: 0.105, green: 0.183, blue: 0.238)
    static let note = Color(red: 0.275, green: 0.357, blue: 0.38)
    static let rust = Color(red: 0.73, green: 0.226, blue: 0.086)
    static let red = Color(red: 0.92, green: 0.29, blue: 0.115)
    static let ruling = Color(red: 0.195, green: 0.55, blue: 0.64)
    static let marker = Color(red: 0.81, green: 0.91, blue: 0.19)
    static let rule = ruling.opacity(0.42)
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

// The split cable is the unplugged sign.
struct Cable: View {
    let attached: Bool
    var body: some View {
        Canvas { g, s in
            let k = min(s.width, s.height) / 24
            g.translateBy(x: (s.width - 24 * k) / 2, y: (s.height - 24 * k) / 2)
            g.scaleBy(x: k, y: k)
            let color = GraphicsContext.Shading.color(attached ? Paper.ink : Paper.rust)
            func line(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat, _ y: CGFloat) {
                var p = Path()
                p.move(to: CGPoint(x: a, y: b))
                p.addLine(to: CGPoint(x: x, y: y))
                g.stroke(p, with: color, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            }
            line(8, 2, 8, 8)
            line(16, 2, 16, 8)
            line(4, 8, 20, 8)
            g.fill(Path(roundedRect: CGRect(x: 5, y: 7, width: 14, height: 10), cornerRadius: 4), with: color)
            line(12, 16, 12, 22)
            if !attached {
                var cut = Path()
                cut.move(to: CGPoint(x: 2, y: 1))
                cut.addLine(to: CGPoint(x: 22, y: 21))
                g.stroke(cut, with: .color(Paper.sheet), lineWidth: 6)
                line(2, 1, 22, 21)
            }
        }
        .accessibilityLabel(attached ? "Plugged in" : "Unplugged")
    }
}

struct Swatch: View {
    var body: some View {
        Canvas { g, s in
            var path = Path()
            path.move(to: CGPoint(x: 0, y: s.height * 0.94))
            path.addLine(to: CGPoint(x: 2, y: s.height * 0.09))
            path.addLine(to: CGPoint(x: s.width, y: 0))
            path.addLine(to: CGPoint(x: s.width - 1.5, y: s.height * 0.85))
            path.closeSubpath()
            g.fill(path, with: .color(Paper.marker.opacity(0.84)))
        }
    }
}

enum Scale { case strip, day, mini }

struct Recording: View {
    let points: [Reading]
    let interval: DateInterval
    let scale: Scale
    var live = false
    var probe: Reading?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var stroke = 0.0
    var body: some View {
        Trace(points: points, interval: interval, scale: scale, probe: probe, stroke: stroke)
            .onChange(of: points.last?.t) { old, new in
                guard live, !reduced, old != nil, let new, new > (old ?? 0) else { return }
                withAnimation(.linear(duration: 1.35)) { stroke += 1 }
            }
    }
}

struct Trace: View, Animatable {
    let points: [Reading]
    let interval: DateInterval
    let scale: Scale
    let probe: Reading?
    var stroke: Double
    var animatableData: Double {
        get { stroke }
        set { stroke = newValue }
    }

    static func fraction(_ stroke: Double) -> Double {
        let f = stroke - floor(stroke)
        return f == 0 ? 1 : min(1, max(0, (f - 0.12) / 0.72))
    }

    var body: some View {
        Canvas { g, s in
            let mini = scale == .mini
            let strip = scale == .strip
            let margin: CGFloat = mini ? 2 : (strip ? 4.5 : 6)
            let w = max(1, s.width - margin * 2)
            let h = max(1, s.height - margin * 2)
            let step: CGFloat = strip ? 5 : 8
            if !mini {
                g.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Paper.ruling.opacity(0.035)))
                let cols = strip ? max(1, Int(w / step)) : 48
                let rows = strip ? max(1, Int(h / step)) : 20
                for axis in 0...1 {
                    let n = axis == 0 ? cols : rows
                    for i in 0...n {
                        let f = CGFloat(i) / CGFloat(n)
                        let major = i % (strip ? 4 : (axis == 0 ? 6 : 5)) == 0
                        let x = margin + f * w, y = margin + f * h
                        var l = Path()
                        l.move(to: axis == 0 ? CGPoint(x: x, y: 0) : CGPoint(x: 0, y: y))
                        l.addLine(to: axis == 0 ? CGPoint(x: x, y: s.height) : CGPoint(x: s.width, y: y))
                        g.stroke(l, with: .color(Paper.ruling.opacity(major ? 0.44 : 0.24)), lineWidth: major ? 0.8 : 0.5)
                    }
                }
            }
            guard let last = points.last else { return }
            let progress = Self.fraction(stroke)
            let prior = points.dropLast().last
            let linked = prior.map { last.follows($0) } ?? false
            let shift = strip && linked ? Double(last.t - (prior?.t ?? last.t)) * (1 - progress) : 0
            let minY = strip ? Double(points.map(\.level).min() ?? 0) : 0
            let maxY = strip ? Double(points.map(\.level).max() ?? 100) : 100
            let range = max(12, maxY - minY)
            let low = min(100 - range, max(0, (maxY + minY - range) / 2))
            func position(_ p: Reading) -> CGPoint {
                let t = (p.date.timeIntervalSince(interval.start) + shift) / max(1, interval.duration)
                return CGPoint(x: margin + t * w, y: margin + h * (1 - (Double(p.level) - low) / range))
            }
            var tip = position(last)
            if linked, let prior {
                let a = position(prior)
                tip = CGPoint(x: a.x + (tip.x - a.x) * progress, y: a.y + (tip.y - a.y) * progress)
            }
            var graphite = Path(), neon = Path()
            var previous: Reading?
            for p in points {
                let b = p.t == last.t ? tip : position(p)
                if let previous, p.follows(previous) {
                    graphite.addLine(to: b)
                    if p.plug && previous.plug { neon.addLine(to: b) }
                    else { neon.move(to: b) }
                } else {
                    graphite.move(to: b)
                    graphite.addLine(to: CGPoint(x: b.x + 0.1, y: b.y))
                    neon.move(to: b)
                }
                if p.plug {
                    neon.addLine(to: CGPoint(x: b.x + 0.08, y: b.y))
                }
                previous = p
            }
            let width: CGFloat = mini ? 4 : (strip ? min(7, s.height * 0.4) : 11)
            g.stroke(neon, with: .color(Paper.marker.opacity(0.85)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            let pencil = StrokeStyle(lineWidth: mini ? 1.5 : (strip ? 1.75 : 2.15), lineCap: .round, lineJoin: .round)
            if !mini {
                let echo = graphite.applying(.init(translationX: 0.4, y: 0.72))
                g.stroke(echo, with: .color(Paper.note.opacity(0.32)), style: pencil)
            }
            g.stroke(graphite, with: .color(Paper.ink), style: pencil)
            guard !mini else { return }
            if let probe {
                tip = position(probe)
                var guide = Path()
                guide.move(to: CGPoint(x: tip.x, y: 0))
                guide.addLine(to: CGPoint(x: tip.x, y: s.height))
                g.stroke(guide, with: .color(Paper.rust), style: StrokeStyle(lineWidth: 1.5, dash: [3,3]))
            }
            let lift = sin((stroke - floor(stroke)) * .pi)
            let radius = (strip ? 2.5 : 3.7) + lift * 0.6
            func disc(_ r: CGFloat, _ color: Color) {
                g.fill(Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: 2*r, height: 2*r)), with: .color(color))
            }
            if lift > 0 && probe == nil {
                let sign: CGFloat = tip.y < s.height / 2 ? 1 : -1
                let length = min(strip ? 8 : 16, s.height * 0.4, tip.x) * lift
                var nib = Path()
                nib.move(to: tip)
                nib.addLine(to: CGPoint(x: tip.x - length, y: tip.y + sign * length * 0.45))
                nib.addLine(to: CGPoint(x: tip.x - length * 0.5, y: tip.y + sign * length))
                nib.closeSubpath()
                g.fill(nib, with: .color(Paper.red))
            }
            disc(radius + 1, Paper.sheet)
            disc(radius, Paper.red)
        }
    }
}
