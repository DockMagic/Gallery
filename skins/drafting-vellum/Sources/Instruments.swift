import SwiftUI

struct Instrument {
    let center: CGPoint
    let angle: CGFloat
    let scale: CGFloat
    let footprint: CGRect
    init(_ box: CGRect, width: CGFloat, height: CGFloat, degrees: CGFloat) {
        center = CGPoint(x: box.midX, y: box.midY)
        angle = degrees * .pi / 180
        let w = abs(cos(angle))*width + abs(sin(angle))*height
        let h = abs(cos(angle))*height + abs(sin(angle))*width
        scale = min(1.4, box.width / w, box.height / h)
        footprint = CGRect(x: center.x - w*scale/2, y: center.y - h*scale/2,
                           width: w*scale, height: h*scale)
    }
    func local(_ original: GraphicsContext) -> GraphicsContext {
        var g = original
        g.translateBy(x: center.x, y: center.y)
        g.rotate(by: .radians(angle))
        g.scaleBy(x: scale, y: scale)
        return g
    }
}

// Cut along the Dock first, then across it. This keeps the strips on
// either side of the pin and beside the stacked buttons available.
struct Margins {
    let protractor: Instrument?
    let square: Instrument?

    init(bounds: CGRect, side: Bool, occupied: [CGRect]) {
        var spaces = [bounds.insetBy(dx: side ? 1.5 : 2.5, dy: 1.5)]
        for frame in occupied {
            let obstacle = frame.insetBy(dx: -2, dy: -2)
            spaces = spaces.flatMap { space -> [CGRect] in
                let hit = space.intersection(obstacle)
                guard !hit.isEmpty else { return [space] }
                let band = side
                    ? CGRect(x: space.minX, y: hit.minY, width: space.width, height: hit.height)
                    : CGRect(x: hit.minX, y: space.minY, width: hit.width, height: space.height)
                let horizontal = side ? band : space
                let vertical = side ? space : band
                return [
                    horizontal.divided(atDistance: hit.minX-space.minX, from: .minXEdge).slice,
                    horizontal.divided(atDistance: space.maxX-hit.maxX, from: .maxXEdge).slice,
                    vertical.divided(atDistance: hit.minY-space.minY, from: .minYEdge).slice,
                    vertical.divided(atDistance: space.maxY-hit.maxY, from: .maxYEdge).slice
                ].filter { $0.width >= 10 && $0.height >= 10 }
            }
        }

        // Compare independent margins with sharing one long gap. Never
        // shrink a tool below a readable silhouette just to keep the pair.
        var best: CGFloat = 0
        var arc: Instrument?, triangle: Instrument?
        func consider(_ first: CGRect, _ last: CGRect) {
            let tall = !side && first.height > first.width * 1.45
            let turnSquare = !side && last.height > last.width * 1.1
            let a = Instrument(first, width: 66, height: 35, degrees: tall ? -90 : -4)
            let b = Instrument(last, width: 54, height: 37, degrees: turnSquare ? 90 : 5)
            let x = a.scale >= 0.23 ? a.scale * 66 : 0
            let y = b.scale >= 0.27 ? b.scale * 54 : 0
            let score = x + y + 2 * min(x, y)
            if score > best {
                best = score
                arc = x > 0 ? a : nil
                triangle = y > 0 ? b : nil
            }
        }
        for space in spaces {
            consider(space, .zero)
            consider(.zero, space)
            for other in spaces where other != space { consider(space, other) }
            let tall = space.height > space.width
            let edge: CGRectEdge = tall ? .minYEdge : .minXEdge
            let length = tall ? space.height : space.width
            let share: CGFloat = tall && !side && length > space.width * 2.2 ? 0.57 : 0.5
            let pair = space.divided(atDistance: length * share, from: edge)
            consider(pair.slice, pair.remainder.divided(atDistance: 2, from: edge).remainder)
        }
        protractor = arc
        square = triangle
    }
}

struct Arrangement {
    let facade: CGRect?
    let circles: [CGRect]

