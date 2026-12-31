import DockMagicKit
import SwiftUI

extension GraphicsContext {
    func cast(_ r: CGRect, _ radius: CGFloat, _ tones: [Int], across: Bool = false) {
        let start = CGPoint(x: r.minX, y: r.minY)
        let end = across ? CGPoint(x: r.maxX, y: r.minY) : CGPoint(x: r.minX, y: r.maxY)
        let path = Path(roundedRect: r, cornerRadius: radius)
        fill(path, with: .linearGradient(Gradient(colors: tones.map { Color(ink: $0) }),
                                       startPoint: start, endPoint: end))
    }

    func pool(_ r: CGRect, _ ink: Int, opacity: Double) {
        guard r.width > 0, r.height > 0, opacity > 0 else { return }
        var light = self
        light.translateBy(x: r.midX, y: r.midY)
        light.scaleBy(x: r.width/2, y: r.height/2)
        let tint = Color(ink: ink)
        let fade = Gradient(colors: [tint.opacity(opacity), tint.opacity(opacity * 0.48), tint.opacity(0)])
        light.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                   with: .radialGradient(fade, center: .zero, startRadius: 0, endRadius: 1))
    }
}

struct Hull: View {
    let c: SkinContext
    let bays: [Berth]
    let side: Bool

    var body: some View {
        Canvas { g, size in
            let r = CGRect(origin: .zero, size: size)
            let thickness = min(size.width, size.height)
            let u = thickness / 77
            let radius = thickness * 0.415
            // One stepped, sunken channel in the shell widens into the tile seats.
            g.cast(r, radius, [0xfff9db,0xe7c99f,0xb18a62,0x87654e])
            g.cast(r.insetBy(dx: 0.9*u, dy: 1*u), radius-u,
                   [0xfff9e3,0xf3dfbd,0xeed4ab,0xf2dcbb,0xd1ae85])
            let trench = r.insetBy(dx: 4.5*u, dy: 3.3*u)
            g.cast(trench.offsetBy(dx: 0, dy: u),radius-4*u,[0xd6b791,0xfffae2])
            g.cast(trench, radius-4*u, [0x9c8067,0xe3c9af,0xddbea0,0xa99077], across: side)
            g.cast(trench.insetBy(dx: 2*u, dy: 2*u),radius-6*u,
                   [0xc3a58b,0xe3cbb1,0xedd8ba,0xc3a58b], across: side)
            for b in bays {
                let seat = b.face.insetBy(dx: -2.2*u, dy: -1.9*u)
                g.cast(seat.offsetBy(dx: 0, dy: 1.5*u), b.radius+2*u, [0xe6cba7,0xffedcd])
                g.cast(seat, b.radius+2*u, [0x9e8061,0xc1a481,0xe1c399,0xa38366])
            }
            func button(_ frame: CGRect?, _ over: Bool, _ down: Bool) {
                guard let f = frame else { return }
                let d = min(f.width, f.height)
                let a = CGRect(x: f.midX - d/2, y: f.midY - d/2, width: d, height: d)
                let outer = a.insetBy(dx: -1.6*u, dy: -1.6*u)
                g.cast(outer.offsetBy(dx: 0, dy: u),d,[0xc2a27c,0xfff0d0])
                g.cast(outer,d,[0x927359,0xbaa07a,0xdaba94])
                let key = a.offsetBy(dx: 0, dy: down ? u : (over ? -u : 0))
                g.cast(key, d, [0xfffbed,0xe6ccac,0x987555])
                g.cast(key.insetBy(dx: u, dy: u).offsetBy(dx: 0, dy: -0.6*u),d,
                       over || down ? [0xffe7bd,0xffb976] : [0xfffff4,0xf2dfc1])
            }
            button(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
            button(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
            button(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
        }
    }
}

struct Moulding: View, Animatable {
    let bay: Berth
    var rise: CGFloat
    var animatableData: CGFloat {
        get { rise }
        set { rise = newValue }
    }
    var body: some View {
        Canvas { g, size in
            let u = bay.unit
            let localX = bay.canvasMargin - bay.face.minX
            let localY = bay.canvasMargin - bay.face.minY
            let r = bay.raisedFace(rise).offsetBy(dx: localX, dy: localY)
            let front = bay.plainFace(rise).offsetBy(dx: localX, dy: localY)
            let radius = bay.radius
            let shade = Path(roundedRect: r, cornerRadius: radius)
            var shadow = g
            shadow.addFilter(.shadow(color: Color(ink: 0x783811).opacity(0.46 + 0.39 * Double(rise)),
                                     radius: 1.25*u + 0.9*rise, x: 0.4*u, y: 1.25*u + rise * bay.lift))
            shadow.fill(shade, with: .color(Color(ink: 0x89634a)))

            // A warm undercut becomes visible as the cap rises out of the seat.
            if rise > 0 {
                var recess = g
                recess.opacity = Double(rise)
                let underside = r.offsetBy(dx: 0, dy: rise * bay.lift + 0.7*u)
                recess.fill(Path(roundedRect: underside, cornerRadius: radius),
                             with: .linearGradient(Gradient(colors: [Color(ink: 0x602d13), Color(ink: 0xb76b37)]),
                                                   startPoint: CGPoint(x: r.midX, y: r.maxY-1),
                                                   endPoint: CGPoint(x: r.midX, y: underside.maxY)))
            }
            g.cast(r, radius, [0xfffef0,0xffeacb,0xe0c6a2,0xb08c6c])
            let b = bay.bevel
            let roll = r.insetBy(dx: 1.05*b,dy: 1.3*b).offsetBy(dx: 0,dy: -0.6*b)
            g.cast(roll,radius-b,[0xe7caa3,0xfff5e1,0xfff3dc,0xd5b894],across:true)
            g.cast(front,bay.frontRadius,[0xfffef7,0xfff7e9,0xfff5e2,0xf7e7ce])
        }
    }
}
