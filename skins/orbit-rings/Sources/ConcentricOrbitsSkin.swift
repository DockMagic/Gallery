import DockMagicKit
import SwiftUI

struct ConcentricOrbitsSkin: DockSkin {
    let id = "concentric-orbits"
    let name = "Concentric Orbits"
    static let plum = Color(red: 0.151, green: 0.070, blue: 0.192)
    static let lavender = Color(red: 0.81, green: 0.68, blue: 1)
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear,
                   selected: Self.lavender.opacity(0.08), text: .white,
                   secondaryText: .white, separator: Self.lavender.opacity(0.44))
    }

    func background(_ c: SkinContext) -> some View {
        OrbitBar(c: c)
    }
}

struct Orbit {
    let rect: CGRect
    let index: Int
    let active: Bool
    let pressed: Bool
    let small: Bool

    var radius: Double { min(11, min(rect.width, rect.height) * (small ? 0.42 : 0.26)) }
    var speed: Double {
        (small ? 4 : 11) + (small ? 1 : 3) * (Double(index) * 0.618033989).truncatingRemainder(dividingBy: 1)
    }
    var perimeter: Double { 2 * (rect.width + rect.height - 4 * radius + Double.pi * radius) }

    // Walk two identical half-laps, reflecting the second through the centre.
    func position(_ time: Double) -> CGPoint {
        let r = radius
        let w = rect.width - 2*r
        let h = rect.height - 2*r
        let arc = Double.pi * r / 2
        let phase = (Double(index) * 0.382 + 0.16).truncatingRemainder(dividingBy: 1)
        let lap = (phase + time * speed / perimeter).truncatingRemainder(dividingBy: 1)
        let sign: Double = lap < 0.5 ? 1 : -1
        let d = (lap < 0.5 ? lap : lap - 0.5) * perimeter
        let x, y: Double
        if d < w {
            x = d - w/2
            y = -rect.height/2
        } else if d < w + arc {
            let a = (d-w)/r
            x = w/2 + r*sin(a)
            y = -h/2 - r*cos(a)
        } else if d < w + arc + h {
            x = rect.width/2
            y = d-w-arc-h/2
        } else {
            let a = (d-w-arc-h)/r
            x = w/2 + r*cos(a)
            y = h/2 + r*sin(a)
        }
        return CGPoint(x: rect.midX + sign*x, y: rect.midY + sign*y)
    }
}

struct OrbitBar: View {
    let c: SkinContext
    let ink = ConcentricOrbitsSkin.lavender

    var orbits: [Orbit] {
        var result = c.tiles.enumerated().map { i, frame in
            Orbit(rect: frame.insetBy(dx: c.edge == .bottom ? 0 : 0.5, dy: c.edge == .bottom ? 0 : 1), index: i, active: c.hoveredIndex == i || c.pressedIndex == i,
                  pressed: c.pressedIndex == i, small: false)
        }
        func control(_ frame: CGRect?, _ hover: Bool, _ press: Bool, _ index: Int) {
            guard let frame else { return }
            result.append(Orbit(rect: frame, index: index, active: hover || press, pressed: press, small: true))
        }
        control(c.addButton, c.hoveredControl == .add, c.pressedControl == .add, 101)
        control(c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings, 102)
        control(c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin, 103)
        return result.filter { min($0.rect.width, $0.rect.height) > 0 }
    }

    var body: some View {
        let paths = orbits
        ZStack {
            RoundedRectangle(cornerRadius: 17, style: .continuous).fill(ConcentricOrbitsSkin.plum)
            Canvas { g, _ in
                for o in paths {
                    let track = Path(roundedRect: o.rect, cornerRadius: o.radius, style: .circular)
                    if o.active {
                        g.fill(track, with: .color(ink.opacity(o.pressed ? 0.19 : 0.10)))
                        g.stroke(track, with: .color(ink.opacity(0.18)), lineWidth: 3.5)
                    }
                    g.stroke(track, with: .color(ink.opacity(o.active ? 1 : 0.54)), lineWidth: o.active ? 1.35 : 0.8)
                }
            }
            DMAnimation(c, fps: 10) { time in
                Canvas { g, _ in
                    for o in paths {
                        let p = o.position(time)
                        let r: CGFloat = o.small ? 1.65 : (o.active ? 2.75 : 2.25)
                        func disc(_ size: CGFloat) -> Path {
                            Path(ellipseIn: CGRect(x: p.x-size, y: p.y-size, width: 2*size, height: 2*size))
                        }
                        if o.active {
                            let halo = r * 3.4
                            g.fill(disc(halo), with: .radialGradient(Gradient(colors: [ink, ink.opacity(0)]), center: p, startRadius: 0, endRadius: halo))
                        }
                        g.fill(disc(r), with: .color(o.active ? .white : Color(red: 0.92, green: 0.84, blue: 1)))
                    }
                }
            }
        }
    }
}
