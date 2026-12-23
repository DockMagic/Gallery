import SwiftUI

func unit(_ x: CGFloat) -> CGFloat { max(0, min(x, 1)) }

func pigment(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
}

struct Site {
    let p: CGPoint
    let angle: CGFloat
}

// Arc length measured from the middle of one end, in either direction.
struct Stone {
    let box: CGRect
    let radius: CGFloat
    var upright = false
    var seed = 0
    var button = false
    var side = false
    var gaugeRadius: CGFloat?
    static func plate(_ rect: CGRect, side: Bool, seed: Int) -> Stone {
        let ratio = rect.width / max(1, rect.height)
        let gauge = side ? ratio > 1.15 : ratio < 1.09
        let dx: CGFloat = side ? 0.25 : gauge ? -3.1 : -2
        let dy: CGFloat = gauge ? (side ? -2.35 : -2) : side ? -0.45 : 0
        let box = rect.insetBy(dx: dx, dy: dy)
        let corner = min(box.width, box.height) * (ratio > 1.5 ? 0.32 : gauge ? 0.34 : 0.385)
        let clear = min(rect.width, rect.height)/2 + (side ? 1.6 : 0.8)
        return Stone(box: box, radius: corner, seed: seed, side: side,
                     gaugeRadius: gauge ? clear : nil)
    }

    var length: CGFloat { upright ? box.height : box.width }
    var breadth: CGFloat { upright ? box.width : box.height }
    var half: CGFloat { length + breadth + (.pi - 4) * radius }
    var thin: CGFloat { min(length, breadth) }

    func path(_ d: CGFloat = 0) -> Path {
        Path(roundedRect: box.insetBy(dx: d, dy: d), cornerRadius: max(0, radius - d))
    }

    func site(_ fraction: CGFloat, _ sign: CGFloat, _ inset: CGFloat) -> Site {
        let a = length / 2 - radius, b = breadth / 2 - radius
        let s = unit(fraction) * half
        let back = s > half/2
        let d = min(s, half - s)
        let turn = unit((d - b) / (radius * .pi/2)) * .pi/2
        let r = radius - inset
        var x = -a - r * cos(turn) + max(0, d - b - radius * .pi/2)
        let y = sign * (min(d, b) + r * sin(turn))
        if back { x = -x }
        let angle = sign * (back ? -1 : 1) * (.pi/2 - turn)
        if upright {
            return Site(p: CGPoint(x: box.midX - y, y: box.midY + x), angle: angle + .pi/2)
        }
        return Site(p: CGPoint(x: box.midX + x, y: box.midY + y), angle: angle)
    }

    var metal: CGFloat {
        if button { return min(1.4, thin * 0.066) }
        return min(2.4, max(1.8, thin * 0.036))
    }

    var fireDepth: CGFloat {
        button ? min(4, thin * 0.18) : min(10, max(6, thin * (side ? 0.134 : 0.113)))
    }

    // Protect the gauge with a circular reserve, including the middle of
    // each tangent where a normal bezel would crowd the dial.
    var reserve: Path {
        if let r = gaugeRadius {
            return Path(ellipseIn: CGRect(x: box.midX-r, y: box.midY-r, width: 2*r, height: 2*r))
        }
        let dx = button ? fireDepth : side ? min(7.25, box.width * 0.105) : min(3.0, box.width * 0.05)
        let dy = button ? fireDepth : side ? min(4, thin * 0.06) : min(8, thin * 0.113)
        let center = box.insetBy(dx: dx, dy: dy)
        return Path(roundedRect: center, cornerRadius: button ? center.height/2 : radius * 0.68)
    }

    func shoulders(_ context: GraphicsContext) -> GraphicsContext {
        var g = context
        g.clip(to: path(metal))
        g.clip(to: reserve, style: .init(), options: .inverse)
        return g
    }
}

enum Fire: Int, CaseIterable {
    case green, blue, orange

    var tint: Color {
        switch self {
        case .green: return pigment(0x00d879)
        case .blue: return pigment(0x147aff)
        case .orange: return pigment(0xff6811)
        }
    }

    static func band(_ n: Int) -> Fire {
        allCases[(n % 3 + 3) % 3]
    }

    // Each reflection changes wavelength while it is briefly in shadow.
    static func tilt(_ phase: CGFloat) -> (Fire, CGFloat) {
        let value = phase + 0.5
        let f = value - floor(value)
        return (band(Int(floor(value))), 0.25 + 0.75 * unit(min(f, 1-f)*5))
    }
}

extension GraphicsContext {
    func wash(_ path: Path, _ colors: [Int], _ start: CGPoint, _ end: CGPoint) {
        fill(path, with: .linearGradient(Gradient(colors: colors.map(pigment)), startPoint: start, endPoint: end))
    }

}

