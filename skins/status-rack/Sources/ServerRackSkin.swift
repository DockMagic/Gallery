import DockMagicKit
import SwiftUI

struct ServerRackSkin: DockSkin {
    let id = "server-rack"
    let name = "Server Rack"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }
    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.045), text: .white,
                   secondaryText: Rack.ink, separator: .white.opacity(0.28))
    }
    func background(_ c: SkinContext) -> some View { RackView(c: c) }
}

enum Rack {
    static let ink = Color(white: 0.84)
    static let green = Color(red: 0.29, green: 1, blue: 0.62)
    static let blue = Color(red: 0.28, green: 0.74, blue: 1)
    static func face(_ hot: Bool, _ down: Bool) -> [Color] {
        let lift = down ? 0.045 : hot ? 0.105 : 0
        return [0.215, 0.163, 0.133].map {
            Color(red: $0 + lift, green: $0 + lift + 0.012, blue: $0 + lift + 0.03)
        }
    }
    static func light(_ t: Double, _ i: Int) -> Double {
        let phase = (t + Double(i)*2.73).truncatingRemainder(dividingBy: 5.1 + Double(i%5)*0.7)
        let pulse = max(0, 1 - abs(phase - 0.48)/0.48)
        return 0.72 + 0.28 * cos(pulse * .pi)
    }
    static func travel(_ t: Double) -> Double {
        let x = min(1, max(0, t / 1.45))
        return x*x*(3 - 2*x)
    }
    static func strip(_ length: CGFloat) -> CGFloat { max(0, min(42, length * 0.62, length - 15)) }
}

struct RackView: View {
    let c: SkinContext
    @State private var entered = Date.now
    var body: some View {
        ZStack {
            Canvas { g, size in
                metal(&g, CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5), 10,
                      [Color(white: 0.13), Color(white: 0.038), Color(white: 0.082)])
                for (i, tile) in c.tiles.enumerated() {
                    let (ctx, w, h) = local(g, tile)
                    var unit = ctx
                    panel(&unit, w, h, i)
                }
                for (box, hot, down) in [
                    (c.addButton, c.hoveredControl == .add, c.pressedControl == .add),
                    (c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings),
                    (c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin)
                ] {
                    if let box { metal(&g, box, 4, Rack.face(hot, down)) }
                }
            }
            DMAnimation(c, fps: c.hoveredIndex == nil ? 6 : 10) { t in
                Canvas { g, _ in
                    let age = Date.now.timeIntervalSince(entered)
                    for (i, tile) in c.tiles.enumerated() {
                        let (ctx, w, h) = local(g, tile)
                        var unit = ctx
                        lamps(&unit, w, h, i, t, age)
                    }
                }
            }
        }
        .onChange(of: c.hoveredIndex) { entered = .now }
    }

    // Draw all panels along the local x axis with the status rail on the outside.
    func local(_ g: GraphicsContext, _ r: CGRect) -> (GraphicsContext, CGFloat, CGFloat) {
        var ctx = g
        if c.edge == .bottom {
            ctx.translateBy(x: r.minX, y: r.maxY)
            ctx.scaleBy(x: 1, y: -1)
            return (ctx, r.width, r.height)
        }
        ctx.translateBy(x: c.edge == .left ? r.minX : r.maxX, y: r.minY)
        ctx.rotate(by: .degrees(90))
        if c.edge == .left { ctx.scaleBy(x: 1, y: -1) }
        return (ctx, r.height, r.width)
    }

    func metal(_ g: inout GraphicsContext, _ r: CGRect, _ radius: CGFloat, _ colors: [Color]) {
        let path = Path(roundedRect: r, cornerRadius: radius)
        g.stroke(path, with: .color(.black), lineWidth: 2)
        g.fill(path, with: .linearGradient(Gradient(colors: colors),
            startPoint: CGPoint(x: 0, y: r.minY), endPoint: CGPoint(x: 0, y: r.maxY)))
        g.stroke(Path(roundedRect: r.insetBy(dx: 0.45, dy: 0.45), cornerRadius: radius - 0.45),
                 with: .color(.white.opacity(0.19)), lineWidth: 0.75)
    }

    func panel(_ g: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ i: Int) {
        let hot = i == c.hoveredIndex
        let rect = CGRect(x: 0.6, y: -2, width: w-1.2, height: h+4)
        metal(&g, rect, 5, Rack.face(hot, i == c.pressedIndex))
        let span = Rack.strip(w)
        let x = (w-span)/2
        let rail = CGRect(x: x, y: -1, width: span, height: 4.5)
        g.fill(Path(roundedRect: rail, cornerRadius: 2), with: .color(.black.opacity(0.72)))
        let count = min(9, max(0, Int((span - (span < 18 ? 10 : 14))/3)))
        for j in 0..<count {
            let slot = CGRect(x: x+2+CGFloat(j)*3, y: -0.35, width: 1.5, height: 3.2)
            g.fill(Path(roundedRect: slot.offsetBy(dx: 0.55, dy: 0.45), cornerRadius: 0.7), with: .color(.white.opacity(0.36)))
            g.fill(Path(roundedRect: slot, cornerRadius: 0.7), with: .color(.black))
        }
        for end in [5.0, w-5] {
            let hole = CGRect(x: end-2.3, y: -1.05, width: 4.6, height: 4.6)
            g.fill(Path(ellipseIn: hole), with: .color(.black))
            g.fill(Path(ellipseIn: hole.insetBy(dx: 0.5, dy: 0.5)), with: .color(.white.opacity(0.66)))
            var slit = Path()
            slit.move(to: CGPoint(x: end-0.8, y: 0.5))
            slit.addLine(to: CGPoint(x: end+0.8, y: 2))
            g.stroke(slit, with: .color(.black), lineWidth: 0.7)
        }
        if hot {
            g.stroke(Path(roundedRect: rect.insetBy(dx: 0.6, dy: 0.6), cornerRadius: 4.5),
                     with: .color(Rack.blue.opacity(0.74)), lineWidth: 1)
        }
    }

    func lamps(_ g: inout GraphicsContext, _ w: CGFloat, _ h: CGFloat, _ i: Int, _ t: Double, _ age: Double) {
        let span = Rack.strip(w)
        for j in 0..<(span < 18 ? 2 : 3) {
            let x = (w+span)/2 - (span < 18 ? 2.5 : 3) - CGFloat(j)*4
            let dot = CGRect(x: x-1.35, y: -0.1, width: 2.7, height: 2.7)
            let color = (j == 0 ? Rack.blue : Rack.green).opacity(Rack.light(t, i*3+j))
            g.fill(Path(ellipseIn: dot.insetBy(dx: -1, dy: -1)), with: .color(color.opacity(0.18)))
            g.fill(Path(ellipseIn: dot), with: .color(color))
        }
        guard i == c.hoveredIndex else { return }
        let length = max(0, w-12)
        let n = min(6, max(2, Int(length/5)))
        let start = 6 + (length - CGFloat(n)*3)*Rack.travel(age)
        for j in 0..<n {
            let led = CGRect(x: start+CGFloat(j)*3, y: h-1.65, width: 2.2, height: 2.3)
            g.fill(Path(roundedRect: led, cornerRadius: 0.45),
                   with: .color(j == n-1 ? Rack.green : Rack.blue.opacity(0.48+0.52*Double(j)/Double(n))))
        }
    }
}
