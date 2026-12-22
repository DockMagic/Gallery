import SwiftUI
import DockMagicKit

struct DroneTankSkin: DockSkin {
    let id = "drone-tank"
    let name = "Drone Tank"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.08), text: .white,
                   secondaryText: Color(red: 0.89, green: 0.95, blue: 1),
                   separator: .white.opacity(0.5))
    }
    func background(_ c: SkinContext) -> some View { TankScene(c: c) }
}

struct Light {
    let day: Double

    static func daylight(_ hour: Double) -> Double {
        let u = min(1, max(0, min(hour - 6, 20 - hour) / 3))
        return u * u * (3 - 2 * u)
    }

    init(_ date: Date) {
        let clock = Calendar.current.dateComponents([.hour, .minute], from: date)
        day = Self.daylight(Double(clock.hour ?? 12) + Double(clock.minute ?? 0) / 60)
    }
    var beam: Color { Color(red: 0.65 - 0.61*day, green: 0.38 + 0.54*day, blue: 1) }
    var ice: Color { Color(red: 0.91 - 0.38*day, green: 0.8 + 0.2*day, blue: 1) }
    var deep: Color { Color(red: 0.20 - 0.19*day, green: 0.09 + 0.21*day, blue: 0.55) }
}

struct TankScene: View {
    let c: SkinContext
    @State private var school = School()

    var body: some View {
        let side = c.edge != .bottom
        let bounds = CGRect(origin: .zero, size: c.size)
        let water = Water(bounds: bounds, side: side,
                          obstacles: [c.separator, c.pinButton, c.addButton, c.settingsButton].compactMap { $0 })
        let index = c.pressedIndex ?? c.hoveredIndex
        let focus = index.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        TimelineView(.periodic(from: .now, by: 60)) { tick in
            let light = Light(tick.date)
            ZStack {
                Canvas { g, _ in
                    GridTank(bounds: bounds, side: side, light: light, focus: focus).paint(&g)
                }
                DMAnimation(c, fps: 10) { t in
                    let rays = school.frame(water: water, focus: focus, t: t)
                    Canvas { g, _ in
                        for ray in rays {
                            ray.draw(&g, light: light, side: side, t: t)
                        }
                    }
                }
                Canvas { g, _ in
                    for rect in c.tiles {
                        plate(&g, rect, light, active: rect == focus, pressed: c.pressedIndex != nil)
                    }
                    let control = c.pressedControl ?? c.hoveredControl
                    if let r = c.addButton { plate(&g, r, light, active: control == .add, pressed: c.pressedControl != nil) }
                    if let r = c.settingsButton { plate(&g, r, light, active: control == .settings, pressed: c.pressedControl != nil) }
                    if let r = c.pinButton { plate(&g, r, light, active: control == .pin, pressed: c.pressedControl != nil) }
                }
            }
        }
    }

    func plate(_ g: inout GraphicsContext, _ rect: CGRect, _ light: Light, active: Bool, pressed: Bool) {
        let radius = min(10, min(rect.width, rect.height)*0.22)
        let path = Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
        let ink = Color(red: 0.004, green: 0.016, blue: 0.063)
        let alpha = active ? 0.47 + 0.05 * light.day : 0.68
        if c.edge == .bottom {
            g.fill(path, with: .color(ink.opacity(alpha)))
        } else {
            g.fill(path, with: .linearGradient(Gradient(colors: [
                ink.opacity(0.35+0.05*light.day), ink.opacity(0.61+0.045*light.day), ink.opacity(0.64+0.045*light.day),
                ink.opacity(0.6+0.045*light.day), ink.opacity(0.35+0.05*light.day)
            ]), startPoint: CGPoint(x:rect.midX,y:rect.minY), endPoint: CGPoint(x:rect.midX,y:rect.maxY)))
        }
        if active {
            // A bright meniscus around the glass, leaving the face clear for type.
            for (width, alpha) in [(4.0,0.10),(2.5,0.2),(1.15,0.9)] {
                g.stroke(path, with: .color(light.beam.opacity(alpha)), lineWidth: width)
            }
            g.stroke(path, with: .linearGradient(Gradient(colors: [light.ice, light.beam.opacity(0.25), light.ice]),
                      startPoint: CGPoint(x: rect.minX,y: rect.minY), endPoint: CGPoint(x: rect.maxX,y: rect.maxY)), lineWidth: 0.9)
            if pressed { g.fill(path, with: .color(light.ice.opacity(0.12))) }
        } else {
            g.stroke(path, with: .color(light.ice.opacity(0.15)), lineWidth: 0.65)
        }
    }
}

extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

func glow(_ g: inout GraphicsContext, center: CGPoint, rx: CGFloat, ry: CGFloat, color: Color) {
    guard rx > 0, ry > 0 else { return }
    var ctx = g
    ctx.translateBy(x: center.x, y: center.y)
    ctx.scaleBy(x: rx, y: ry)
    ctx.fill(Path(CGRect(x: -1, y: -1, width: 2, height: 2)), with: .radialGradient(
        Gradient(colors: [color, color.opacity(0.48), color.opacity(0)]), center: .zero, startRadius: 0, endRadius: 1))
}
