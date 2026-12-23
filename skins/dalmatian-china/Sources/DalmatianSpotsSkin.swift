import DockMagicKit
import SwiftUI

struct DalmatianSpotsSkin: DockSkin {
    let id = "dalmatian-spots"
    let name = "Dalmatian Spots"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: .black, secondaryText: .black, separator: .black.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Coat(c: c) }
}

struct Response {
    let progress: Double
    let swing: Double
    let swell: Double

    init(_ elapsed: Double) {
        let p = min(1, max(0, elapsed / 1.4))
        progress = p
        swing = sin(2 * .pi * p) * (1 - p * p)
        swell = pow(sin(.pi * p), 2)
    }
}

struct Coat: View {
    let c: SkinContext
    @State private var start: Date?
    @Environment(\.accessibilityReduceMotion) private var reduce
    var horizontal: Bool { c.edge == .bottom }
    var target: Int? { reduce ? nil : c.hoveredIndex }

    var body: some View {
        Group {
            if let start, target != nil {
                DMAnimation(c, fps: 15) { _ in
                    paint(Response(Date().timeIntervalSince(start)))
                }
            } else {
                paint(Response(2))
            }
        }
        .task(id: target) {
            start = nil
            guard target != nil else { return }
            start = Date()
            do {
                try await Task.sleep(for: .milliseconds(1450))
                if !Task.isCancelled { start = nil }
            } catch { return }
        }
    }

