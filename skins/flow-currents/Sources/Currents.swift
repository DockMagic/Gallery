import Foundation
import SwiftUI

func unit(_ x: Double) -> Double { min(1, max(0, x)) }

func smooth(_ x: Double) -> Double {
    let u = unit(x)
    return u * u * (3 - 2 * u)
}

struct Ink {
    let red, green, blue: Double
    init(_ r: Double, _ g: Double, _ b: Double) {
        red = r
        green = g
        blue = b
    }

    var color: Color { Color(red: red, green: green, blue: blue) }

    func toward(_ b: Ink, by t: Double) -> Ink {
        Ink(red + (b.red - red) * t, green + (b.green - green) * t, blue + (b.blue - blue) * t)
    }
}

struct CurrentPalette {
    let light: Double
    let strands: [Ink]

    static func daylight(hour: Double) -> Double {
        smooth((hour - 5) / 4) * smooth((21 - hour) / 4)
    }

    init(hour: Double) {
        let d = Self.daylight(hour: hour)
        light = d
        strands = [
            Ink(0.16, 0.90, 1).toward(Ink(0.17, 0.94, 0.96), by: d),
            Ink(0.99, 0.39, 0.49).toward(Ink(1, 0.39, 0.28), by: d),
            Ink(1, 0.81, 0.48).toward(Ink(1, 0.75, 0.24), by: d),
            Ink(0.20, 0.54, 1).toward(Ink(1, 0.55, 0.31), by: d)
        ]
    }
}

struct Eddy {
    let frame: CGRect
    let strength: Double

    func bend(_ p: CGPoint) -> CGPoint {
        let rx = frame.width * 0.5 + 2
        let ry = frame.height * 0.5 + 2
        let x = (p.x - frame.midX) / rx
        let y = (p.y - frame.midY) / ry
        let r2 = x * x + y * y
        guard r2 < 2.05 else { return p }
        let influence = smooth(1 - r2 / 2.05) * strength
        let angle = influence * 2.25
        let scale = 1 + influence * 0.10
        let cs = cos(angle) * scale
        let sn = sin(angle) * scale
        return CGPoint(x: frame.midX + rx * (x * cs - y * sn),
                       y: frame.midY + ry * (x * sn + y * cs))
    }
}

// Preserve a fading swirl at the last tile even if the next tile is already active.
struct Wake {
    var start: TimeInterval = -.infinity
    var remnants: [Eddy] = []

    func eddies(target: CGRect?, at now: TimeInterval, still: Bool) -> [Eddy] {
        let age = now - start
        let release = still ? 0 : 1 - smooth(age / 0.92)
        var result: [Eddy] = []
        var existing = 0.0
        for e in remnants where e.strength * release > 0.01 {
            if e.frame == target {
                existing = e.strength * release
            } else {
                result.append(Eddy(frame: e.frame, strength: e.strength * release))
            }
        }
        if let target {
            let onset = still ? 1 : smooth(age / 0.5)
            result.append(Eddy(frame: target, strength: existing + (1 - existing) * onset))
        }
        return result
    }
}

// All distances here are in screen points. Cross-stream coordinates stay clear
// of the short edges. The side Docks get their own downward, asymmetric flow.
struct Stream {
    let side: Bool
    let right: Bool
    let span, depth: Double
    let bounds: CGRect
    let orbitBounds: CGRect

    init(size: CGSize, side: Bool, right: Bool, pin: CGRect?, controls: [CGRect]) {
        self.side = side
        self.right = right
        depth = side ? size.width : size.height
        span = side ? size.height : size.width
        bounds = CGRect(origin: .zero, size: size)
        // Only the bright hover rings need to avoid the control regions.
        let lower = side ? (pin.map { $0.maxY + 1 } ?? 0) : 0
        let stop = controls.map { side ? $0.minY : $0.minX }.min()
        let upper = max(lower, stop.map { $0 - 1 } ?? span)
        orbitBounds = side ? CGRect(x: 0, y: lower, width: depth, height: upper - lower)
                           : CGRect(x: lower, y: 0, width: upper - lower, height: depth)
    }

    var fadeDistance: Double { side ? min(depth * 0.64, span * 0.23) : 0 }
    var lengthScale: Double { min(depth * 1.92, max(span * 0.144, min(depth * 0.5, span * 0.28))) }
    var count: Int { min(420, max(210, Int(span * 0.29))) }

