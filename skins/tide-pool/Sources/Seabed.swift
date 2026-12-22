import SwiftUI

// Stable positions when the Dock changes length.
private struct Grain {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }
}

extension CGPoint {
    func shift(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: x + dx, y: y + dy) }
    func polar(_ angle: Double, _ radius: Double) -> CGPoint {
        shift(cos(angle) * radius, sin(angle) * radius)
    }
}

extension GraphicsContext {
    mutating func bead(_ p: CGPoint, _ r: CGFloat, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x: p.x-r, y: p.y-r, width: 2*r, height: 2*r)), with: .color(color))
    }
}

private func cobble(_ g: inout GraphicsContext, _ random: inout Grain, _ center: CGPoint,
                    _ w: CGFloat, _ h: CGFloat, exposed: Bool) {
    let tilt = (random.next() - 0.5) * (exposed ? 0.56 : 1.35)
    let dx = cos(tilt), dy = sin(tilt)
    var points = [CGPoint]()
    for i in 0..<9 {
        let a = (CGFloat(i) + random.next() * 0.36) * .pi * 2 / 9
        let scale = 0.75 + 0.42 * random.next()
        let x = w * cos(a) * scale, y = h * sin(a) * scale
        points.append(center.shift(x * dx - y * dy, x * dy + y * dx))
    }
    func mid(_ i: Int) -> CGPoint {
        let a = points[i], b = points[(i+1)%9]
        return CGPoint(x: (a.x+b.x)/2, y: (a.y+b.y)/2)
    }
    var shape = Path()
    shape.move(to: mid(8))
    for i in points.indices { shape.addQuadCurve(to: mid(i), control: points[i]) }
    shape.closeSubpath()
    let tone = random.next()
    if !exposed {
        let shade = tone < 0.28 ? 0x226059 : (tone < 0.65 ? 0x1a5660 : 0x174450)
        g.fill(shape, with: .linearGradient(Gradient(colors: [sea(shade), sea(0x023441)]),
                                          startPoint: center.shift(-w*0.35, -h), endPoint: center.shift(0, h)))
        return
    }
    let face = tone < 0.24 ? 0x4a514d : (tone < 0.72 ? 0x35454c : 0x243240)
    g.stroke(shape, with: .color(sea(0x001620, 0.75)), lineWidth: 1.55)
    g.fill(shape, with: .radialGradient(Gradient(colors: [sea(face), sea(0x15232c), sea(0x080f1a)]),
                                      center: center.shift(-w*0.31, -h*0.46), startRadius: 0, endRadius: 1.52*h))
    var glint = Path()
    glint.move(to: mid(4))
    glint.addQuadCurve(to: mid(5), control: points[5])
    glint.addQuadCurve(to: mid(6), control: points[6])
    g.stroke(glint, with: .color(sea(0x79999a, 0.22 + 0.26*tone)), lineWidth: 0.75)
    for _ in 0..<5 {
        let p = center.shift(w * (random.next()-0.57), h * (random.next()-0.55))
        g.bead(p, 0.23 + 0.57*random.next(), random.next() > 0.5 ? sea(0x829b9e, 0.31) : sea(0x020910, 0.7))
    }
}

extension PoolLayout {
    func drawBed(_ g: inout GraphicsContext) {
        let area = CGRect(x: 0, y: 0, width: length, height: depth)
        guard depth > 0, length > 0 else { return }
        let scale = min(1.35, max(0.5, depth/74))
        g.fill(Path(area), with: .color(sea(0x042332)))
        var bed = Grain(seed: 830)
        var x: CGFloat = -5
        while x < length + 14 {
            var y: CGFloat = -3
            while y < depth + 12 {
                let r = (3.2 + 9 * bed.next())*scale
                let p = CGPoint(x: x + 9*bed.next()*scale, y: y)
                cobble(&g, &bed, p, r*1.16, r*0.84, exposed: false)
                y += r * 1.5
            }
            x += 12.6 * scale
        }
        let water = Gradient(colors: [sea(0x005456, 0.91), sea(0x004a51, 0.60),
                                       sea(0x003e50, 0.56), sea(0x01344a, 0.65),
                                       sea(0x00474e, 0.62), sea(0x005b56, 0.91)])
        g.fill(Path(area), with: .linearGradient(water, startPoint: .zero, endPoint: CGPoint(x: 0, y: depth)))
        for _ in 0..<Int(length * depth / (85*scale*scale)) {
            let p = CGPoint(x: bed.next()*length, y: bed.next()*depth)
            g.bead(p, (0.2 + 0.81*bed.next())*scale, sea(0x52a4a7, bed.next()*0.23))
        }
        // Larger volcanic rocks at the two ends, connected by two broken shelves.
        for side in 0..<4 {
            var bank = g
            if side == 1 || side == 3 {
                bank.translateBy(x: length, y: depth)
                bank.rotate(by: .degrees(180))
            }
            if side >= 2 {
                bank.concatenate(CGAffineTransform(a: 0, b: 1, c: 1, d: 0, tx: 0, ty: 0))
            }
            let span = side < 2 ? length : depth
            var rock = Grain(seed: UInt64(65 + side * 321))
            var along: CGFloat = -6
            while along < span + 12 {
                let w = (5 + 13*rock.next())*scale
                let swell = sin(0.079*along/scale) + sin(0.031*along/scale + 0.6)
                let h = (side < 2 ? (6.3 + 1.6*swell + 3.6*rock.next()) : (10 + 5*rock.next())) * scale
                let p = CGPoint(x: along, y: -1.5 * scale)
                let foot = p.shift(0, h*0.83)
                let wash = Path(ellipseIn: CGRect(x: foot.x-w*1.55, y: foot.y-h, width: 3.1*w, height: h*2))
                bank.fill(wash, with: .radialGradient(Gradient(colors: [sea(0x28a197, 0.31), .clear]),
                                                     center: foot, startRadius: 0, endRadius: h))
                cobble(&bank, &rock, p, w, h, exposed: true)
                if rock.next() > 0.32 {
                    let chip = foot.shift(w*0.64, -1)
                    cobble(&bank, &rock, chip, w*0.43, h*0.45, exposed: true)
                }
                for _ in 0..<3 {
                    bank.bead(foot.shift((rock.next()-0.5)*w, 3.7*rock.next()), rock.next()*0.79,
                              sea(0x559796, 0.26))
                }
                along += w * (0.89 + 0.39 * rock.next())
            }
        }

        // A continuous falloff at the waterline softens the brightest flecks.
        let shade = Gradient(colors: [0.0, 0.22, 0.20, 0.04, 0.0].map { sea(0x001425, $0) })
        for edge in [CGFloat.zero, depth] {
            let end = edge == 0 ? depth*0.39 : depth*0.61
            g.fill(Path(area), with: .linearGradient(shade, startPoint: CGPoint(x: 0, y: edge),
                                                     endPoint: CGPoint(x: 0, y: end)))
        }
    }
}
