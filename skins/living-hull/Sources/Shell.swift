import SwiftUI
import DockMagicKit

func wash(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(nacre)), startPoint: a, endPoint: b)
}

func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

enum Shell {
    static func paint(_ g: inout GraphicsContext, layout: HullLayout, context c: SkinContext) {
        let side = layout.side
        let end = side ? point(layout.span, 0) : point(0, layout.span)
        let outline = layout.contour
        g.fill(outline, with: wash([0x549693, 0x153b46, 0x0a1f31, 0x102b35, 0x524060], .zero, end))
        g.stroke(outline, with: wash([0x9cdec8, 0x235060, 0x806783], .zero, end), lineWidth: 3.6)
        // Radial folds around the control sockets, continuous with the mantle.
        if let cut = c.separator {
            var joint = g
            joint.translateBy(x: cut.midX, y: cut.midY)
            if side { joint.rotate(by: .degrees(90)) }
            let h = layout.span / 2
            for s in [CGFloat(-1), 1] {
                var j = joint
                j.scaleBy(x: 1, y: s)
                var fin = Path()
                fin.move(to: point(0, 0))
                fin.addCurve(to: point(19, h - 1), control1: point(1, h * 0.79), control2: point(7, h - 4))
                fin.addQuadCurve(to: point(-7, h - 3), control: point(9, h + 2))
                fin.addQuadCurve(to: .zero, control: point(-1, h * 0.7))
                j.fill(fin, with: wash([0x101b32,0x386770,0x79b5aa,0x225263,0x11293b], point(-3,h-6),point(3,h-12)))
            }
        }
        if let add = c.addButton, let settings = c.settingsButton {
            var cap = g
            let center = point((add.midX+settings.midX)*0.5,(add.midY+settings.midY)*0.5)
            cap.translateBy(x: center.x, y: center.y)
            if side { cap.rotate(by: .degrees(90)) }
            let reach = layout.length - (side ? center.y : center.x)
            flutes(cap, halfWidth: min(reach,layout.span*0.53), span: layout.span)
        }
        if let pin = c.pinButton {
            var base = g
            base.translateBy(x: pin.midX, y: pin.midY)
            base.rotate(by: .degrees(-90))
            flutes(base, halfWidth: min(pin.midY,layout.span*0.28), span: layout.span)
        }
        func seat(_ rect: CGRect?, _ active: Bool, _ down: Bool) {
            guard let rect else { return }
            var ctx = g
            ctx.translateBy(x: rect.midX, y: rect.midY)
            let r = min(rect.width,rect.height) / 2
            let dx = r + (side ? 2 : 5.5)
            let dy = r + (side ? 4 : 1.2)
            let a = point(-dx * 0.32, -dy), b = point(dx * 0.33, dy)
            let socket = Path(ellipseIn: CGRect(x: -dx,y: -dy,width: 2*dx,height: 2*dy))
            ctx.fill(socket,with: wash([0x081c29,0x376770,0x987394,0x2d8588,0x0c2837],a,b))
            ctx.stroke(socket,with: .color(nacre(0x071425)),lineWidth: 0.8)
            let face = socket.boundingRect.insetBy(dx: dx - r + 0.45,dy: dy - r + 0.45)
            let pool = down ? [0x06141c,0x423753] : (active ? [0x092435, 0x156269] : [0x081523,0x193442])
            ctx.fill(Path(ellipseIn: face),with: wash(pool,a,b))
        }
        seat(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        seat(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
        seat(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
    }

    static func flutes(_ context: GraphicsContext, halfWidth w: CGFloat, span: CGFloat) {
        let h = span / 2
        for sign in [CGFloat(-1), 1] {
            var g = context
            g.scaleBy(x: 1, y: sign)
            var lip = Path()
            lip.move(to: point(-w,0))
            lip.addCurve(to: point(0,h-1),control1: point(-w*0.48,h*0.27),control2: point(-w,h*0.84))
            lip.addCurve(to: point(-w,0),control1: point(-w*1.05,h),control2: point(-w,h*0.84))
            let pearl = [0x17293c,0x417e85,0xa3d9c0,0x488d8a,0x51375b,0x122839]
            g.stroke(lip,with: .color(nacre(0x081324)),lineWidth: 1.6)
            g.fill(lip,with: wash(pearl,point(-w,h*0.4),point(-w*0.52,h*0.56)))
            var wing = Path()
            wing.move(to: point(w*0.34,0))
            wing.addCurve(to: point(w*0.49,h*0.91),control1: point(w*1.15,h*0.07),control2: point(w*0.99,h*0.52))
            wing.addQuadCurve(to: point(w*0.34,0),control: point(w*0.76,h*0.25))
            g.stroke(wing,with: .color(nacre(0x081324)),lineWidth: 1.5)
            g.fill(wing,with: wash(pearl,point(w*0.97,h*0.30),point(w*0.48,h*0.47)))
        }
    }
}