    func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        horizontal ? CGPoint(x: along, y: across) : CGPoint(x: across, y: along)
    }

    func paint(_ motion: Response) -> some View {
        Canvas { g, size in
            let box = CGRect(origin: .zero, size: size)
            let bar = Capsule().path(in: box)
            let d = horizontal ? size.height : size.width
            guard d > 0 else { return }
            g.clip(to: bar)
            g.fill(bar, with: .color(.white))
            spots(&g, d, horizontal ? size.width : size.height, motion)
            let gloss = Gradient(stops: [
                .init(color: .black.opacity(0.17), location: 0),
                .init(color: .white.opacity(0.19), location: 0.04),
                .init(color: .clear, location: 0.16),
                .init(color: .clear, location: 0.81),
                .init(color: .black.opacity(0.12), location: 0.98),
                .init(color: .white.opacity(0.48), location: 1)])
            g.fill(bar, with: .linearGradient(gloss, startPoint: .zero, endPoint: point(0,d)))
            g.stroke(bar, with: .color(.black.opacity(0.36)), lineWidth: 1)
            for (i, tile) in c.tiles.enumerated() {
                collar(&g, tile, i, motion)
            }
        }
    }

    // Smooth closed silhouettes with independent lobes and aspect ratios.
    static let shapes: [Path] = (0..<17).map { index in
        let seed = Double(index)
        var path = Path()
        for j in 0..<40 {
            let a = Double(j) * .pi / 20
            let r = 1 + 0.16 * sin(3*a + seed) + 0.085 * cos(5*a - seed*3)
            let pt = CGPoint(x: r*cos(a), y: r*sin(a)*(0.83 + 0.22*sin(seed)))
            if j == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
        }
        path.closeSubpath()
        return path
    }

    func spots(_ g: inout GraphicsContext, _ d: CGFloat, _ length: CGFloat, _ motion: Response) {
        let controls = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
        let active = c.tiles.enumerated().first { $0.offset == c.hoveredIndex }?.element
        var ink = Path()
        for row in 0..<6 {
            var x = row >= 4 ? (row == 4 ? 0.25 : 0.74)*d : Double(row)*0.077*d
            var i = row*171
            while x < length + d*0.2 {
                i += 1
                let k = Double(i)
                let radius = row >= 4 ? d*0.049 : d*(0.082 + 0.047*sin(k*2.31))
                let depth = d*(0.060 + 0.037*cos(k*1.73))
                let y = row >= 4 ? d*(row == 4 ? 0.069 : 0.93) : row < 2 ? (row == 0 ? depth : d-depth) : d*(0.34*Double(row-1)+0.09*sin(k))
                let p = point(x,y)
                x += row >= 4 ? d*(0.49 + 0.16*sin(k*3)) : radius + d*(0.218 + 0.058*cos(k*4.1))
                let near = active?.insetBy(dx: -d*0.26, dy: -d*0.26).contains(p) == true
                let r = radius
                let bounds = CGRect(x:p.x-r*1.22, y:p.y-r*1.22, width:2.44*r, height:2.44*r)
                if controls.contains(where: { control in
                    let limit = min(control.width, control.height)*0.42
                    return hypot(control.midX-p.x, control.midY-p.y) < limit + r*1.17
                        || (control == c.separator && control.intersects(bounds))
                }) { continue }
                if c.tiles.contains(where: { $0.insetBy(dx: 5, dy: 5).contains(bounds) }) { continue }
                let angle = k*1.23 + (near ? motion.swing*0.45 : 0)
                let size = r * (near ? 1 + 0.41*motion.swell : 1)
                let transform = CGAffineTransform(translationX:p.x,y:p.y).rotated(by:angle).scaledBy(x:size,y:size)
                ink.addPath(Self.shapes[i % Self.shapes.count], transform:transform)
            }
        }
        // Let smaller markings curve around the hardware on the round ends.
        for end in [false,true] {
            for (u,v,s) in [(0.21,0.21,0.072),(0.12,0.68,0.062),(0.32,0.86,0.045),(0.49,0.5,0.05)] {
                let p = point(end ? length-u*d : u*d, v*d)
                let radius = d*s
                let area = CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
                if controls.contains(where: { $0.intersects(area) }) || ink.contains(p) { continue }
                ink.addPath(Self.shapes[7], transform:CGAffineTransform(translationX:p.x,y:p.y).scaledBy(x:radius,y:radius))
            }
        }
        g.fill(ink, with:.color(Color(white:0.028)))
    }

    static func radius(_ rect: CGRect) -> CGFloat { min(rect.width, rect.height)*0.39 }

    func collar(_ g: inout GraphicsContext, _ rect: CGRect, _ i: Int, _ m: Response) {
        let hot = c.hoveredIndex == i
        let pressed = c.pressedIndex == i
        let width = min(3.2, min(rect.width, rect.height)*0.064)
        let inset = horizontal ? 2.6 : 4.3
        let push: CGFloat = pressed ? 0.85 : 0
        let r = rect.insetBy(dx: (horizontal ? 0 : inset) + push, dy: (horizontal ? inset : 0.7) + push)
        let rim = Path(roundedRect:r, cornerRadius:Self.radius(r))
        let wine = Color(red:0.42,green:0.012,blue:0.036)
        let scarlet = Color(red:0.85,green:0.032,blue:0.078)
        let red = pressed ? wine : (hot ? Color(red:1,green:0.15,blue:0.06) : scarlet)
        g.stroke(rim.offsetBy(dx:0,dy:1), with:.color(.black.opacity(0.21)), lineWidth:width+2)
        g.fill(rim, with:.color(.white))
        g.stroke(rim, with:.color(wine), lineWidth:width+0.8)
        let leather = Gradient(colors:[red, hot ? .orange : .red, red, pressed ? wine : red])
        g.stroke(rim, with:.linearGradient(leather,startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)),lineWidth:width)
        if hot && !pressed && m.progress < 1 {
            let a = (horizontal ? r.minX : r.minY) - 19 + ((horizontal ? r.width : r.height)+38)*m.progress
            let shine = Gradient(colors:[.clear,.white.opacity(0.86),.clear])
            g.stroke(rim, with:.linearGradient(shine,startPoint:point(a-19,0),endPoint:point(a+19,0)),lineWidth:width)
        }
        g.stroke(rim, with:.color(.white.opacity(0.84)),style:StrokeStyle(lineWidth:0.65,lineCap:.round,dash:[1.65,2.15]))
        let left = c.edge == .right
        let anchor = horizontal ? CGPoint(x:r.midX,y:r.maxY) : CGPoint(x:left ? r.minX : r.maxX,y:r.midY)
        var ring = g
        ring.translateBy(x:anchor.x,y:anchor.y)
        let base = horizontal ? 0.0 : (left ? Double.pi/2 : -Double.pi/2)
        ring.rotate(by:.radians(base + (hot ? m.swing*0.94 : 0)))
        let scale = min(width/2.8, (horizontal ? c.size.height-r.maxY : (left ? r.minX : c.size.width-r.maxX))/7.5)
        ring.scaleBy(x:scale,y:scale)
        let loop = Path(ellipseIn:CGRect(x:-3.5,y:-0.9,width:7,height:7))
        let brass = Gradient(colors:[.yellow,Color(red:0.72,green:0.38,blue:0.05),.white,.yellow,.orange])
        ring.stroke(loop,with:.color(.brown),lineWidth:2.2)
        ring.stroke(loop,with:.linearGradient(brass,startPoint:CGPoint(x:-3,y:0),endPoint:CGPoint(x:3,y:6)),lineWidth:1.35)
    }
}
