import DockMagicKit
import SwiftUI

struct CuttingMatSkin: DockSkin {
    let id = "cutting-mat"
    let name = "Cutting Mat"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 3) }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: .white.opacity(0.06),
                   text: .white, secondaryText: .white.opacity(0.93), separator: .white.opacity(0.85))
    }
    func background(_ c: SkinContext) -> some View {
        let mat = Mat(c: c)
        return ZStack {
            Canvas { g, _ in mat.draw(&g) }
            DMAnimation(c, fps: 6) { time in
                Canvas { g, _ in mat.sheen(&g, time) }
            }
        }
    }
}

enum Measure {
    static func shine(_ t: Double) -> CGFloat { 0.5 - 0.5 * cos(t * .pi / 12) }
    static func stops(_ length: CGFloat, _ pitch: CGFloat) -> [CGFloat] {
        let count = max(1, Int((length / pitch).rounded()))
        return (0...count).map { CGFloat($0) * length / CGFloat(count) }
    }
    static func knifeCenter(_ gap: CGFloat, _ start: CGFloat, _ step: CGFloat, _ length: CGFloat, _ obstacles: [CGRect]) -> CGFloat? {
        guard step >= 52 else { return nil }
        var best: CGFloat?
        var distance = step
        for x in stride(from:start+step/2,through:length-20,by:step) {
            guard abs(x-gap) <= distance else { continue }
            if obstacles.contains(where: { $0.minX < x+20 && $0.maxX > x-20 }) { continue }
            best = x
            distance = abs(x-gap)
        }
        return best
    }
    static func gaps(_ spans: [CGRect], length: CGFloat) -> [CGRect] {
        var end: CGFloat = 0
        var result = [CGRect]()
        for span in spans.sorted(by: { $0.minX < $1.minX }) + [CGRect(x:length,y:0,width:0,height:0)] {
            if span.minX - end >= 3 {
                result.append(CGRect(x:end,y:0,width:span.minX-end,height:1))
            }
            end = max(end,span.maxX)
        }
        return result
    }
}

