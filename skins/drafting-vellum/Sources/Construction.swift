import SwiftUI

struct StrokePhase {
    let progress: Double
    let strength: Double

    init(seconds: Double, offset: Double) {
        let cycle = seconds / 13 + offset
        let t = cycle - floor(cycle)
        progress = min(1, t / 0.49)
        strength = min(1, t / 0.08, (1-t) / 0.34)
    }
}

struct Construction {
    let strokes: [Path]
    init(_ sheet: Sheet) {
        let r = sheet.field
        guard r.width > 1, r.height > 1 else { strokes = []; return }
        let plan = sheet.plan
        var paths = [Path]()
        for (i, box) in plan.circles.enumerated() {
            let x = box.midX, y = box.midY
            let a = min(min(x-r.minX,r.maxX-x), sheet.side ? box.width/2 : box.width*1.85)
            let b = min(min(y-r.minY,r.maxY-y), sheet.side ? box.height*1.3 : box.height/2)
            let rise = i % 2 == 0 ? b : -b
            var baseline = Path()
            baseline.move(to: CGPoint(x: x-a, y: y-rise))
            baseline.addLine(to: CGPoint(x: x+a, y: y+rise))
            paths.append(baseline)
            var arc = Path()
            arc.addArc(center: CGPoint(x: x, y: y), radius: box.width*0.405,
                       startAngle: .degrees(205), endAngle: .degrees(490), clockwise: false)
            paths.append(arc)
            var guide = Path()
            guide.move(to: CGPoint(x: x-a, y: y+rise*0.62))
            guide.addLine(to: CGPoint(x: x, y: y-rise*0.8))
            guide.addLine(to: CGPoint(x: x+a, y: y+rise*0.62))
            paths.append(guide)
        }
        strokes = paths
    }

    func sketch(_ g: inout GraphicsContext, _ time: Double) {
        for (i, path) in strokes.enumerated() {
            let phase = StrokePhase(seconds: time, offset: Double(i) * 0.37 + 0.16)
            let ink = i % 3 == 2 ? Ink.oxide : Ink.carbon
            let part = phase.progress < 1 ? path.trimmedPath(from: 0, to: phase.progress) : path
            g.stroke(part, with: .color(ink.opacity(phase.strength * Ink.sketchOpacity)), lineWidth: 1.1)
        }
    }
}
