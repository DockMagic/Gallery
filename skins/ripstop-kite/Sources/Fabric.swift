import SwiftUI
import DockMagicKit

func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func line(_ a: CGPoint, _ b: CGPoint) -> Path {
    var p = Path()
    p.move(to: a)
    p.addLine(to: b)
    return p
}

func ramp(_ colors: [Color], _ a: CGPoint, _ b: CGPoint) -> G.Shading {
    .linearGradient(Gradient(colors: colors), startPoint: a, endPoint: b)
}

func dye(_ orange: Bool) -> [Color] {
    orange ? [Color(red: 0.98, green: 0.26, blue: 0.01),
              Color(red: 1, green: 0.48, blue: 0.045),
              Color(red: 1, green: 0.70, blue: 0.18)]
           : [Color(red: 0.002, green: 0.58, blue: 0.65),
              Color(red: 0.006, green: 0.79, blue: 0.79),
              Color(red: 0.27, green: 0.96, blue: 0.86)]
}

// A single profile drives both the silhouette and the changing width
// of the folded tape. Shallow the scallops under the widest gauges.
struct TrailingEdge {
    let cuts: [CGFloat]
    let corner: CGFloat
    let heights: [CGFloat]

    init(span: CGFloat, chord: CGFloat, side: Bool, squares: [ClosedRange<CGFloat>]) {
        let marks = Fabric.cuts(span:span,chord:chord)
        cuts = marks
        corner = min(10,chord*0.16,span*0.15)
        heights = marks.indices.dropLast().map { i in
            let depth = Fabric.scallop(i,chord:chord,side:side)
            let segment = marks[i]...marks[i+1]
            return squares.contains(where: { $0.overlaps(segment) }) ? depth * 0.32 : depth
        }
    }

    func border(at x: CGFloat) -> CGFloat {
        guard let i = cuts.lastIndex(where: { $0 <= x }), i < heights.count else { return 1 }
        let a = i == 0 ? corner : cuts[i]
        let b = i == heights.count-1 ? cuts[i+1]-corner : cuts[i+1]
        let u = min(1,max(0,(x-a)/max(1,b-a)))
        return 0.65 + 4*u*(1-u)*heights[i]
    }
}

enum Fabric {
    static func weave(_ g: inout G, bounds: CGRect, step: CGFloat, angle: Double) {
        var cloth = g
        cloth.translateBy(x: bounds.midX, y: bounds.midY)
        cloth.rotate(by: .degrees(angle))
        let r = 0.51 * hypot(bounds.width, bounds.height) + 1
        var grid = Path()
        for x in stride(from: -r, through: r, by: step) {
            grid.addPath(line(point(x,-r), point(x,r)))
            grid.addPath(line(point(-r,x), point(r,x)))
        }
        cloth.stroke(grid, with: .color(ink.opacity(0.34)), lineWidth: 0.72)
        cloth.translateBy(x: 0.68, y: 0.68)
        cloth.stroke(grid, with: .color(.white.opacity(0.42)), lineWidth: 0.66)
    }

    // Bow the trailing edge between tension points. The broad scallops and
    // diagonal cuts share their endpoints, so every join lands in a low spot.
    static func cuts(span: CGFloat, chord: CGFloat) -> [CGFloat] {
        let count = max(2, Int((span / max(35, chord * 1.05)).rounded()))
        var xs: [CGFloat] = [0]
        for i in 1..<count {
            let j = CGFloat(i)
            xs.append(span * (j + 0.17 * sin(j * 2.3) - 0.07 * cos(j * 1.7)) / CGFloat(count))
        }
        xs.append(span)
        return xs
    }

    static func scallop(_ i: Int, chord: CGFloat, side: Bool) -> CGFloat {
        let depth = min(side ? 2.9 : 5.2, chord * (side ? 0.038 : 0.068))
        return depth * (0.91 + 0.09 * sin(CGFloat(i) * 3.7))
    }