struct Mat {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var length: CGFloat { side ? c.size.height : c.size.width }
    var depth: CGFloat { side ? c.size.width : c.size.height }
    var blocks: [CGRect] { c.occupied + [c.separator].compactMap { $0 } }
    // Along the ruler, then inward from the screen edge.
    func p(_ a: CGFloat, _ b: CGFloat) -> CGPoint {
        if !side { return CGPoint(x:a,y:depth-b) }
        return CGPoint(x:c.edge == .left ? b : depth-b,y:a)
    }
    func span(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }
    var steel: CGFloat { min(9.5,depth*0.21) }
    var strip: Path {
        Path(CGRect(origin:p(0,0),size:CGSize(width:p(length,steel).x-p(0,0).x,height:p(length,steel).y-p(0,0).y)).standardized)
    }
    func sheen(_ g: inout GraphicsContext, _ t: Double) {
        let x = length * Measure.shine(t)
        let w = max(60,length * 0.17)
        var shine = g
        for r in [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap({ $0 }) {
            shine.clip(to:Path(r),options:.inverse)
        }
        shine.fill(strip,with:.linearGradient(Gradient(colors:[.clear,.white.opacity(0.15),.clear]),startPoint:p(x-w,0),endPoint:p(x+w,0)))
    }

    func draw(_ g: inout GraphicsContext) {
        let bounds = CGRect(origin:.zero,size:c.size)
        let ink = Color(red:0.005,green:0.105,blue:0.115)
        let mint = Color(red:0.52,green:1,blue:0.87)
        let gold = Color(red:1,green:0.72,blue:0.19)
        func line(_ a: CGPoint,_ b: CGPoint,_ color: Color,_ width: CGFloat) {
            var path = Path()
            path.move(to:a)
            path.addLine(to:b)
            g.stroke(path,with:.color(color),lineWidth:width)
        }
        g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[
            Color(red:0.01,green:0.30,blue:0.29),Color(red:0.015,green:0.46,blue:0.41),
            Color(red:0.01,green:0.36,blue:0.35)]),startPoint:p(0,0),endPoint:p(length,depth)))
        let active = c.pressedIndex ?? c.hoveredIndex
        let focus = active.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let rows = Measure.stops(depth,12)
        let pitch = rows[1]
        let columns = Measure.stops(length,pitch)
        let along = focus.map { span($0).midX } ?? -100
        let cross = focus.map { side ? (c.edge == .left ? $0.midX : depth-$0.midX) : depth-$0.midY } ?? -100
        let u = columns.min { abs($0-along) < abs($1-along) }!
        let v = rows.min { abs($0-cross) < abs($1-cross) }!
        for (i,x) in columns.enumerated() {
            let bright = focus != nil && x == u
            line(p(x,0),p(x,depth),.white.opacity(bright ? 1 : i%5 == 0 ? 0.7 : 0.46),bright ? 1.6 : 0.7)
        }
        for y in rows {
            let bright = focus != nil && y == v
            line(p(0,y),p(length,y),.white.opacity(bright ? 1 : 0.48),bright ? 1.5 : 0.7)
        }

        // Angle template from the first corner. Leave space beside the pin.
        let surface = g
        var mask = Path(bounds)
        for control in [c.pinButton, c.addButton, c.settingsButton, c.separator].compactMap({ $0 }) {
            mask.addRect(control)
        }
        g.clip(to:mask,style:FillStyle(eoFill:true))
        let origin = p(1,depth-1)
        let radius = min(length-2,depth-steel-2)
        for angle in [15.0,30,45,60,75] {
            let a = angle * .pi / 180
            let d = side && angle > 45 ? depth*0.31/sin(a) : radius
            line(origin,p(1+d*cos(a),depth-1-d*sin(a)),.white.opacity(0.84),0.9)
        }
        for r in [radius*0.26,radius*0.88] {
            var arc = Path()
            for i in 0...90 {
                let a = Double(i) * .pi / 180
                if side && i > 45 && r*sin(a) > depth*0.31 { break }
                let q = p(1+r*cos(a),depth-1-r*sin(a))
                if i == 0 { arc.move(to:q) } else { arc.addLine(to:q) }
            }
            g.stroke(arc,with:.color(.white.opacity(0.75)),lineWidth:0.8)
        }

        g = surface
        for r in c.occupied {
            let hot = r == focus
            let plate = Path(roundedRect:r,cornerRadius:min(6,r.height/4))
            g.fill(plate,with:.color(hot ? Color(red:0,green:0.31,blue:0.30).opacity(0.77) : ink.opacity(0.72)))
            g.stroke(plate,with:.color(hot ? mint : .white.opacity(0.24)),lineWidth:hot ? 2 : 0.7)
            if hot {
                let frame = span(r)
                for x in [frame.minX,frame.maxX] {
                    line(p(x,v-5),p(x,v+5),.white,2.5)
                }
                line(p(u,steel),p(u,steel+4),.white,2)
                line(p(u,depth-5),p(u,depth),.white,2)
            }
        }
        if let separator = c.separator {
            g.fill(Path(separator.insetBy(dx:-1,dy:-1)),with:.color(ink.opacity(0.84)))
        }

        let gaps = Measure.gaps(blocks.map(span),length:length)
        let knife = focus.flatMap { tile -> CGRect? in
            let s = span(tile)
            return gaps.first { abs($0.minX-s.maxX) < 0.1 }
                ?? gaps.first { abs($0.maxX-s.minX) < 0.1 }
        }
        let step = columns[1] * 5
        let start = columns[1]
        let marks = stride(from:start,through:length-9,by:step)
        let obstacles = [c.pinButton,c.separator,c.addButton,c.settingsButton].compactMap { $0 }
            .filter { strip.boundingRect.intersects($0) }.map(span)
        func clear(_ x: CGFloat, _ radius: CGFloat) -> Bool {
            !obstacles.contains { $0.minX < x+radius && $0.maxX > x-radius }
        }
        let center = knife.flatMap { gap in
            Measure.knifeCenter(gap.midX, start, step, length, obstacles)
        }

        // Satin metal, with a polished outer lip and a dark field for white ink.
        var ruler = g
        ruler.clip(to:mask,style:FillStyle(eoFill:true))
        ruler.fill(strip,with:.linearGradient(Gradient(colors:[
            Color(white:0.91),Color(white:0.32),Color(red:0.22,green:0.29,blue:0.35),
            Color(red:0.27,green:0.33,blue:0.39),
            Color(red:0.19,green:0.25,blue:0.30),Color(white:0.27),Color(white:0.64)
        ]),startPoint:p(0,0),endPoint:p(0,steel)))
        for i in 1..<Int(steel*2) {
            var grain = Path()
            let y = CGFloat(i)/2
            grain.move(to:p(0,y))
            grain.addLine(to:p(length,y))
            ruler.stroke(grain,with:.color(i%3 == 0 ? .black.opacity(0.21) : .white.opacity(0.13)),lineWidth:0.35)
        }
        for i in 0..<(columns.count-1)*4 {
            let x = CGFloat(i)*columns[1]/4
            let offset = x-start
            let distance = abs(offset-step*(offset/step).rounded())
            if distance < 8 || abs(x-(center ?? -50)) < 19 { continue }
            var tick = Path()
            tick.move(to:p(x,steel))
            tick.addLine(to:p(x,steel*(i%4 == 0 ? 0.19 : i%2 == 0 ? 0.5 : 0.7)))
            ruler.stroke(tick,with:.color(.white),lineWidth:i%4 == 0 ? 1 : 0.65)
        }
        for (i,x) in marks.enumerated() where clear(x,8) {
            var label = ruler
            let q = p(x,steel*0.50)
            label.translateBy(x:q.x,y:q.y)
            if side && i >= 10 { label.rotate(by:.degrees(c.edge == .left ? -90 : 90)) }
            label.draw(Text(String(i)).font(.system(size:9,weight:.semibold,design:.monospaced)).foregroundColor(.white),at:.zero)
        }
        if let center {
            var k = ruler
            let q = p(center,steel/2)
            k.translateBy(x:q.x,y:q.y)
            if side { k.rotate(by:.degrees(90)) }
            let scale = min(1,steel/9)
            k.scaleBy(x:(knife?.midX ?? center) > center ? -scale : scale,y:scale)
            var blade = Path()
            blade.move(to:CGPoint(x:-18,y:3))
            blade.addLine(to:CGPoint(x:-9,y:-3))
            blade.addLine(to:CGPoint(x:-4,y:-3))
            blade.addLine(to:CGPoint(x:-4,y:3))
            blade.closeSubpath()
            k.stroke(blade,with:.color(ink),lineWidth:1.5)
            k.fill(blade,with:.linearGradient(Gradient(colors:[.gray,.white,.white]),startPoint:CGPoint(x:0,y:-3),endPoint:CGPoint(x:0,y:3)))
            let grip = Path(roundedRect:CGRect(x:-5,y:-3.6,width:22,height:7.2),cornerRadius:2)
            k.stroke(grip,with:.color(ink),lineWidth:1.6)
            k.fill(grip,with:.linearGradient(Gradient(colors:[.yellow,gold,.orange]),startPoint:CGPoint(x:0,y:-3),endPoint:CGPoint(x:0,y:3)))
            for x in [-4,-1,2,13] {
                k.fill(Path(CGRect(x:CGFloat(x),y:-3.5,width:1.3,height:7)),with:.color(ink))
            }
        }
    }
}