extension Stone {
    func drawBar(_ context: GraphicsContext) {
        var g = context
        g.clip(to: path())
        let start = upright ? CGPoint(x: box.minX, y: 0) : CGPoint(x: 0, y: box.minY)
        let end = upright ? CGPoint(x: box.maxX, y: 0) : CGPoint(x: 0, y: box.maxY)
        g.wash(path(), [0xc4d5e3, 0xffffff, 0xf9fbfb, 0xeaf1f6, 0xfffdf4, 0xf8fafb, 0xe1eaf1, 0xb2c7d7], start, end)
        let count = max(2, Int(half / (upright ? 34 : 46)))
        for sign: CGFloat in [-1, 1] {
            for k in 0..<count {
                let key = CGFloat(k)*7.31 + sign*3.8
                let t = (CGFloat(k) + 0.5 + 0.28*sin(key*5)) / CGFloat(count)
                let haze = site(t, sign, 7 + 4*sin(key))
                let drift = Site(p: haze.p, angle: haze.angle + 0.27*cos(key))
                let tone = cos(key*2) > 0 ? 0xffd5ae : 0x91bddb
                g.mist(drift, 36+18*sin(key), 16+5*cos(key), pigment(tone), 0.65)
                g.mist(site(unit(t+16/half), sign, 5), 28, 12, .white, 0.77)
            }
            for k in 0..<count {
                let key = CGFloat(k)*7.31 + sign*3.8
                let t = (CGFloat(k) + 0.5 + 0.28*sin(key*5)) / CGFloat(count)
                let spot = site(t, sign, (upright ? 3.2 : 5.3) + 2*sin(key))
                let fire = Fire.band(k + (sign > 0 ? 0 : 1))
                g.opal(spot, 10.9 + 3.1*cos(key*3), fire, 0.45+0.15*sin(key*1.9), key)
            }
        }
        let pearl = Gradient(colors: [.white.opacity(0.67), .white.opacity(0.14), .white.opacity(0.44)])
        g.stroke(path(3.3), with: .linearGradient(pearl, startPoint:start,endPoint:end), lineWidth: 1.75)
        let polish = Gradient(colors: [.white, .white.opacity(0.26), pigment(0x728ea7).opacity(0.46)])
        g.stroke(path(1.65), with: .linearGradient(polish,startPoint:start,endPoint:end), lineWidth: 3.3)
        g.stroke(path(0.55), with: .color(.white.opacity(0.76)), lineWidth: 1.1)
    }

    // A single vein crosses the setting under the gold, with the same
    // mineral showing in the surrounding slab and on the stone's shoulder.
    var vein: (t: CGFloat, sign: CGFloat, fire: Fire) {
        let offset = radius * (0.78 + 0.22 * sin(CGFloat(seed)*3.7))
        let corner = (breadth/2 - radius + offset) / half
        return (seed % 3 == 0 ? 1-corner : corner, seed % 2 == 0 ? 1 : -1, .band(seed))
    }

    func veins(_ g: GraphicsContext) {
        let v = vein
        let key = CGFloat(seed)
        g.opal(site(v.t, v.sign, -2), button ? 10 : 13, v.fire, 0.43, key)
        if button {
            let opposite = site(1-v.t, -v.sign, -3.6)
            let edge = site(seed == 41 ? 0.13 : 0.88, seed == 43 ? -1 : 1, -5.5)
            g.mist(edge, 21, 14, pigment(0xffcd97), 0.44)
            g.opal(edge, 13, .band(seed-1), 0.54, key*2.4)
            g.mist(opposite, 20, 11, pigment(0xafd3e8), 0.49)
            g.opal(opposite, 12, .band(seed+1), 0.54, key+7)
        }
    }

    func drawStone(_ g: GraphicsContext) {
        g.fill(path(-1.5).offsetBy(dx: 0, dy: 1.05), with: .color(pigment(0x587288).opacity(0.18)))
        g.fill(path(-0.55).offsetBy(dx: 0, dy: 0.75), with: .color(pigment(0x526079).opacity(0.26)))
        g.fill(path(), with: .color(pigment(0xfffaf2)))
        let layer = shoulders(g)
        let v = vein
        let shoulder = site(v.t, v.sign, metal+1.8)
        layer.mist(shoulder, 28, 10, pigment(0xc5e1f2), 0.37)
        layer.opal(shoulder, button ? 7 : 12, v.fire, 0.43, CGFloat(seed))
        guard !button else { return }
        for sign: CGFloat in [-1, 1] {
            let count = max(1, Int(half/(side ? 41 : 61)))
            for i in 0..<count {
                let key = CGFloat(seed)*7.91 + CGFloat(i)*4.37 + sign*3
                let t = (CGFloat(i) + 0.5 + 0.31*sin(key)) / CGFloat(count)
                if sign == v.sign && abs(t-v.t)*half < 19 { continue }
                let location = side && abs(t-0.5) < 0.2 ? (t < 0.5 ? 0.23 : 0.77) : t
                let spot = site(location, sign, metal+1.45)
                let cloud = cos(key*1.5) > 0 ? 0x9cc6e4 : 0xf4c696
                layer.mist(spot, 23+7*sin(key), 8, pigment(cloud), 0.43)
                layer.opal(spot, 11.6+2.4*sin(key*3), .band(seed+i+(sign > 0 ? 1 : 0)),
                           (side ? 0.42 : 0.35)+0.09*cos(key), key)
            }
        }
    }

