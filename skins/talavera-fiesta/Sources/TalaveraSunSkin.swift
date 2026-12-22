import DockMagicKit
import SwiftUI

struct TalaveraSunSkin: DockSkin {
    let id = "talavera-sun"
    let name = "Talavera Sun"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: Paint.blue.opacity(0.09),
                   text: Paint.ink, secondaryText: Color(red: 0.16, green: 0.28, blue: 0.46),
                   separator: Paint.blue.opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View {
        Platter(c: c)
    }
}

enum Paint {
    static let ink = Color(red: 0.035, green: 0.13, blue: 0.32)
    static let blue = Color(red: 0.025, green: 0.23, blue: 0.65)
    static let clay = Color(red: 0.78, green: 0.24, blue: 0.09)
    static let leaf = Color(red: 0.01, green: 0.48, blue: 0.30)
    static let gold = Color(red: 1, green: 0.67, blue: 0.01)
    static let cream = Color(red: 1, green: 0.95, blue: 0.81)

    static func dot(_ g: inout GraphicsContext, _ p: CGPoint, _ r: CGFloat, _ color: Color) {
        g.fill(Path(ellipseIn: CGRect(x:p.x-r, y:p.y-r, width:2*r, height:1.94*r)), with:.color(color))
    }

    static func sun(_ g: GraphicsContext, _ p: CGPoint, _ diameter: CGFloat) {
        var brush = g
        brush.translateBy(x:p.x, y:p.y)
        brush.scaleBy(x:diameter/20, y:diameter/20)
        dot(&brush,.zero,10,blue)
        for i in 0..<8 {
            var ray = Path()
            ray.move(to:CGPoint(x:-2.45,y:-3.7))
            ray.addQuadCurve(to:CGPoint(x:0.5,y:i%2 == 0 ? -9.6 : -8.8), control:CGPoint(x:-1.8,y:-7))
            ray.addQuadCurve(to:CGPoint(x:2.5,y:-3.7), control:CGPoint(x:0.8,y:-6))
            brush.fill(ray,with:.color(i%2 == 0 ? gold : cream))
            brush.rotate(by:.degrees(45))
        }
        dot(&brush,.zero,5.2,clay)
        dot(&brush,CGPoint(x:-0.12,y:-0.3),3.95,gold)
    }

    static func sprig(_ g: GraphicsContext, _ p: CGPoint, _ angle: Double, _ length: CGFloat, _ color: Color) {
        var brush = g
        brush.translateBy(x:p.x,y:p.y)
        brush.rotate(by:.degrees(angle))
        brush.scaleBy(x:length/10,y:length/10)
        var shape = Path()
        shape.move(to:CGPoint(x:-5,y:0))
        shape.addQuadCurve(to:CGPoint(x:5,y:0),control:CGPoint(x:-1,y:-4.7))
        shape.addQuadCurve(to:CGPoint(x:-5,y:0),control:CGPoint(x:1.8,y:4.1))
        brush.fill(shape,with:.color(color))
    }

    static func pulse(_ t: Double, _ i: Int) -> Double {
        1 + 0.13 * sin(t * .pi / 2 - Double(i)*0.42)
    }

    static func wreath(_ r: CGRect, spacing: CGFloat) -> [CGPoint] {
        let corner = min(7, min(r.width,r.height)*0.23)
        var dots = [CGPoint]()
        for sign: CGFloat in [-1,1] {
            let dx = r.width-2*corner, dy = r.height-2*corner
            let nx = max(1,Int((dx/spacing).rounded()))
            let ny = max(1,Int((dy/spacing).rounded()))
            for i in 0...nx {
                dots.append(CGPoint(x:r.midX+sign*dx*(CGFloat(i)/CGFloat(nx)-0.5),y:r.midY-sign*r.height/2))
            }
            for i in 0...ny {
                dots.append(CGPoint(x:r.midX+sign*r.width/2,y:r.midY+sign*dy*(CGFloat(i)/CGFloat(ny)-0.5)))
            }
        }
        return dots
    }
}

