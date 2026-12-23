import SwiftUI

func ink(_ hex: Int) -> Color {
    Color(.sRGB, red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
          blue: Double(hex & 255) / 255)
}

struct Dye {
    let dark, wall, edge, lit: Color

    init(_ a: Int, _ b: Int, _ c: Int, _ d: Int) {
        dark = ink(a)
        wall = ink(b)
        edge = ink(c)
        lit = ink(d)
    }
    static let lagoon = Dye(0x042A34, 0x08636B, 0x26B5AD, 0x91E4CB)
    static let sea = Dye(0x082432, 0x10485A, 0x278698, 0x80CCCE)
    static let vermilion = Dye(0x691E20, 0xB63526, 0xFC6B45, 0xFFBB7E)
    static let saffron = Dye(0x783812, 0xC46A1E, 0xF5AD38, 0xFFE497)
    static let mint = Dye(0x0F4244, 0x217971, 0x62C6A7, 0xCDF1BE)
}

let cream = ink(0xFFF2D8)
let hollow = ink(0x102A2B)
let shadow = ink(0x27151A)
let turn = Double.pi * 2

func shifted(_ path: Path, _ x: Double, _ y: Double) -> Path {
    path.applying(CGAffineTransform(translationX: x, y: y))
}

func line(_ g: inout GraphicsContext, _ path: Path, _ color: Color, _ w: Double) {
    g.stroke(path, with: .color(color),
             style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
}

// The dark face is the upright paper. Its cut edge catches the light above it.
func strip(_ g: inout GraphicsContext, _ path: Path, _ dye: Dye,
           _ w: Double, height: Double = 1) {
    line(&g, shifted(path, 0.36 * height, 0.84 * height), shadow.opacity(0.52), w + 0.85 * height)
    line(&g, shifted(path, 0.15 * height, 0.48 * height), dye.dark, w + 0.42 * height)
    line(&g, path, dye.wall, w + 0.22 * height)
    line(&g, shifted(path, -0.12 * height, -0.28 * height), dye.edge, w * 0.74)
    line(&g, shifted(path, -0.2 * height, -0.47 * height), dye.lit, w * 0.33)
}

// Archimedean spiral, drawn from the free end inwards. As the turn count
// drops the innermost cut end rotates back through the winding.
func spiral(_ center: CGPoint, _ rx: Double, _ ry: Double, _ angle: Double,
            _ turns: Double, _ sign: Double) -> Path {
    var path = Path()
    let count = max(24, Int(ceil(32 * turns)))
    for i in 0...count {
        let t = Double(i) / Double(count)
        let a = angle + sign * turns * turn * t
        let r = 1 - 0.92 * t
        let point = CGPoint(x: center.x + rx * r * cos(a), y: center.y + ry * r * sin(a))
        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
}

func roll(_ g: inout GraphicsContext, at c: CGPoint, rx: Double, ry: Double,
          dye: Dye, angle: Double, turns: Double, sign: Double, weight: Double) {
    let rim = Path(ellipseIn: CGRect(x: c.x-rx, y: c.y-ry, width: 2*rx, height: 2*ry))
    g.fill(shifted(rim, 0.5, 1.1), with: .color(shadow.opacity(0.64)))
    g.fill(rim, with: .linearGradient(Gradient(colors: [dye.dark, dye.wall, dye.dark]),
                                     startPoint: CGPoint(x: c.x-rx, y: c.y-ry),
                                     endPoint: CGPoint(x: c.x+rx, y: c.y+ry)))
    strip(&g, rim, dye, weight, height: 0.85)
    let winding = spiral(c, rx, ry, angle, turns, sign)
    strip(&g, winding, dye, weight * 0.83, height: 0.7)
}

struct Variation {
    var state: UInt64
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 40) / 16777216
    }
}
