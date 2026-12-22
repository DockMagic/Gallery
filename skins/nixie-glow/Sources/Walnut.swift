import SwiftUI

extension GraphicsContext {
    func wash(_ path: Path, _ colors: [Color], _ start: CGPoint, _ end: CGPoint) {
        fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: start, endPoint: end))
    }
    func metal(_ path: Path, in r: CGRect, hot: Bool = false) {
        let tones = hot ? [0x783709, 0xffbe4d, 0xffedaa, 0xfb931b, 0xb6500a, 0xffcf64, 0x843107]
                        : [0x4d240f, 0xb67330, 0xffda88, 0xad6e29, 0x70360f, 0xe2a755, 0x52250e]
        wash(path, tones.map { ink($0) }, CGPoint(x:r.minX, y:r.midY), CGPoint(x:r.maxX, y:r.midY))
    }
}

func walnut(_ g: inout GraphicsContext, _ s: CGSize, _ side: Bool) {
    let board = CGRect(origin: .zero, size: s)
    let depth = side ? s.width : s.height
    let length = side ? s.height : s.width
    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        side ? CGPoint(x:v, y:u) : CGPoint(x:u, y:v)
    }
    g.wash(Path(board), [0x34180f, 0x6b3921, 0x462114, 0x32150c, 0x67301a, 0x34160d].map { ink($0) },
           point(0,0), point(0,depth))
    // Long, tapered grain bands with occasional swells in the cut.
    for row in -3...Int(depth / 1.55) + 3 {
        let n = CGFloat(row)
        var grain = Path()
        func fibre(_ u: CGFloat) -> CGPoint {
            let wave = 1.7 * sin(u * 0.046 + n * 0.21) + 1.1 * sin(u * 0.018 + n * 0.7)
            return point(u, n * 1.55 + wave + 0.45 * sin(n * 37.7 + u * 0.16))
        }
        grain.move(to: fibre(0))
        for u in stride(from: CGFloat(5), through: length + 5, by: 5) { grain.addLine(to: fibre(u)) }
        g.stroke(grain, with: .color(row % 3 == 0 ? ink(0xffad62, 0.19) : ink(0x160705, 0.34)),
                 lineWidth: 0.85 + 0.48 * sin(n * 12.1))
    }
    g.stroke(Path(roundedRect: board.insetBy(dx: 1, dy: 1), cornerRadius: 8),
             with: .color(ink(0xffc082, 0.34)), lineWidth: 1.2)
    g.stroke(Path(roundedRect: board.insetBy(dx: 2.5, dy: 2.5), cornerRadius: 6.5),
             with: .color(ink(0x1b0903, 0.65)), lineWidth: 1)
}

func bezel(_ g: inout GraphicsContext, _ r: CGRect, _ active: Bool) {
    let d = min(r.width, r.height)
    let ring = CGRect(x:r.midX - d/2, y:r.midY - d/2, width:d, height:d)
    g.fill(Path(ellipseIn:ring.insetBy(dx:-1,dy:-1)), with:.color(ink(0x180b08)))
    g.metal(Path(ellipseIn:ring), in:ring, hot:active)
    let lens = Path(ellipseIn:ring.insetBy(dx:d * 0.08,dy:d * 0.08))
    g.wash(lens, active ? [ink(0x341511), ink(0xa64108)] : [ink(0x130f11), ink(0x432318)],
           CGPoint(x:r.midX,y:r.minY), CGPoint(x:r.midX,y:r.maxY))
}