    // Bring the displacement to zero at both ends. A recycled trail must
    // be completely outside the visible stream, even with the end tile active.
    func position(of trail: Trail, at s: Double, time: Double, eddies: [Eddy]) -> CGPoint {
        let u = trail.across(s, in: self, time: time)
        let ramp = smooth(min(s, span - s) / depth)
        let drift = (u - 0.5) * depth * 0.86 * sin(s * 0.023 + time * 0.083)
        let start = point(along: s + ramp * drift, across: u)
        var p = start
        for eddy in eddies { p = eddy.bend(p) }
        if !eddies.isEmpty {
            if side {
                p.y = start.y + ramp * (p.y - start.y)
            } else {
                p.x = start.x + ramp * (p.x - start.x)
            }
        }
        // Roll off the last few points of deflection near the screen edge.
        let margin = max(1, min(4.5, depth * 0.14))
        let offset = (side ? p.x : p.y) - depth / 2
        let excess = abs(offset) - (depth / 2 - margin)
        if excess > 0 {
            let edge = 0.8 + (margin - 0.8) / (1 + excess / (margin - 0.8))
            let cross = offset < 0 ? edge : depth - edge
            if side { p.x = cross } else { p.y = cross }
        }
        return p
    }

    func point(along s: Double, across u: Double) -> CGPoint {
        if side {
            return CGPoint(x: (right ? 1 - u : u) * depth, y: s)
        }
        return CGPoint(x: s, y: u * depth)
    }
}

struct Trail {
    let dye: Int
    let phase: Double
    let seed, lane, speed, extent: Double
    let accent: Bool

    init(_ i: Int) {
        func frac(_ x: Double) -> Double { x - floor(x) }
        let n = Double(i) + 0.5
        dye = [0, 1, 3, 0, 2, 3, 1, 0, 2][i % 9]
        phase = [0.0, 2.4, 3.3, 5.4][dye]
        seed = frac(n * 0.61803398875)
        lane = frac(n * 0.41421356237) * 2 - 1
        speed = 5 + 6 * frac(n * 0.754877666)
        extent = 0.65 + frac(n * 0.56984029)
        accent = i % 5 < 2
    }

    static let field = (0..<420).map { Trail($0) }

    func head(in stream: Stream, length: Double, time: Double) -> Double {
        let cycle = stream.span + length
        let phase = seed + time * speed / cycle
        return (phase - floor(phase)) * cycle
    }

    // Neighboring strands ride the same pair of waves. Their lane spacing
    // compresses in the bends and opens into fans on the straights.
    func across(_ s: Double, in stream: Stream, time: Double) -> Double {
        let z = s / max(31, stream.depth)
        let a = phase
        let k = stream.side ? 1.39 : 1.17
        let wave = sin(z * k + a - time * 0.126 + lane * 0.42)
        let ripple = sin(z * 2.46 + 1.3 * a + time * 0.092 + lane * 0.75)
        let spread = 0.136 + 0.061 * sin(z * 1.44 - a + time * 0.17)
        return 0.5 + 0.47 * sin((0.235 * wave + 0.107 * ripple + lane * spread) * 3.04)
    }
}

// Map turns to arc length along a circle with straight sections inserted
// for wide Widgets. The spiral contracts into the rounded ends as it fades.
struct Orbit {
    let center: CGPoint
    let radius, run: Double
    let vertical: Bool

    init(frame: CGRect, bounds: CGRect) {
        center = CGPoint(x: frame.midX, y: frame.midY)
        let w = min(frame.width / 2 + 2.5, center.x - bounds.minX - 0.9, bounds.maxX - center.x - 0.9)
        let h = min(frame.height / 2 + 2.5, center.y - bounds.minY - 0.9, bounds.maxY - center.y - 0.9)
        radius = max(1, min(w, h))
        run = max(0, max(w, h) - radius)
        vertical = h > w
    }

    func point(turn: Double, scale: Double) -> CGPoint {
        let arc = Double.pi * radius
        var d = (turn - floor(turn)) * (4 * run + 2 * arc)
        let sign = d < 2 * run + arc ? 1.0 : -1.0
        if sign < 0 { d -= 2 * run + arc }
        let theta = max(0, d - 2 * run) / radius
        let a = sign * (min(run, d - run) + radius * sin(theta) * scale)
        let b = -sign * radius * cos(theta) * scale
        return CGPoint(x: center.x + (vertical ? -b : a), y: center.y + (vertical ? a : b))
    }
}