struct Platter: View {
    let c: SkinContext
    var focus: CGRect? {
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default:
            guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
            return c.tiles[i]
        }
    }

    var body: some View {
        ZStack {
            Canvas { g,s in
                let bounds = CGRect(origin:.zero,size:s)
                let rim = Path(roundedRect:bounds,cornerRadius:10)
                g.fill(rim,with:.color(Paint.clay))
                let face = Path(roundedRect:bounds.insetBy(dx:1.2,dy:1.35),cornerRadius:9)
                g.fill(face,with:.linearGradient(Gradient(colors:[.white,Paint.cream,Color(red:0.96,green:0.83,blue:0.61)]),
                    startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)))
                for tile in c.tiles {
                    let plate = Path(roundedRect:tile,cornerRadius:min(16,tile.height/4,tile.width/4))
                    g.fill(plate,with:.linearGradient(Gradient(colors:[Color.white.opacity(0.88),Paint.cream.opacity(0.88)]),
                        startPoint:CGPoint(x:0,y:tile.minY),endPoint:CGPoint(x:0,y:tile.maxY)))
                    g.stroke(plate,with:.color(.white.opacity(0.52)),lineWidth:0.8)
                }
                artwork(&g,s)
                g.stroke(face,with:.linearGradient(Gradient(colors:[.white.opacity(0.85),.brown.opacity(0.35)]),
                    startPoint:.zero,endPoint:CGPoint(x:0,y:s.height)),lineWidth:0.8)
            }
            if let target = focus {
                PaintedRing(c: c, target: target)
                    .id([target.minX,target.minY,target.width,target.height])
            }
        }
    }

    func artwork(_ g: inout GraphicsContext, _ s: CGSize) {
        let side = c.edge != .bottom
        let length = side ? s.height : s.width
        let breadth = side ? s.width : s.height
        let controls = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
        let stops = controls.map { $0.insetBy(dx:-1.5,dy:-1.5) }
            + [c.separator?.insetBy(dx:-3,dy:-3)].compactMap { $0 }
        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            side ? CGPoint(x:across,y:along) : CGPoint(x:along,y:across)
        }
        func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
        func end(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
        var suns = [CGRect]()
        func place(_ p: CGPoint, _ maximum: CGFloat = 26) {
            let radius = Paint.availableRadius(p,s,c.tiles,stops+suns,maximum/2)
            guard radius >= 5 else { return }
            let frame = CGRect(x:p.x-radius,y:p.y-radius,width:radius*2,height:radius*2)
            if let focus, frame.intersects(focus.insetBy(dx:-2,dy:-2)) { return }
            Paint.sun(g,p,2*radius)
            suns.append(frame.insetBy(dx:-1,dy:-1))
        }

        if side, let pin = c.pinButton {
            for x in [pin.minX/2+0.5,(s.width+pin.maxX)/2-0.5] {
                place(CGPoint(x:x,y:min(15,(c.tiles.first?.minY ?? pin.maxY)/2+1)),30)
            }
        }
        // The centre of the gap is widest at the rounded ends of two plates.
        var joints: [CGFloat] = [8,length-10]
        for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
            joints.append((end(a)+start(b))/2)
            if start(b)-end(a) >= 13 { place(point((end(a)+start(b))/2,breadth/2)) }
        }
        if let divider = c.separator, let add = c.addButton {
            let edge = min(start(add),c.settingsButton.map(start) ?? start(add))
            let x = (end(divider)+3+edge-1.5)/2
            place(point(x,breadth/2))
            joints.append(side ? length-20 : x)
            if let last = c.tiles.last { joints.append((end(last)+start(divider))/2) }
        }
        for x in joints {
            let inset: CGFloat = x == length-10 && !side ? 10 : (side ? 7 : 8)
            for y in [inset,breadth-inset] { place(point(x,y),inset*2-3.4) }
        }

        let blocked = stops + suns + [focus?.insetBy(dx:-3,dy:-3)].compactMap { $0 }
        // Fit complete brushstrokes into each remaining stretch of rim.
        for rail in 0...1 {
            let cross = rail == 0 ? 4.1 : breadth-4.1
            var x: CGFloat = 7
            var index = 0
            while x < length-7 {
                let leaf = index % 2 == 1
                let width: CGFloat = leaf ? 14 : 5
                let p = point(x+width/2,cross)
                let rect = CGRect(x:p.x-(side ? 3 : width/2),y:p.y-(side ? width/2 : 3),
                                  width:side ? 6 : width,height:side ? width : 6)
                if x+width > length-6 { break }
                if let obstacle = blocked.first(where: { $0.intersects(rect) }) {
                    x = end(obstacle)+1
                    index = 0
                    continue
                }
                if leaf {
                    let tilt = (index%4 == 1 ? 9.0 : -9.0) + 2*sin(Double(index))
                    Paint.sprig(g,p,(side ? 90 : 0)+tilt,13.5,Paint.leaf)
                } else {
                    Paint.dot(&g,p,2.45,[Paint.blue,Paint.clay,Paint.gold][(index/2+rail)%3])
                }
                index += 1
                x += width+1.5
            }
        }
        for i in -1...1 {
            let p = point(length-4.6,breadth/2+CGFloat(i)*8)
            if Paint.availableRadius(p,s,c.tiles,blocked,2.5) >= 2.4 {
                Paint.dot(&g,p,2.4,i == 0 ? Paint.clay : Paint.blue)
            }
        }
    }
}

