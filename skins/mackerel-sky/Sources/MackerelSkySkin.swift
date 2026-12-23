import DockMagicKit
import SwiftUI

struct MackerelSkySkin: DockSkin {
    let id = "mackerel-sky"
    let name = "Mackerel Sky"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 17) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink.opacity(0.07),
                   text: ink, secondaryText: Color(red: 0.14, green: 0.31, blue: 0.48),
                   separator: ink.opacity(0.48))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let unit = Sky.unit(side ? c.size.width : c.size.height)
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            Canvas { g, size in
                Sky.field(&g, size, unit)
                for (i, r) in c.tiles.enumerated() where i != active {
                    Sky.pane(&g, r, unit, side)
                }
                for (button, frame) in [(SkinControl.add, c.addButton), (.settings, c.settingsButton), (.pin, c.pinButton)] {
                    if let frame {
                        let hot = c.hoveredControl == button || c.pressedControl == button
                        g.fill(Path(ellipseIn: frame), with: .color(hot ? peach.opacity(c.pressedControl == button ? 0.95 : 0.65) : .white.opacity(0.48)))
                    }
                }
            }
            if let active, c.tiles.indices.contains(active) {
                Sunset(c: c, r: c.tiles[active], unit: unit, side: side).id(active)
            }
        }.clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
    }
}

private let ink = Color(red: 0.033, green: 0.16, blue: 0.34)
private let peach = Color(red: 1, green: 0.52, blue: 0.37)
private let gold = Color(red: 1, green: 0.78, blue: 0.35)
private let blue = Color(red: 0.42, green: 0.69, blue: 0.89)

private struct Sunset: View {
    let c: SkinContext
    let r: CGRect
    let unit: CGFloat
    let side: Bool
    @State private var began: Date?
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        DMAnimation(c, fps: 10) { t in
            let age = still || t == 0 ? 3 : -(began?.timeIntervalSinceNow ?? -3)
            let shift = still || t == 0 ? 0 : 2.3 * sin(t * 0.85)
            Canvas { g, _ in
                Sky.pane(&g, r, unit, side, shift, max(0, min(1, age / 1.5)), c.pressedIndex != nil)
            }
        }.onAppear { began = Date() }
    }
}

enum Sky {
    static func unit(_ thickness: CGFloat) -> CGFloat { min(1.8, max(0.82, thickness / 54)) }

    static func field(_ g: inout GraphicsContext, _ size: CGSize, _ u: CGFloat) {
        let box = CGRect(origin: .zero, size: size)
        g.fill(Path(box), with: .linearGradient(Gradient(colors: [Color(red: 0.69, green: 0.86, blue: 1), blue]), startPoint: .zero, endPoint: CGPoint(x: size.width * 0.08, y: size.height)))
        let pitch = 16 * u
        for row in 0...Int(size.height / (6*u)) + 1 {
            var clouds = Path()
            for col in -1...Int(size.width / pitch) + 1 {
                let x = CGFloat(col) * pitch + (row.isMultiple(of: 2) ? 0 : pitch/2)
                let y = CGFloat(row) * 6*u + 1.3*u*sin(x/29 + CGFloat(row)*0.4)
                clouds.addEllipse(in: CGRect(x: x, y: y-4*u, width: pitch*0.94, height: 10*u))
                clouds.addEllipse(in: CGRect(x: x+3*u, y: y-6*u, width: 9*u, height: 9*u))
            }
            let p = CGPoint(x: 0, y: CGFloat(row)*6*u)
            g.fill(clouds, with: .linearGradient(Gradient(colors: [.white.opacity(0.95), blue.opacity(0.69)]), startPoint: CGPoint(x: 0, y: p.y-6*u), endPoint: CGPoint(x: 0, y: p.y+2*u)))
        }
    }

    static func count(_ length: CGFloat, _ u: CGFloat) -> Int {
        max(2, Int((length / (13*u)).rounded()))
    }

    static func cloud(_ r: CGRect, _ u: CGFloat, _ side: Bool, _ shift: CGFloat) -> Path {
        let core = r.insetBy(dx: (side ? 3.25 : 2.5)*u, dy: (side ? 2.85 : 2.45)*u)
        var path = Path(roundedRect: core, cornerRadius: 7*u)
        for vertical in [false, true] {
            let length = vertical ? core.height : core.width
            let n = count(length, u)
            let pitch = length / CGFloat(n)
            for i in 0..<n {
                let phase = (CGFloat(i)+0.5)/CGFloat(n)
                let along = length*phase + shift*sin(.pi*phase)
                for flip in [false,true] {
                    let margin = vertical ? core.minX - r.minX : core.minY - r.minY
                    let depth = min(margin + 2.8, (vertical == side ? 4.65 : 4.05)*u)
                    let radius = pitch * (i.isMultiple(of: 2) ? 0.59 : 0.55)
                    let offset = 0.7*u + 0.45*u*sin(CGFloat(i)*2.4 + (flip ? 1 : 0))
                    let x = vertical ? (flip ? core.maxX-offset : core.minX+offset) : core.minX+along
                    let y = vertical ? core.minY+along : (flip ? core.maxY-offset : core.minY+offset)
                    let dx = vertical ? depth : radius
                    let dy = vertical ? radius : depth
                    path.addEllipse(in: CGRect(x: x-dx, y: y-dy, width: 2*dx, height: 2*dy))
                }
            }
        }
        return path
    }

    static func pane(_ g: inout GraphicsContext, _ r: CGRect, _ u: CGFloat, _ side: Bool,
                     _ shift: CGFloat = 0, _ progress: Double? = nil, _ pressed: Bool = false) {
        let shape = cloud(r, u, side, shift)
        let top = CGPoint(x: r.midX, y: r.minY)
        let bottom = CGPoint(x: r.midX, y: r.maxY)
        g.fill(shape.offsetBy(dx: 0, dy: 1.8*u), with: .color(ink.opacity(0.29)))
        g.fill(shape, with: .linearGradient(Gradient(colors: [.white, Color(red: 0.76, green: 0.88, blue: 0.99)]), startPoint: top, endPoint: bottom))
        if let progress {
            let reach = pressed ? 1 : 0.46 + 0.54*progress
            let start = CGPoint(x: r.minX, y: r.minY)
            let end = CGPoint(x: r.minX + r.width*reach, y: r.minY + r.height*reach)
            let tail = pressed ? peach : gold.opacity(0.48 + 0.52*progress)
            g.fill(shape, with: .linearGradient(Gradient(colors: [pressed ? .orange : peach, gold, peach, tail]), startPoint: start, endPoint: end))
        }
        let inset = min(3.8, 3.4*u)
        let face = Path(roundedRect: r.insetBy(dx: inset, dy: inset), cornerRadius: 6*u)
        let mist = Path(roundedRect: r.insetBy(dx: inset-1.2, dy: inset-1.2), cornerRadius: 7*u)
        g.fill(mist, with: .color(.white.opacity(pressed ? 0.22 : 0.49)))
        let haze = Color(red: 0.91, green: 0.96, blue: 1)
        let warm = Color(red: 1, green: pressed ? 0.85 : 0.94, blue: pressed ? 0.74 : 0.87)
        g.fill(face, with: .linearGradient(Gradient(colors: [.white, progress == nil ? haze : warm]), startPoint: top, endPoint: bottom))
    }
}
