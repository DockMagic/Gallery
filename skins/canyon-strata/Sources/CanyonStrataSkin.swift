import DockMagicKit
import SwiftUI

struct CanyonStrataSkin: DockSkin {
    let id = "canyon-strata"
    let name = "Canyon Strata"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: stone(0xffb171, 0.035), text: .white,
                   secondaryText: stone(0xfff7ef), separator: stone(0xffd5ab, 0.65))
    }

    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        return ZStack {
            Canvas { g, size in
                Strata.draw(&g, size, side, c.edge == .right)
                for r in c.occupied {
                    g.fill(Strata.plate(r), with: .color(stone(0x260d1c, 0.68)))
                }
            }
            DMAnimation(c, fps: 2) { time in
                let a = Strata.light(time)
                LinearGradient(colors: [stone(0xff963b, a), stone(0xff963b, 0.14-a)],
                               startPoint: side ? .top : .leading, endPoint: side ? .bottom : .trailing)
            }
            Canvas { g, _ in
                func highlight(_ r: CGRect, pressed: Bool) {
                    let p = Strata.plate(r)
                    g.fill(p, with: .color(stone(0xffac66, pressed ? 0.06 : 0.12)))
                    g.stroke(p, with: .color(stone(0xffdaaa, pressed ? 0.98 : 0.75)), lineWidth: 1.3)
                }
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    highlight(c.tiles[i], pressed: c.pressedIndex != nil)
                }
                if let control = c.pressedControl ?? c.hoveredControl {
                    let frame = control == .add ? c.addButton : control == .settings ? c.settingsButton : c.pinButton
                    if let frame { highlight(frame, pressed: c.pressedControl != nil) }
                }
            }
        }
    }
}

private func stone(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255,
          blue: Double(hex&255)/255, opacity: alpha)
}

enum Strata {
    static func light(_ t: Double) -> Double {
        0.07 + 0.065 * cos(t * .pi / 48)
    }

    static func plate(_ r: CGRect) -> Path {
        Path(roundedRect: r.insetBy(dx: -0.5, dy: -0.5),
             cornerRadius: min(r.width, r.height)*0.19, style: .continuous)
    }

    // The two harmonics pinch and fan out the beds without reversing their order.
    static func level(_ u: Double, _ x: Double, _ side: Bool) -> Double {
        let sweep = side ? sin(1.22*x + 0.63*sin(1.62*x)) : sin(1.35*x + 0.64*sin(0.87*x))
        let fold = side ? cos(2.43*x+0.8) : sin(2.19*x+1.6)
        return u + 0.19*sin(.pi*u)*sweep + 0.059*sin(2 * .pi*u)*fold
    }

    static func draw(_ g: inout GraphicsContext, _ size: CGSize, _ side: Bool, _ right: Bool) {
        let length = side ? size.height : size.width
        let depth = side ? size.width : size.height
        guard depth > 0, length > 0 else { return }
        let count = max(32, Int(ceil(length/3)))
        let span = max(3.8, length/depth)
        func point(_ i: Int, _ u: Double) -> CGPoint {
            let f = Double(i)/Double(count)
            let y = depth * level(u, span*f + (right ? 2.1 : 0.32), side)
            return side ? CGPoint(x: right ? depth-y : y, y: length*f) : CGPoint(x: length*f, y: y)
        }
        let beds: [(Double, Int)] = [
            (0,0xffd397),(0.024,0xe88a55),(0.069,0xb94c2d),(0.112,0xef9361),
            (0.129,0xffc690),(0.15,0xda7047),(0.224,0xa9412d),(0.25,0x833029),
            (0.34,0x5b1e24),(0.374,0x91302a),(0.406,0xc95836),(0.48,0xe27b50),
            (0.5,0xffbd89),(0.515,0xbb4c30),(0.59,0x973127),(0.617,0x712225),
            (0.74,0x481520),(0.76,0x9e3829),(0.84,0xd36541),(0.876,0xf39865),
            (0.894,0xffdbab),(0.92,0xb84c32),(0.971,0x782425)]
        for (u, hex) in beds {
            var p = Path()
            p.move(to: point(0,u))
            for i in 1...count { p.addLine(to: point(i,u)) }
            p.addLine(to: point(count,1))
            p.addLine(to: point(0,1))
            p.closeSubpath()
            g.fill(p, with: .color(stone(hex)))
        }
        // Feather shadow into the two deepest seams.
        for u in [0.374,0.76] {
            for j in 1...12 {
                var shadow = Path()
                let v = u - Double(j)*0.009
                shadow.move(to: point(0,v))
                for i in 1...count { shadow.addLine(to: point(i,v)) }
                for i in (0...count).reversed() { shadow.addLine(to: point(i,u)) }
                shadow.closeSubpath()
                g.fill(shadow, with: .color(stone(0x280a1a,0.055)))
            }
        }
    }
}