    static func draw(_ g: inout G, wing: Wing, context c: SkinContext) {
        let w = wing.span, h = wing.chord
        let stops = wing.trailing.cuts
        let corner = wing.trailing.corner
        var outline = Path()
        outline.move(to: point(0.6, h - corner))
        outline.addLine(to: point(0.6, corner))
        outline.addQuadCurve(to: point(corner, 0.55), control: point(0.6, 0.55))
        outline.addLine(to: point(w - corner, 0.55))
        outline.addQuadCurve(to: point(w - 0.6, corner), control: point(w - 0.6, 0.55))
        outline.addLine(to: point(w - 0.6, h - corner))
        outline.addQuadCurve(to: point(w - corner,h - 0.65), control: point(w - 0.6,h - 0.65))
        for i in stops.indices.dropLast().reversed() {
            let a = i == 0 ? corner : stops[i]
            let b = i == stops.count - 2 ? w - corner : stops[i+1]
            let arch = wing.trailing.heights[i]
            outline.addQuadCurve(to: point(a, h - 0.65), control: point((a+b)*0.5,h - 0.65 - arch*2))
        }
        outline.addQuadCurve(to: point(0.6,h - corner), control: point(0.6,h - 0.65))
        outline.closeSubpath()

        g.clip(to: outline)
        g.fill(outline, with: .color(ink))
        func top(_ i: Int) -> CGFloat {
            if i == 0 || i == stops.count - 1 { return stops[i] }
            let breadth = min(stops[i] - stops[i-1], stops[i+1] - stops[i])
            if i == stops.count - 2 { return stops[i] + 0.52 * breadth }
            if i == 1 { return stops[i] - 0.48 * breadth }
            let lean: CGFloat = i % 4 < 2 ? 1 : -1
            return stops[i] + lean * breadth * (0.37 + 0.08 * cos(CGFloat(i)*1.65))
        }
        for i in stops.indices.dropLast() {
            let tone = dye(i.isMultiple(of: 2))
            let a = top(i), b = top(i+1)
            var p = Path()
            p.move(to: point(a,0))
            p.addLine(to: point(b,0))
            p.addLine(to: point(stops[i+1],h))
            p.addLine(to: point(stops[i],h))
            p.closeSubpath()
            let bounds = p.boundingRect
            let start = point(bounds.minX,h*0.24)
            let end = point(bounds.maxX,h*0.62)
            g.fill(p, with: ramp([tone[0],tone[1],tone[2],tone[1],tone[0]], start,end))
            var piece = g
            piece.clip(to: p)
            let angle = sin(Double(i)*1.65+0.6) * 16
            weave(&piece, bounds: bounds, step: max(4.3, min(6.2,h*0.078)), angle: angle)
        }
        for i in stops.indices.dropFirst().dropLast() {
            let a = point(top(i),0), b = point(stops[i],h)
            let join = line(a,b)
            g.stroke(join, with: .color(ink.opacity(0.19)), lineWidth: 8)
            g.stroke(join, with: .color(ink.opacity(0.52)), lineWidth: 5.2)
            g.stroke(join, with: .color(.white.opacity(0.93)), lineWidth: 3.2)
        }
        // Opposite-colour folded wing tips run into the outer binding.
        func tip(_ length: CGFloat, _ reach: CGFloat, _ orange: Bool, atStart: Bool) {
            var end = g
            if !atStart {
                end.translateBy(x:w,y:h)
                end.scaleBy(x:-1,y:-1)
            }
            let a = point(0,reach), b = point(length,0)
            var fold = Path()
            fold.addLines([point(0,0),a,b])
            fold.closeSubpath()
            let tone = dye(orange)
            end.fill(fold,with:ramp([tone[0],tone[1],tone[2]],point(0,reach),point(length*0.62,0)))
            var cloth = end
            cloth.clip(to:fold)
            weave(&cloth,bounds:fold.boundingRect,step:5.8,angle:-18)
            end.stroke(line(a,b),with:.color(ink.opacity(0.5)),lineWidth:4.4)
            end.stroke(line(a,b),with:.color(.white.opacity(0.93)),lineWidth:2.5)
        }
        if wing.side { tip(min(w*0.24, h*0.58),h*0.5,false,atStart:true) }
        tip(min(w*0.24,h*0.75),h*0.69,!stops.count.isMultiple(of:2),atStart:false)
        g.stroke(outline, with: .color(ink.opacity(0.2)), lineWidth: 5.4)
        g.stroke(outline, with: .color(.white.opacity(0.78)), lineWidth: 3.2)
        g.stroke(outline, with: .color(ink), lineWidth: 1.8)

        // Fold the same cloth back around each control. A translucent
        // reinforcing layer lets the dye and grid underneath come through.
        func seat(_ rect: CGRect?, hot: Bool, down: Bool) {
            guard let rect else { return }
            let box = wing.local(rect)
            let r = min(box.height,box.width)
            let margin: CGFloat = down ? -1.5 : (hot ? 0.6 : -0.3)
            let patch = Path(roundedRect: box.insetBy(dx: -margin, dy: -margin), cornerRadius: r*0.33)
            g.fill(patch,with: ramp([.white.opacity(hot ? 0.94 : 0.89),.white.opacity(down ? 0.53 : 0.72)],
                                    point(box.midX,box.minY),point(box.midX,box.maxY)))
            g.stroke(patch, with: .color(ink.opacity(0.66)), lineWidth: 1.1)
        }
        seat(c.addButton,hot: c.hoveredControl == .add,down: c.pressedControl == .add)
        seat(c.settingsButton,hot: c.hoveredControl == .settings,down: c.pressedControl == .settings)
        seat(c.pinButton,hot: c.hoveredControl == .pin,down: c.pressedControl == .pin)
    }
}
