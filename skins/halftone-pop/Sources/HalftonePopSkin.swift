import SwiftUI
import DockMagicKit

struct HalftonePopSkin: DockSkin {
    let id = "halftone-pop"
    let name = "Halftone Pop"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: PrintInk.blue.opacity(0.09),
                   text: .black, secondaryText: .black, separator: .black)
    }
    func background(_ c: SkinContext) -> some View { ComicStrip(c: c) }
}

enum PrintInk {
    static let blue = Color(red: 0, green: 0.79, blue: 1)
    static let pink = Color(red: 1, green: 0.02, blue: 0.44)
    static let yellow = Color(red: 1, green: 0.87, blue: 0.06)
    static let response = 0.28
    static let damping = 0.64

    static func pulse(_ t: Double) -> Double {
        0.89 + 0.11 * sin(t * .pi / 9)
    }

    // Walk all four sides independently so wide panels have sharp, evenly spaced rays.
    static func burst(_ rect: CGRect) -> Path {
        let d = min(rect.width, rect.height)
        let corners = [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
                       CGPoint(x: rect.maxX, y: rect.maxY), CGPoint(x: rect.minX, y: rect.maxY)]
        var path = Path()
        path.move(to: corners[0])
        for i in 0..<4 {
            let a = corners[i], b = corners[(i+1)%4]
            let dx = b.x-a.x, dy = b.y-a.y
            let length = max(1, hypot(dx,dy))
            let n = max(3, Int((length / max(12,d*0.34)).rounded()))
            for j in 0..<n {
                let u = (CGFloat(j) + (j.isMultiple(of: 2) ? 0.38 : 0.6)) / CGFloat(n)
                let limit: CGFloat = rect.width > 1.4*d ? (i.isMultiple(of: 2) ? 5.5 : 2) : 8
                let depth = min(limit,d*0.18) * (j.isMultiple(of: 2) ? 1 : 0.74) / length
                path.addLine(to: CGPoint(x:a.x+dx*u-dy*depth, y:a.y+dy*u+dx*depth))
                let v = CGFloat(j+1)/CGFloat(n)
                path.addLine(to: CGPoint(x:a.x+dx*v, y:a.y+dy*v))
            }
        }
        path.closeSubpath()
        return path
    }
}

struct ComicStrip: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let horizontal = c.edge == .bottom
        let breadth = horizontal ? c.size.height : c.size.width
        let length = horizontal ? c.size.width : c.size.height
        let pitch = min(10,max(7,breadth/6))
        let masks = c.tiles.map { $0.insetBy(dx:pitch*0.34,dy:pitch*0.34) }
        let frame = RoundedRectangle(cornerRadius: 6)
        ZStack(alignment: .topLeading) {
            PrintInk.yellow
            DMAnimation(c, fps: 6) { time in
                Canvas { g, _ in
                    let pulse = PrintInk.pulse(time)
                    var cyan = Path(), pink = Path()
                    for row in 0...Int(2*breadth/pitch)+1 {
                        let y = CGFloat(row)*pitch/2
                        for col in 0...Int(length/pitch)+1 {
                            let x = (CGFloat(col)+(row.isMultiple(of: 2) ? 0 : 0.5))*pitch
                            let p = horizontal ? CGPoint(x:x,y:y) : CGPoint(x:y,y:x)
                            if masks.contains(where: { $0.contains(p) }) { continue }
                            let wave = sin(x/max(1,breadth)*1.5 + 2*y/max(1,breadth))
                            let r = pitch * (0.12 + 0.21*abs(wave)) * pulse
                            let box = CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)
                            if wave > 0 { cyan.addEllipse(in:box) }
                            else { pink.addEllipse(in:box) }
                        }
                    }
                    g.fill(cyan,with:.color(PrintInk.blue))
                    g.fill(pink,with:.color(PrintInk.pink))
                }
            }
            Canvas { g, _ in
                for end in [false,true] {
                    for k in 0..<9 {
                        let offset = breadth * (0.08 + CGFloat(k)*0.105)
                        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                            let u = end ? length-x : x
                            return horizontal ? CGPoint(x:u,y:y) : CGPoint(x:y,y:u)
                        }
                        var ray = Path()
                        ray.move(to:point(0,offset-1.4))
                        ray.addLine(to:point(min(length*0.28,breadth*(k%3 == 0 ? 0.94 : 0.48)),offset*0.82+breadth*0.09))
                        ray.addLine(to:point(0,offset+1.4))
                        ray.closeSubpath()
                        g.fill(ray,with:.color(.black))
                    }
                }
            }
            ForEach(c.tiles.indices,id: \.self) { index in
                panel(c.tiles[index], active: c.hoveredIndex == index, down: c.pressedIndex == index)
            }
            if let r = c.pinButton { panel(r, active:c.hoveredControl == .pin, down:c.pressedControl == .pin, small:true) }
            if let r = c.addButton { panel(r, active:c.hoveredControl == .add, down:c.pressedControl == .add, small:true) }
            if let r = c.settingsButton { panel(r, active:c.hoveredControl == .settings, down:c.pressedControl == .settings, small:true) }
            frame.strokeBorder(.black,lineWidth:2.5)
        }.clipShape(frame)
    }

    func panel(_ r: CGRect, active: Bool, down: Bool, small: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: small ? 3 : 4)
        let lit = active || down
        return ZStack {
            shape.fill(.white)
            if small {
                shape.fill(down ? PrintInk.pink : PrintInk.blue).opacity(lit ? 1 : 0)
            } else {
                Canvas { g, size in
                    let bounds = CGRect(origin:.zero,size:size)
                    let burst = PrintInk.burst(bounds.insetBy(dx:1,dy:1))
                    g.fill(Path(bounds),with:.color(down ? PrintInk.blue : PrintInk.pink))
                    g.fill(burst,with:.color(.white))
                    g.stroke(burst,with:.color(.black),style:StrokeStyle(lineWidth:1.25,lineJoin:.round))
                }
                .scaleEffect(lit ? (down ? 0.99 : 1) : 0.72)
                .opacity(lit ? 1 : 0)
                .mask {
                    // Keep ink out of the reading area even during the spring.
                    let wide = r.width > 1.4*r.height
                    Canvas { g, size in
                        let box = CGRect(origin: .zero,size:size)
                        var ring = Path(box)
                        ring.addRect(box.insetBy(dx: wide ? 3.5 : 10,dy: wide ? 7 : 10))
                        g.fill(ring,with:.color(.white),style:FillStyle(eoFill:true))
                    }
                }
                .animation(reduced ? nil : .spring(response:PrintInk.response,dampingFraction:PrintInk.damping),value:lit)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(.black,lineWidth:small ? 1.5 : 2))
        .background(shape.fill(.black).offset(x:1,y:1))
        .frame(width:r.width,height:r.height)
        .position(x:r.midX,y:r.midY)
    }
}
