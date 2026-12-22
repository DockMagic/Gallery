import DockMagicKit
import SwiftUI

struct PetalBreezeSkin: DockSkin {
    let id = "petal-breeze"
    let name = "Petal Breeze"

    var colors: SkinColors {
        SkinColors(palette: .plum, hover: .clear, pressed: .clear, selected: ink(0xcb4569, 0.10),
                   text: ink(primaryPlum), secondaryText: ink(secondaryPlum),
                   separator: ink(0x96385c, 0.38))
    }
    func background(_ c: SkinContext) -> some View {
        let garden = Garden(c)
        return ZStack {
            Canvas { g, _ in garden.sky(&g) }
            Drift(garden: garden, front: false, c: c)
            Canopy(garden: garden, far: false)
            Canopy(garden: garden, far: true)
            Canvas { g, _ in
                garden.bank(g)
                if let r = garden.focus { garden.highlight(&g, r) }
            }
        }.clipped()
    }

    func foreground(_ c: SkinContext) -> some View {
        Drift(garden: Garden(c), front: true, c: c)
    }
}

let primaryPlum = 0x40132f
let secondaryPlum = 0x5c1d40
func ink(_ rgb: Int, _ alpha: Double = 1) -> Color {
    Color(.sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: alpha)
}

struct Garden {
    let size: CGSize
    let side: Bool
    let right: Bool
    let occupied: [CGRect]
    let focus: CGRect?
    let pressed: Bool

    init(_ c: SkinContext) {
        size = c.size
        side = c.edge != .bottom
        right = c.edge == .right
        occupied = c.occupied
        pressed = c.pressedIndex != nil || c.pressedControl != nil
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
            focus = c.tiles[i]
        } else {
            switch c.pressedControl ?? c.hoveredControl {
            case .add: focus = c.addButton
            case .settings: focus = c.settingsButton
            case .pin: focus = c.pinButton
            default: focus = nil
            }
        }
    }
    var breadth: CGFloat { side ? size.width : size.height }
    var span: CGFloat { side ? size.height : size.width }
    var unit: CGFloat { max(0.25, min(2.2, breadth / (side ? 56 : 48))) }
    var branchLength: CGFloat { min(span * 0.48, (side ? 109 : 166) * unit) }
    func bounces(far: Bool) -> Bool {
        guard let r = focus else { return false }
        let position = side ? r.midY : r.midX
        return (position > span / 2) == far
    }

    func highlightFrame(_ rect: CGRect) -> CGRect {
        rect.insetBy(dx: 0.45 * unit, dy: 0.45 * unit)
    }
    var bounds: CGRect { CGRect(origin: .zero, size: size) }

    func sky(_ g: inout GraphicsContext) {
        let wash = Gradient(colors: [ink(0xffc1cd), ink(0xffe4dc), ink(0xfff6e6),
                                     ink(0xfff4e3), ink(0xffe5d9), ink(0xffbccb)])
        let end = side ? CGPoint(x: size.width,y: 0) : CGPoint(x: 0,y: size.height)
        g.fill(Path(bounds), with: .linearGradient(wash, startPoint: .zero, endPoint: end))
        let light = Gradient(colors: [ink(0xfffbe8, 0), ink(0xfffbe8, 0.48), ink(0xfffbe8, 0)])
        g.fill(Path(bounds), with: .linearGradient(light, startPoint: .zero, endPoint: CGPoint(x:size.width,y:size.height)))
        for i in 0..<Int(span / (7 * unit)) {
            let x = fraction(Double(i) * 0.618 + 0.2) * size.width
            let y = fraction(Double(i) * 0.259 + 0.1) * size.height
            let r = (0.6 + 4 * pow(fraction(Double(i) * 0.423), 4)) * unit
            g.fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(ink(0xfffef3,0.54)))
        }
    }

    func highlight(_ g: inout GraphicsContext, _ rect: CGRect) {
        let r = highlightFrame(rect)
        let radius = min(9 * unit, min(r.width,r.height) * 0.27)
        let shape = Path(roundedRect:r, cornerRadius:radius)
        let tint = Gradient(colors: [ink(0xffe6e6), ink(pressed ? 0xffafbd : 0xffc6d2)])
        g.fill(shape, with:.linearGradient(tint,startPoint:CGPoint(x:0,y:r.minY),endPoint:CGPoint(x:0,y:r.maxY)))
        g.stroke(Path(roundedRect:r.insetBy(dx:unit,dy:unit),cornerRadius:radius-unit),
                 with:.color(ink(0xfffbeb,0.95)),lineWidth:1.5*unit)
        g.stroke(shape, with:.color(ink(pressed ? 0x932549 : 0xd34d77)), lineWidth:(pressed ? 1.8 : 1.18)*unit)
    }

    func bank(_ context: GraphicsContext) {
        var g = context
        g.translateBy(x:0, y:size.height)
        g.scaleBy(x:unit,y:unit)
        let w = size.width/unit
        let h: CGFloat = side ? 1.25 : 1
        for row in 0..<2 {
            var path = Path()
            path.move(to:CGPoint(x:0,y:1))
            for i in 0...Int(w/3+1) {
                let x = CGFloat(i)*3
                let y = -h * (3.0 - 1.3*CGFloat(row) + 0.85*sin(x/21+CGFloat(row)*2) + 0.48*sin(x/8))
                path.addLine(to:CGPoint(x:x,y:y))
            }
            path.addLine(to:CGPoint(x:w+3,y:1))
            g.fill(path, with:.color(ink(row == 0 ? 0xfa94ac : 0xffc2c8, 0.66)))
        }
        let shades = [0xffe3e0,0xff9eb6,0xfff7ec,0xf984a1,0xffcdd7]
        for i in 0..<Int(w/2.25)+1 {
            let n = Double(i)
            let x = n*2.25+1.3*sin(n*8)
            let y = -h * (1.45 + 1.35*cos(n*2.75) + 0.72*cos(x/14) + 0.43*sin(x/5))
            petal(g, at: CGPoint(x:x,y:y), length:4.9+1.6*sin(n*5.5),
                  angle:sin(n*1.4)*0.56, fold:0.48+0.25*abs(sin(n)),
                  color:shades[i%5], alpha:0.86)
        }
    }
}

func fraction(_ x: Double) -> Double { x - floor(x) }

// The same notched petal forms a flower, drifts and settles.
let petalPath: Path = {
    var p = Path()
    p.move(to:CGPoint(x:-0.53,y:0))
    p.addCurve(to:CGPoint(x:0.51,y:-0.105),control1:CGPoint(x:-0.21,y:-0.38),control2:CGPoint(x:0.45,y:-0.53))
    p.addLine(to:CGPoint(x:0.36,y:0))
    p.addLine(to:CGPoint(x:0.51,y:0.095))
    p.addCurve(to:CGPoint(x:-0.53,y:0),control1:CGPoint(x:0.39,y:0.49),control2:CGPoint(x:-0.26,y:0.3))
    p.closeSubpath()
    return p
}()

func petal(_ context: GraphicsContext, at point: CGPoint, length: CGFloat, angle: Double,
           fold: CGFloat, color: Int, alpha: Double, rim: Bool = false) {
    var g = context
    g.translateBy(x:point.x,y:point.y)
    g.rotate(by:.radians(angle))
    g.scaleBy(x:length,y:length*fold)
    if rim {
        g.stroke(petalPath, with: .color(ink(0xfffaf1, alpha)), lineWidth: 0.29)
    }
    g.fill(petalPath, with: .color(ink(color,alpha)))
}

