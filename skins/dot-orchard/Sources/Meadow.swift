import SwiftUI

struct Landscape {
    let size: CGSize
    let side: Bool
    var breadth: Double { side ? size.width : size.height }
    var pitch: Double { min(2.85, max(1.45, breadth / 23)) }
    var sun: CGPoint {
        CGPoint(x: size.width * (side ? 0.68 : 0.29),
                y: side ? min(size.height * 0.19, breadth * 1.45) : breadth * 0.24)
    }

    // All heights are measured from the top, including on a vertical Dock.
    func ridges(x: Double) -> [Double] {
        let u = x / max(1, breadth)
        let h = size.height
        let a = sin(u * 1.55 + 0.85) * 0.087 + sin(u * 3.2) * 0.035
        let b = sin(u * 1.78 - 1.1) * 0.111 + sin(u * 4.7) * 0.025
        let c = cos(u * 2.26) * 0.091 + sin(u * 5.8) * 0.028
        if side {
            let relief = min(breadth, h * 0.175)
            return [h * 0.39 + relief * (a - u * 0.27),
                    h * 0.48 + relief * (b + u * 0.30),
                    h * 0.65 + relief * (c - u * 0.45),
                    h * 0.83 + relief * (a + u * 0.19)]
        }
        return [h * (0.45 + a), h * (0.57 + b), h * (0.72 + c), h * (0.91 + a)]
    }

    func draw(_ context: inout GraphicsContext, palette p: Daylight) {
        guard size.width > 0, size.height > 0 else { return }
        let bounds = CGRect(origin: .zero, size: size)
        context.fill(Path(bounds), with: .color(Pigment.linen.color))
        let colors = p.pigments + [Pigment.linen, Pigment(0xfffef4)]
        // Thin colour beneath broken strokes leaves warm flecks between them.
        let horizon = size.height * (side ? 0.40 : 0.52)
        let sky = Gradient(colors: [p[.sky].color.opacity(0.66), p[.air].color.opacity(0.45),
                                    p[.light].color.opacity(0.4)])
        context.fill(Path(bounds), with: .linearGradient(sky, startPoint: .zero,
                                                        endPoint: CGPoint(x: 0, y: horizon)))
        for band in 0..<4 {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height))
            for x in stride(from: 0.0, through: size.width + 2, by: 2) {
                path.addLine(to: CGPoint(x: x, y: ridges(x: x)[band]))
            }
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.closeSubpath()
            context.fill(path, with: .color(colors[4 + band].color.opacity(0.57)))
        }

        // Group like pigments into a handful of fills, independent of the dot count.
        let strokes = colors.map { _ in CGMutablePath() }
        var random = Scatter()
        let step = pitch
        let center = sun
        let radius = breadth * (side ? 0.156 : 0.115)
        // Repeated swatch indices weight the mix. Linen and white follow the ten daylight colours.
        let skyHigh = [0, 0, 0, 0, 1, 1, 1, 2, 10]
        let skyLow = [1, 1, 2, 2, 2, 3, 10, 11]
        let mist = [2, 2, 2, 10, 11, 11, 1]
        let field = [[4, 4, 4, 4, 1, 2, 5, 10], [5, 5, 5, 5, 3, 6, 9, 10],
                     [6, 6, 6, 6, 5, 5, 7, 9], [7, 7, 7, 6, 6, 5, 9, 10]]
        for i in -1...Int(ceil(size.width / step)) {
            let column = Double(i) * step
            let hills = ridges(x: column)
            let cloud = horizon * (0.54 + 0.16 * sin(column / breadth * 2.4))
            let puff = 0.085 * (1 + cos(column / breadth * 5.5)) * min(horizon, breadth)
            for j in -1...Int(ceil(size.height / step)) {
                let x = column + (random.next() - 0.5) * step * 0.94
                let y = (Double(j) + random.next() * 0.94) * step
                let scale = random.next()
                var r = step * (0.31 + 0.32 * scale)
                let chance = random.next()
                let sample = random.next()
                let row = y + (random.next() - 0.5) * step * 2.6
                let index: Int
                if row < hills[0] {
                    let d = hypot(x - center.x, y - center.y) / radius
                    if d < 1 {
                        index = chance < 0.64 ? 11 : 3
                        r *= 1.18
                    } else if d < 2.8 && chance < (2.8 - d) * 0.51 {
                        index = sample < 0.58 ? 3 : 10
                    } else {
                        let bank = abs(y - cloud) < puff ? mist : (chance < y / horizon ? skyLow : skyHigh)
                        index = bank[Int(sample * Double(bank.count))]
                    }
                } else {
                    let band = row > hills[3] ? 3 : row > hills[2] ? 2 : row > hills[1] ? 1 : 0
                    index = field[band][Int(sample * 8)]
                }
                strokes[index].addEllipse(in: CGRect(x: x - r, y: y - r, width: 2*r, height: 1.92*r))
            }
        }
        for k in colors.indices {
            context.fill(Path(strokes[k]), with: .color(colors[k].color.opacity(0.93)))
        }

        // Small sprays of wildflowers among the nearest grasses.
        let count = max(1, Int((side ? size.height * 0.34 : size.width) / (step * 9)))
        for i in 0..<count {
            let fraction = (Double(i) + random.next()) / Double(count)
            let x = (side ? random.next() : fraction) * size.width
            let y = (side ? 0.66 + fraction * 0.34 : 0.84 + 0.15 * random.next()) * size.height
            let petal = colors[[8, 11, 9, 11, 8][i % 5]].color
            for _ in 0..<5 {
                let dx = x + step * (random.next() - 0.5) * 4.8
                let dy = y + step * (random.next() - 0.5) * 3.1
                let r = step * (0.35 + 0.46 * random.next())
                context.fill(Path(ellipseIn: CGRect(x: dx-r, y: dy-r, width: 2*r, height: 2*r)),
                             with: .color(petal))
            }
        }
    }
}

struct StillMeadow: View, Equatable {
    let side: Bool
    let palette: Daylight
    var body: some View {
        Canvas { context, size in
            Landscape(size: size, side: side).draw(&context, palette: palette)
        }
    }
}
