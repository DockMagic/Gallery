import SwiftUI

extension Color {
    static func pelt(_ hex: Int) -> Color {
        Color(red: Double((hex >> 16) & 255) / 255,
              green: Double((hex >> 8) & 255) / 255,
              blue: Double(hex & 255) / 255)
    }
}

struct Rosette: View, Animatable {
    var phase, pressure: CGFloat
    let seed: Int
    let track: FurTrack
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(phase, pressure) }
        set { phase = newValue.first; pressure = newValue.second }
    }

    var body: some View {
        Canvas { g, _ in
            g.translateBy(x: -track.outside.minX, y: -track.outside.minY)
            let warmth = min(1, phase * 1.4 + pressure)
            // Successive layers of tawny underfur, with a light inner lip.
            let layers: [(CGFloat, Color)] = [
                (0.34 - warmth*0.21, Color.pelt(0xa35319).opacity(0.30 + warmth * 0.52)),
                (0.53 - warmth * 0.15, Color(red: 0.87 + 0.10*warmth, green: 0.57 - 0.17*warmth, blue: 0.20 - 0.17*warmth)),
                (0.69 - warmth * 0.06, Color(red: 1, green: 0.72 - 0.32*warmth, blue: 0.37 - 0.34*warmth)),
                (0.87, Color(red: 1, green: 0.83 - 0.225*warmth, blue: 0.46 - 0.39*warmth)),
                (0.95, .pelt(0xffebb6))
            ]
            let n = Int(ceil(track.length / 1.25))
            let sections = (0..<n).map { track.section(CGFloat($0) * track.length / CGFloat(n)) }
            for (depth, color) in layers {
                var path = Path()
                for (i, section) in sections.enumerated() {
                    let ripple = 0.13 * sin(CGFloat(i)*0.31 + CGFloat(seed)) * (1-depth)
                    let p = section.at(depth + ripple)
                    if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
                path.closeSubpath()
                g.fill(path, with: .color(color))
            }
            g.fill(Path(roundedRect: track.face, cornerRadius: track.faceRadius),
                   with: .linearGradient(Gradient(colors: [.pelt(0xfffae7), .pelt(0xfff1d0)]),
                                         startPoint: CGPoint(x:0,y:track.face.minY),
                                         endPoint: CGPoint(x:0,y:track.face.maxY)))

            let patches = track.patches(seed: seed, phase: phase, pressure: pressure)
            let samples = max(24, Int(track.length * 2 / CGFloat(patches.count)))
            for (i, arc) in patches.enumerated() {
                drawArc(&g, range: arc, number: i, samples: samples)
            }
        }
        .frame(width: track.outside.width, height: track.outside.height)
        .position(x: track.outside.midX, y: track.outside.midY)
    }

    func drawArc(_ g: inout GraphicsContext, range: ClosedRange<CGFloat>, number: Int, samples n: Int) {
        let span = range.upperBound - range.lowerBound
        // Hold the sample count steady as the arc extends so its nap travels with it.
        var rng = PeltRandom(seed + number * 39)
        let k = rng.unit() * 24
        var outline = [CGPoint](), inner = [CGPoint](), shade = [CGPoint](), roots = [CGPoint]()
        for i in 0...n {
            let s = CGFloat(i) * span / CGFloat(n)
            let section = track.section(range.lowerBound + s)
            let tooth = CGFloat(i) * 0.44
            let lobe = sin(tooth*0.31+k) * 0.083 + sin(tooth*0.73-k) * 0.048
            let hair = (rng.unit() - 0.5) * 0.16
            let center = 0.36 + 0.09 * sin(tooth * 0.23 + k) + pressure * 0.245 - phase * 0.05
            let end = min(1, min(s, span-s) / min(5.5, span*0.42))
            let cap = sqrt(1 - (1-end)*(1-end))
            let join = max(0, phase*10-9)
            let width = (0.347 + lobe - pressure * 0.092 - phase * 0.017) * (cap + (1-cap)*join)
            let a = max(0.025, center - width + hair*cap)
            let b = min(0.94, center + width + (rng.unit()-0.5)*0.19*cap)
            outline.append(section.at(a))
            inner.append(section.at(b))
            shade.append(section.at(min(0.99, b + 0.085*cap)))
            roots.append(section.at(a + (b-a)*(0.26+hair*1.4)))
        }
        func ribbon(_ left: [CGPoint], _ right: [CGPoint], _ ink: Color) {
            var path = Path()
            path.addLines(left)
            for p in right.reversed() { path.addLine(to:p) }
            path.closeSubpath()
            g.fill(path, with: .color(ink))
        }
        ribbon(outline, shade, Color.pelt(0x5b260c).opacity(0.55))
        ribbon(outline, inner, .pelt(0x0c0604))
        ribbon(outline, roots, .pelt(0x352219))
    }
}