    // The bezel is always the last layer, independent of pointer state.
    func rim(_ context: GraphicsContext) {
        var g = context
        let m = metal
        g.clip(to: path(m), style: .init(), options: .inverse)
        if gaugeRadius != nil { g.clip(to: reserve, style: .init(), options: .inverse) }
        let a = CGPoint(x: box.minX, y: box.minY)
        let b = CGPoint(x: box.maxX, y: box.maxY)
        g.wash(path(), [0xa75643, 0xbd7865, 0x914131, 0xad6352, 0x843929], a, b)
        g.wash(path(0.29*m), [0xd17c65, 0xffc9ac, 0xb45b47, 0xf1a58c, 0xffd3b9, 0xb7604d, 0xe3997f], a, b)
        let glint = Gradient(colors: [pigment(0xfff3de),pigment(0xffdec4).opacity(0.55),pigment(0xffdfc6).opacity(0.56)])
        g.stroke(path(0.44*m), with: .linearGradient(glint, startPoint:a, endPoint:b), lineWidth: 0.26*m)
    }

    // Signed arc distances let a cluster wrap around either short end.
    func along(_ distance: CGFloat, inset: CGFloat) -> Site {
        let perimeter = half * 2
        let d = distance - perimeter * floor((distance + half) / perimeter)
        let sample = site(abs(d)/half, d < 0 ? -1 : 1, inset)
        return Site(p: sample.p, angle: sample.angle + (d < 0 ? .pi : 0))
    }

    func blaze(_ context: GraphicsContext, _ progress: CGFloat, _ push: CGFloat, gap: Path) {
        // One continuous mineral pattern emerges on either side of the gold.
        var area = gap
        area.addPath(path(metal))
        var g = context
        g.clip(to: area, style: .init(eoFill: true))
        g.clip(to: reserve, style: .init(), options: .inverse)

        let front = (progress - 0.5 * push) * half
        let scale = button ? min(0.66, thin/36) : min(1, half/84)
        func bloom(_ centre: CGFloat, _ key: CGFloat, _ strength: CGFloat, _ phase: CGFloat,
                   _ reach: CGFloat, glint: Bool) {
            let (fire, light) = Fire.tilt(phase)
            let intensity = strength * (0.78 + 0.22 * light)
            let span = reach * scale
            let width = span * (0.91 + 0.11*sin(key))
            let glow = along(centre, inset: metal/2)
            g.mist(glow, width*0.78, 10*scale, fire.tint, 0.59*intensity)
            // The facets lap over one another with different depths and tilts.
            let count = max(4, Int(width/6))
            for k in 0..<count {
                let f = CGFloat(k)/CGFloat(count-1)
                let bias = CGFloat(k)*2.45 + key
                let x = centre + width*(f-0.5) + 1.6*sin(bias*2)
                let y = metal/2 + (4.1*sin(bias) + cos(bias*2.4))*scale
                let size = (9.2 + 4.8*cos(bias*1.61))*scale
                let color = Fire.band(fire.rawValue + Int(f*2.85))
                let power = intensity * (0.87 + 0.13*sin(bias*3.4))
                g.opal(along(x, inset: y), size, color, power, bias)
            }
            if glint && !button {
                let crest = centre + 0.11*span
                let inside = along(crest, inset: metal + 1.9)
                let outside = along(centre - 0.24*span, inset: -1.85)
                g.mist(inside, 9, 5.8, fire.tint, 0.8*intensity)
                g.spark(inside, intensity)
                g.spark(outside, intensity*0.86)
            }
        }

        let key = CGFloat(seed)*3.91
        let long = !side && length > breadth*1.7
        let span = min(58, 0.16*half + (side ? 24 : 14))
        if !button {
            // Broad fixed seams remain alight when the travelling fronts meet.
            let first: CGFloat = long ? -0.235 : -0.105
            let second: CGFloat = long ? 0.76 : 0.86
            bloom(half*(first + 0.028*sin(key)), key, 1, progress*2 + push, span, glint: true)
            bloom(half*(second + 0.042*cos(key)), key+2.5, 0.95, 1+progress*2 + push,
                  span*0.84, glint: true)
        }
        bloom(front, key+4.73, 1, progress*2 + push, span*0.86, glint: true)
        bloom(-front, key-2.18, 0.74, progress*2 + push, span*0.51, glint: false)
    }
}