extension Paint {
    static func availableRadius(_ p: CGPoint, _ size: CGSize, _ tiles: [CGRect],
                                _ obstacles: [CGRect], _ limit: CGFloat) -> CGFloat {
        func distance(_ rect: CGRect, _ corner: CGFloat) -> CGFloat {
            let dx = max(0,abs(p.x-rect.midX)-rect.width/2+corner)
            let dy = max(0,abs(p.y-rect.midY)-rect.height/2+corner)
            return hypot(dx,dy)-corner
        }
        var radius = min(limit,min(p.x,p.y,size.width-p.x,size.height-p.y)-1.7)
        for tile in tiles {
            radius = min(radius,distance(tile,min(16,tile.height/4,tile.width/4))-0.25)
        }
        for obstacle in obstacles { radius = min(radius,distance(obstacle,0)) }
        return radius
    }

    static func revealSteps(_ count: Int) -> ClosedRange<Int> {
        1...max(1,count)
    }

    static func delay(_ count: Int) -> UInt64 {
        UInt64(max(17,min(36,1100/max(1,count)))) * 1_000_000
    }
}

struct PaintedRing: View {
    let c: SkinContext
    let target: CGRect
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 1

    var body: some View {
        let small = c.hoveredControl != nil || c.pressedControl != nil
        let down = c.pressedIndex != nil || c.pressedControl != nil
        let box = target.insetBy(dx:small ? -0.5 : 0.2,dy:small ? -0.5 : 0.2)
        let dots = Paint.wreath(box,spacing:small ? 5 : 7)
        let count = reduceMotion ? dots.count : shown
        DMAnimation(c, fps: 8) { time in
            Canvas { g,_ in
                let line = Path(roundedRect:box,cornerRadius:small ? 4 : 7)
                g.fill(line,with:.color(Paint.gold.opacity(down ? 0.29 : 0.12)))
                g.stroke(line,with:.color(Paint.cream),lineWidth:small ? 2.6 : 4.4)
                for (i,p) in dots.prefix(count).enumerated() {
                    let scale = count == dots.count && !reduceMotion ? Paint.pulse(time,i) : 1
                    Paint.dot(&g,p,(small ? 1.25 : 1.98)*scale,down || i%3 == 1 ? Paint.clay : Paint.blue)
                }
            }
        }
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            for n in Paint.revealSteps(dots.count) {
                if Task.isCancelled { return }
                shown = n
                if n < dots.count { try? await Task.sleep(nanoseconds:Paint.delay(dots.count)) }
            }
        }
    }
}
