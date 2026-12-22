import DockMagicKit
import SwiftUI

struct ContourLinesSkin: DockSkin {
    let id = "contour-lines"
    let name = "Contour Lines"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: Relief.clay.opacity(0.12),
                   selected: Relief.clay.opacity(0.09),
                   text: Color(red: 1, green: 0.96, blue: 0.89),
                   secondaryText: Color(red: 0.94, green: 0.81, blue: 0.72),
                   separator: Relief.peach.opacity(0.55))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack {
            Relief.earth
            DMAnimation(c, fps: 6) { t in
                Canvas { g, size in
                    Relief.draw(&g, size, c.edge != .bottom, t)
                }
            }
            Canvas { g, size in
                for (i, tile) in c.tiles.enumerated() {
                    let active = i == (c.pressedIndex ?? c.hoveredIndex)
                    let plate = Path(roundedRect: tile, cornerRadius: min(tile.width, tile.height)*0.23)
                    g.fill(plate, with: .color(Relief.earth.opacity(active ? 0.83 : 0.69)))
                    if active {
                        Relief.summit(&g, tile, size, c.edge != .bottom)
                    }
                }
                if let divider = c.separator {
                    g.fill(Path(divider), with: .color(Relief.earth.opacity(0.76)))
                }
                for (frame, control) in [(c.addButton, SkinControl.add), (c.settingsButton, .settings), (c.pinButton, .pin)] {
                    if let frame {
                        let disk = Path(ellipseIn: frame)
                        g.fill(disk, with: .color(Relief.earth.opacity(0.73)))
                        if c.hoveredControl == control || c.pressedControl == control {
                            g.stroke(disk, with: .color(Relief.peach), lineWidth: 1)
                        }
                    }
                }
            }
        }
    }
}

enum Relief {
    static let earth = Color(red: 0.105, green: 0.052, blue: 0.041)
    static let clay = Color(red: 1, green: 0.49, blue: 0.32)
    static let peach = Color(red: 1, green: 0.78, blue: 0.56)

    // Equal-height curves of cos(pi*x) + cos(pi*y). Neighbouring
    // maxima and minima share a diamond-shaped saddle boundary.
    static let loops: [[CGPoint]] = (0..<8).map { level in
        let radius = sqrt((Double(level)+0.62)/8)
        return (0..<72).map { i in
            let a = Double(i)*Double.pi/36
            let u = asin(radius*cos(a))/Double.pi
            let v = asin(radius*sin(a))/Double.pi
            return CGPoint(x: 2*u, y: 2*v)
        }
    }

    static func warp(_ x: Double, _ y: Double, _ phase: Double) -> CGPoint {
        let a = x + 0.12*sin(4.3*y + x + phase) + 0.045*cos(7*y - 2*x - phase)
        let b = y + 0.24*sin(2.5*a - phase) + 0.09*cos(5*a + phase)
            + 0.032*sin(10*a + 3*y + phase)
        return CGPoint(x: a, y: b)
    }

    static let speed = 0.085
    static func major(_ level: Int) -> Bool { level % 5 == 0 }

    static func draw(_ g: inout GraphicsContext, _ size: CGSize, _ side: Bool, _ t: Double) {
        let width = side ? size.height : size.width
        let height = side ? size.width : size.height
        let sx = max(92, height*2.05)
        let sy = max(46, height*1.06)
        let phase = t * speed
        var thin = Path()
        var thick = Path()
        for col in -1...Int(width/sx)+1 {
            for row in -2...2 where (col+row).isMultiple(of: 2) {
                for (level, loop) in loops.enumerated() {

                    let center = Double(row)+0.08
                    let reach = abs(loop[0].x)+0.37
                    if abs(center) > reach + height/(2*sy) { continue }
                    var line = Path()
                    for (i, p) in loop.enumerated() {
                        let q = warp(Double(col)+0.55+p.x, center+p.y, phase)
                        let x = q.x*sx
                        let y = height*0.5+q.y*sy
                        let point = side ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y)
                        if i == 0 { line.move(to: point) } else { line.addLine(to: point) }
                    }
                    line.closeSubpath()
                    let index = row.isMultiple(of: 2) ? level : 15-level
                    if major(index) { thick.addPath(line) } else { thin.addPath(line) }
                }
            }
        }
        for (path, weight, alpha) in [(thin, 0.78, 0.66), (thick, 1.32, 0.86)] {
            g.stroke(path, with: .color(clay.opacity(0.105)), lineWidth: weight+3)
            g.stroke(path, with: .color(clay.opacity(alpha)), lineWidth: weight)
        }
    }

    // Stretch the long flanks while keeping the summit ends soft.
    static func ridge(_ rect: CGRect) -> Path {
        var path = Path()
        let a = rect.width/2
        let b = rect.height/2
        let radius = min(a,b)
        for i in 0..<128 {
            let t = Double(i)*Double.pi/64
            let u = cos(t), v = sin(t)
            let wave = 0.52*sin(5*t+0.6) + 0.27*cos(8*t)
            let x = (a-radius)*cbrt(u) + radius*cbrt(u) + wave*u
            let y = (b-radius)*cbrt(v) + radius*cbrt(v) + wave*v
            let p = CGPoint(x: rect.midX+x, y: rect.midY+y)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    static func summit(_ g: inout GraphicsContext, _ r: CGRect, _ size: CGSize, _ side: Bool) {
        let outer = r.insetBy(dx: -2, dy: -2).intersection(CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1))
        g.fill(Path(roundedRect: outer, cornerRadius: min(r.width,r.height)*0.33), with: .color(clay.opacity(0.13)))
        for i in 0..<3 {
            let gap = CGFloat(i)*2.35
            let ring = ridge(outer.insetBy(dx: gap, dy: gap))
            g.stroke(ring, with: .color(clay.opacity(0.16)), lineWidth: 3)
            g.stroke(ring, with: .color(i == 1 ? peach : clay.opacity(i == 0 ? 0.95 : 0.74)), lineWidth: i == 1 ? 1.25 : 0.8)
        }
        let x = side ? outer.minX+5 : outer.midX
        let y = side ? outer.midY : outer.minY+4
        var mark = Path()
        mark.move(to: CGPoint(x: x, y: y-4))
        mark.addLine(to: CGPoint(x: x+5, y: y+4))
        mark.addLine(to: CGPoint(x: x-5, y: y+4))
        mark.closeSubpath()
        g.stroke(mark, with: .color(earth), style: StrokeStyle(lineWidth: 3, lineJoin: .round))
        g.fill(mark, with: .color(peach))
    }
}