    init(field r: CGRect, side: Bool, tiles: [CGRect]) {
        let length = side ? r.height : r.width
        let depth = side ? r.width : r.height
        guard length > 1, depth > 1 else { facade = nil; circles = []; return }
        func area(_ start: CGFloat, _ span: CGFloat) -> CGRect {
            side ? CGRect(x: r.minX, y: r.minY + start, width: depth, height: span)
                 : CGRect(x: r.minX + start, y: r.minY, width: span, height: depth)
        }
        // Keep the elevation away from the label ends of wide tiles.
        if side, length > 2.5 * depth, depth >= 38 {
            facade = area((length - depth * 0.65)/2, depth * 0.65)
        } else if !side, depth >= 22,
                  let bay = tiles.filter({ $0.width >= max(110, depth * 2.6) })
                    .min(by: { abs($0.midX-r.midX) < abs($1.midX-r.midX) }) {
            let width = min(bay.width * 0.43, depth * 3.8)
            facade = area(bay.midX-r.minX-width/2, width)
        } else {
            facade = nil
        }
        let count = max(1, Int((length / (depth * (side ? 2.5 : 4.7))).rounded()))
        circles = (0..<count).map { i in
            let position = (CGFloat(i)+0.5) * length/CGFloat(count)
            let diameter = min(depth, length) * (i % 2 == 0 ? 0.94 : 0.79)
            let box = area(position - diameter/2, diameter)
            return CGRect(x: box.midX - diameter/2, y: box.midY - diameter/2, width: diameter, height: diameter)
        }
    }
}

extension Sheet {
    func illustrate(_ original: GraphicsContext) {
        if let a = margins.protractor { drawProtractor(a.local(original), small: a.scale < 0.8) }
        if let b = margins.square { drawSquare(b.local(original), small: b.scale < 0.72) }
        var g = original
        g.opacity = Ink.sketchOpacity
        guard field.width > 1, field.height > 1 else { return }
        for (i, circle) in plan.circles.enumerated() {
            let radius = circle.width/2
            let x = circle.midX, y = circle.midY
            g.stroke(Path(ellipseIn: circle), with: .color(Ink.pencil.opacity(0.58)), lineWidth: 0.95)
            g.stroke(Path(ellipseIn: circle.insetBy(dx: radius*0.24, dy: radius*0.24)),
                     with: .color(Ink.pencil.opacity(0.52)), style: StrokeStyle(lineWidth: 0.8, dash: [4,2]))
            let axis = Ink.oxide.opacity(0.6)
            let dx = side ? radius : min(radius*2.4, min(x-field.minX, field.maxX-x))
            let dy = side ? min(radius*1.75, min(y-field.minY, field.maxY-y)) : radius
            g.rule(x-dx, y, x+dx, y, axis, 0.85, [9,2,2,2])
            g.rule(x, y-dy, x, y+dy, axis, 0.85, [9,2,2,2])
            let lift = i % 2 == 0 ? radius*0.84 : -radius*0.84
            g.rule(x-dx, y+lift, x+dx, y-lift, Ink.pencil.opacity(0.52), 0.85)
            g.rule(x-4,y,x+4,y,Ink.carbon.opacity(0.7),1.1)
            g.rule(x,y-4,x,y+4,Ink.carbon.opacity(0.7),1.1)
        }
        if let box = plan.facade { elevation(g, in: box) }
    }

    private func celluloid(_ g: GraphicsContext, _ path: Path) {
        g.fill(path, with: .linearGradient(Gradient(colors: [
            Color(red: 1, green: 0.82, blue: 0.39).opacity(0.86),
            Ink.amber.opacity(0.76)]), startPoint: CGPoint(x: -20, y: -12),
            endPoint: CGPoint(x: 22, y: 16)), style: FillStyle(eoFill: true))
        g.stroke(path, with: .color(Ink.carbon.opacity(0.92)), style: StrokeStyle(lineWidth: 1.9, lineJoin: .round))
    }

