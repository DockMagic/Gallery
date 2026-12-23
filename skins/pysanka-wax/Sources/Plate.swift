import SwiftUI

// Start and finish on whole triangles, even when the tile is resized.
struct BorderPattern {
    let groups: Int
    let ladder: CGFloat
    let water: CGFloat
    let field: CGFloat
    let teeth: Int
    var pitch: CGFloat { field + ladder + (water > 0 ? ladder + water : 0) }

    init(span: CGFloat, thickness: CGFloat) {
        groups = max(1, Int((span / (thickness * 10.8)).rounded()))
        let unit = span / CGFloat(groups)
        if unit >= 44 {
            water = unit * 0.33
            ladder = unit * 0.155
        } else {
            water = 0
            ladder = unit * 0.38
        }
        let gap = water > 0 ? ladder * 2 + water : ladder
        field = (span - gap * CGFloat(groups)) / CGFloat(groups + 1)
        teeth = max(1, Int((field / (thickness * 1.75)).rounded()))
    }
}

struct Plate {
    let frame: CGRect
    let reserve: CGRect
    let radius: CGFloat

    var ring: Path { oval(frame, radius) }
    var width: CGFloat { reserve.minX - frame.minX }
    var depth: CGFloat { reserve.minY - frame.minY }
    var face: Path { oval(reserve, max(radius - (width + depth) / 2, 2)) }

    func paint(_ context: inout GraphicsContext, phase: Double? = nil, pressed: Bool = false) {
        guard !reserve.isEmpty, width > 0, depth > 0 else { return }
        var g = context
        g.clip(to:ring)
        g.fill(ring, with:.color(poppy))
        var dark = Path()
        var amber = Path()
        var lines = Path()
        for index in 0..<4 {
            let long = index.isMultiple(of:2)
            let length = long ? frame.width : frame.height
            let thickness = long ? depth : width
            var turn = CGAffineTransform(translationX:frame.midX, y:frame.midY)
            turn = turn.rotated(by:CGFloat(index) * .pi / 2)
            turn = turn.translatedBy(x:-length/2, y:-(long ? frame.height : frame.width)/2)
            let span = length - 2 * radius
            let pattern = BorderPattern(span:span, thickness:thickness)
            for j in 0...pattern.groups {
                let start = radius + pattern.pitch * CGFloat(j)
                let spacing = pattern.field / CGFloat(pattern.teeth)
                for k in 0..<pattern.teeth {
                    let x = start + CGFloat(k)*spacing
                    let a = CGPoint(x:x, y:thickness)
                    let b = CGPoint(x:x+spacing*0.5,y:0.2)
                    let c = CGPoint(x:x+spacing,y:thickness)
                    let points = [a,b,c].map { $0.applying(turn) }
                    amber.move(to:a.applying(turn))
                    amber.addLines(points)
                    lines.move(to:a.applying(turn))
                    lines.addLines(points)
                }
                if j == pattern.groups { break }
                let x = start + pattern.field
                let ladder = pattern.ladder
                if pattern.water > 0 {
                    let ripple = wave(length:pattern.water, depth:thickness)
                    lines.addPath(ripple, transform:turn.translatedBy(x:x+ladder,y:0))
                }
                let offsets = pattern.water > 0 ? [x, x+ladder+pattern.water] : [x]
                for left in offsets {
                    dark.addRect(CGRect(x:left,y:0,width:ladder,height:thickness), transform:turn)
                    let steps = max(1, Int((ladder / 4.8).rounded()))
                    for k in 0...steps {
                        let x = left + CGFloat(k) * ladder / CGFloat(steps)
                        lines.move(to:CGPoint(x:x,y:0).applying(turn))
                        lines.addLine(to:CGPoint(x:x,y:thickness).applying(turn))
                    }
                }
            }
        }
        g.fill(dark, with:.color(soot))
        g.fill(amber, with:.color(yolk))
        if let phase {
            for (i, dye) in [ink(0xFFC014), ink(0xE0240B), ink(0x0D080A)].enumerated() {
                let distance = Self.front(phase, stage:i)
                if distance <= 0 { break }
                if distance >= 1.14 {
                    g.fill(ring, with:.color(dye))
                    continue
                }
                let gradient = Gradient(stops:[
                    .init(color:dye,location:max(0,distance-0.14)), .init(color:dye.opacity(0),location:distance)
                ])
                for sign in [-1.0,1.0] {
                    var half = g
                    let start = CGPoint(x:frame.midX,y:frame.midY)
                    let end = CGPoint(x:frame.midX + sign*frame.width/2,y:frame.midY)
                    half.clip(to:Path(CGRect(x:min(start.x,end.x), y:frame.minY, width:frame.width/2, height:frame.height)))
                    half.fill(ring, with:.linearGradient(gradient, startPoint:start,endPoint:end))
                }
            }
        }
        g.stroke(lines, with:.color(wax), style:StrokeStyle(lineWidth:1.27, lineJoin:.round))
        g.stroke(ring, with:.color(wax), lineWidth:1.5)
        let gloss = Gradient(stops:[
            .init(color:ink(0x480A01,0.34),location:0),
            .init(color:ink(0xFFF0CF,0.22),location:0.044),
            .init(color:.clear,location:0.125),
            .init(color:.clear,location:0.74),
            .init(color:ink(0x290500,0.25),location:0.96),
            .init(color:ink(0xFFB846,0.26),location:1)
        ])
        g.fill(ring, with:.linearGradient(gloss,startPoint:CGPoint(x:0,y:frame.minY),endPoint:CGPoint(x:0,y:frame.maxY)))
        g.stroke(face, with:.color(soot), lineWidth:2.4)
        g.stroke(face, with:.color(pressed ? yolk : wax), lineWidth:1.35)
        let shades = pressed ? [0xEDBE83,0xFFE0A1,0xFFF0CF] : [0xFFFDF1,0xFFF9E9,0xFFF8E7,0xFFF2D8,0xF5D5A2]
        g.fill(face, with:wash(reserve, shades.map { ink($0) }))
        g.stroke(face, with:wash(reserve,pressed ? [ink(0x703218),wax] : [.white,ink(0xC78A49)]), lineWidth:pressed ? 2 : 1)
    }

    static func front(_ phase: Double, stage: Int) -> Double {
        min(1.14, max(0, (phase * 3 - Double(stage)) * 1.52))
    }
}

struct Dye: View, Animatable {
    let plate: Plate
    let side: Bool
    var phase: Double
    let pressed: Bool
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { g, size in
            if side {
                g.translateBy(x:size.width, y:0)
                g.rotate(by:.degrees(90))
            }
            g.translateBy(x:-plate.frame.minX, y:-plate.frame.minY)
            plate.paint(&g, phase:phase, pressed:pressed)
        }
    }
}