    private func drawProtractor(_ g: GraphicsContext, small: Bool) {
        var shell = Path()
        let center = CGPoint(x: 0, y: 15)
        shell.addArc(center: center, radius: 31.5, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        shell.closeSubpath()
        shell.move(to: CGPoint(x: -sqrt(21*21-6*6.0), y: 9))
        let a = asin(6.0/21)
        shell.addArc(center: center, radius: 21, startAngle: .radians(.pi+a),
                     endAngle: .radians(2 * .pi-a), clockwise: false)
        shell.closeSubpath()
        celluloid(g, shell)
        var ring = Path()
        ring.addArc(center: center, radius: 24, startAngle: .degrees(194), endAngle: .degrees(346), clockwise: false)
        if !small { g.stroke(ring, with: .color(Ink.pencil), lineWidth: 0.7) }
        for i in stride(from: small ? 3 : 1, to: 36, by: small ? 3 : 1) {
            let t = CGFloat(i) * .pi / 36
            let long = i % (small ? 6 : 3) == 0
            let r: CGFloat = long ? 24 : (small ? 26 : 28)
            g.rule(31*cos(t), 15-31*sin(t), r*cos(t), 15-r*sin(t),
                   i == 18 ? Ink.oxide : Ink.carbon, small ? 1.9 : (long ? 1.25 : 0.8))
        }
        if !small { g.rule(-29,12,29,12,Ink.pencil,0.7) }
        g.rule(0,4,0,15,Ink.oxide,1.6)
        g.rule(-4,9,4,9,Ink.oxide,1.4)
    }

    private func drawSquare(_ g: GraphicsContext, small: Bool) {
        var path = Path()
        path.move(to: CGPoint(x: -25, y: 17))
        path.addLine(to: CGPoint(x: 25, y: 17))
        path.addLine(to: CGPoint(x: 25, y: -17))
        path.closeSubpath()
        path.move(to: CGPoint(x: -2, y: 10))
        path.addLine(to: CGPoint(x: 17, y: 10))
        path.addLine(to: CGPoint(x: 17, y: -3))
        path.closeSubpath()
        celluloid(g, path)
        for i in 0...14 where !small || i % 2 == 0 {
            let x = CGFloat(i)*3-20
            g.rule(x,17,x,i % 3 == 0 ? 12 : 14.4,Ink.carbon,small ? 1.6 : 0.95)
        }
        for i in 0...7 where !small || i % 2 == 0 {
            let y = CGFloat(i)*3-9
            g.rule(25,y,i % 3 == 0 ? 20 : 22.5,y,Ink.carbon,small ? 1.6 : 0.95)
        }
    }

    // A low cantilevered pavilion with a recessed curtain wall and hatched masonry.
    private func elevation(_ original: GraphicsContext, in box: CGRect) {
        var g = original
        let w = min(box.width, box.height * 4)
        let h = min(box.height, w * 0.65)
        g.translateBy(x: box.midX - w/2, y: box.midY - h/2)
        let lead = Ink.pencil.opacity(0.94)
        let datum = Ink.pencil.opacity(0.66)
        let top = h*0.30, floor = h*0.78
        for x in [0.08, 0.24, 0.63, 0.84] as [CGFloat] {
            g.rule(w*x, 0, w*x, h, datum, 0.7)
        }
        g.rule(0, floor, w, floor, lead, 1.5)
        g.rule(w*0.05, floor+3, w*0.95, floor+3, lead, 0.9)
        g.rule(w*0.24, h*0.13, w*0.63, h*0.13, lead, 1.5)
        g.rule(w*0.24, h*0.13, w*0.24, top, lead, 1.3)
        g.rule(w*0.63, h*0.13, w*0.63, top, lead, 1.3)
        g.rule(w*0.02, top, w*0.96, top, lead, 2)
        g.rule(w*0.02, top+3, w*0.96, top+3, lead, 0.95)
        let bays = max(3, Int(w*0.55/9))
        for i in 0...bays {
            let x = w*(0.08+0.55*CGFloat(i)/CGFloat(bays))
            g.rule(x,top+3,x,floor,lead,i % 3 == 0 ? 1.5 : 0.8)
        }
        let wall = CGRect(x: w*0.63, y: top+3, width: w*0.21, height: floor-top-3)
        g.stroke(Path(wall), with: .color(lead), lineWidth: 1.25)
        for u in stride(from: CGFloat(3), to: wall.width+wall.height, by: 3.5) {
            g.rule(wall.minX+max(0,u-wall.height), wall.minY+min(u,wall.height),
                   wall.minX+min(u,wall.width), wall.minY+max(0,u-wall.width), datum, 0.8)
        }
    }
}
