import SwiftUI

struct SkyTint {
    let r, g, b: Double

    init(_ rgb: Int) {
        r = Double(rgb >> 16) / 255
        g = Double((rgb >> 8) & 255) / 255
        b = Double(rgb & 255) / 255
    }

    private init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    func mixed(with other: SkyTint, by f: Double) -> SkyTint {
        SkyTint(r + (other.r - r) * f, g + (other.g - g) * f, b + (other.b - b) * f)
    }

    var color: Color { Color(red: r, green: g, blue: b) }
}

struct Daylight {
    static func hour(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> Double {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
    }

    // Local clock keyframes. The last frame also holds through midnight.
    struct Frame {
        let hour: Double
        let sky: [SkyTint]
        let stars, shade: Double
        init(_ time: Double, _ top: Int, _ middle: Int, _ haze: Int,
             _ far: Int, _ near: Int, _ front: Int, stars: Double = 0, shade: Double = 0.63) {
            hour = time
            sky = [top, middle, haze, far, near, front].map(SkyTint.init)
            self.stars = stars
            self.shade = shade
        }
    }

    static let frames = [
        Frame(4.5, 0x10103c, 0x262674, 0x7967d9, 0x4754ac, 0x202e7b, 0x0a123e, stars: 1, shade: 0.22),
        Frame(5.4, 0x523e98, 0xcb75a7, 0xffac9c, 0x905599, 0x4a3a82, 0x231b59, stars: 0.48, shade: 0.51),
        Frame(6, 0xf481a5, 0xffb097, 0xffdfab, 0xe08493, 0x99598b, 0x532e65),
        Frame(7.5, 0x4ba8ed, 0x8cdafa, 0xffdfbf, 0x749fbb, 0x377c91, 0x1c485f),
        Frame(12, 0x087df7, 0x36c1ff, 0xaff4ff, 0x46bfbf, 0x108a94, 0x084961, shade: 0.64),
        Frame(16.3, 0x2565db, 0x68baff, 0xffdbad, 0x549bc1, 0x3b6f9f, 0x22395f),
        Frame(17.9, 0x6926ae, 0xfe7860, 0xffcc64, 0xbd5390, 0x652b83, 0x301352),
        Frame(18.7, 0x301571, 0x9d429d, 0xff8e55, 0x923e8f, 0x452071, 0x170e45, stars: 0.54, shade: 0.46),
        Frame(20, 0x10103c, 0x262674, 0x7967d9, 0x4754ac, 0x202e7b, 0x0a123e, stars: 1, shade: 0.22)
    ]

    let colors: [SkyTint]
    let stars, shade: Double
    let hour: Double

    init(hour: Double) {
        self.hour = hour
        let i = Self.frames.firstIndex { $0.hour >= hour } ?? Self.frames.count - 1
        let a = Self.frames[max(0, i - 1)], b = Self.frames[i]
        let f = Self.ease((hour - a.hour) / max(0.01, b.hour - a.hour))
        colors = zip(a.sky, b.sky).map { $0.mixed(with: $1, by: f) }
        stars = a.stars + (b.stars - a.stars) * f
        shade = a.shade + (b.shade - a.shade) * f
    }

    static func ease(_ t: Double) -> Double {
        let u = min(1, max(0, t))
        return u * u * (3 - 2 * u)
    }

    // During twilight one body rises as the other sets.
    func transit(moon: Bool) -> (progress: Double, opacity: Double) {
        let elapsed = (hour + (moon ? 5.75 : 18.75)).truncatingRemainder(dividingBy: 24)
        let duration = moon ? 11.5 : 13.5
        return (min(1, elapsed / duration), Self.ease(min(elapsed, duration - elapsed) / 0.5))
    }
}

// Only the tile span is used for the orbit, leaving both control areas clear.
struct SkyField {
    let size: CGSize
    let side, right: Bool
    let start, end: CGFloat
    var breadth: CGFloat { side ? size.width : size.height }
    var length: CGFloat { end - start }
    var radius: CGFloat { min(breadth * 0.169, length * 0.266, 19) }

    init(size: CGSize, side: Bool, right: Bool, tiles: [CGRect]) {
        self.size = size
        self.side = side
        self.right = right
        start = tiles.map { side ? $0.minY : $0.minX }.min() ?? 0
        end = tiles.map { side ? $0.maxY : $0.maxX }.max() ?? 0
    }

    var hills: CGFloat {
        side ? min(length * 0.32, breadth * 0.96) : size.height * 0.43
    }

    // Include the line caps on the sunbeams, even on a single-tile Dock.
    var extent: CGFloat { radius * 1.245 }

    func position(_ p: CGFloat) -> CGPoint {
        let rise = sin(.pi * p)
        let room = length - (side ? hills : 0)
        let inset = extent + min(breadth * (side ? 0.07 : 0.94), max(0, room - 2 * extent) * 0.12)
        let run = max(0, room - 2 * inset)
        if side {
            let x = breadth * (0.765 - 0.537 * rise * rise)
            let travel = p - 0.10 * sin(2 * .pi * p)
            return CGPoint(x: right ? breadth - x : x, y: end - hills - inset - travel * run)
        }
        return CGPoint(x: start + inset + p * run, y: breadth * (0.48 - 0.25 * rise))
    }
}

// Map the night sky to the space the Dock actually leaves between its tiles.
struct NightSky {
    struct Light {
        let center: CGPoint
        let radius: CGFloat
        var frame: CGRect {
            CGRect(x: center.x - radius, y: center.y - radius, width: 2*radius, height: 2*radius)
        }
    }

    let field: SkyField
    let tiles, controls: [CGRect]
    let gaps: [ClosedRange<CGFloat>]

    init(_ field: SkyField, tiles: [CGRect], controls: [CGRect]) {
        self.field = field
        self.tiles = tiles
        self.controls = controls
        let side = field.side
        let spans = tiles.map { side ? $0.minY...$0.maxY : $0.minX...$0.maxX }
            .sorted { $0.lowerBound < $1.lowerBound }
        gaps = zip(spans, spans.dropFirst()).compactMap { a, b in
            guard b.lowerBound - a.upperBound >= 2.5 else { return nil }
            return a.upperBound...b.lowerBound
        }
    }

    func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        field.side ? CGPoint(x: field.right ? field.breadth - across : across, y: along)
                   : CGPoint(x: along, y: across)
    }

    func clear(_ light: Light, of obstacles: [CGRect], padding: CGFloat = 0) -> Bool {
        let frame = light.frame.insetBy(dx: -padding, dy: -padding)
        return CGRect(origin: .zero, size: field.size).contains(frame)
            && !obstacles.contains { $0.intersects(frame) }
    }

    // A lone tile may itself be a launcher. Use an open pocket beside the
    // controls in that case, never the icon or its corners.
    func endPocket(_ progress: CGFloat) -> Light? {
        let b = field.breadth
        let size = field.size
        let obstacles = tiles + controls
        let length = field.side ? size.height : size.width
        let ends = [CGFloat(0)...max(0, field.start), min(length, field.end)...length]
        var best: Light?
        for zone in ends where zone.upperBound - zone.lowerBound >= 10 {
            for a in stride(from: zone.lowerBound + 5, through: zone.upperBound - 5, by: 2) {
                for x in stride(from: CGFloat(5), through: b - 5, by: 2) {
                    let center = point(a, x)
                    var r = min(0.17*b, a, length - a, x, b - x)
                    for rect in obstacles {
                        let dx = max(rect.minX - center.x, center.x - rect.maxX)
                        let dy = max(rect.minY - center.y, center.y - rect.maxY)
                        r = min(r, max(dx,dy))
                    }
                    if r > (best?.radius ?? 3.9) + 1 {
                        best = Light(center: center, radius: r - 1)
                    }
                }
            }
        }
        guard let best else { return nil }
        let drift = min(best.radius * 0.2, best.radius - 3.8)
        let t = 2 * progress - 1
        return Light(center: CGPoint(x: best.center.x + t * drift,
                                     y: best.center.y - (1 - t*t) * drift),
                     radius: best.radius - drift)
    }

    func moon(_ p: CGFloat) -> Light? {
        guard !gaps.isEmpty else { return endPocket(p) }
        let b = field.breadth
        let u = field.side ? 1 - p : p
        let step = u * CGFloat(gaps.count)
        let index = min(Int(step), gaps.count - 1)
        let local = step - CGFloat(index)
        // Linger in the clear sky. Between gaps the crescent passes under
        // the dark plate, with continuous position and speed at the joins.
        func middle(_ i: Int) -> CGFloat {
            let g = gaps[max(0, min(gaps.count-1, i))]
            return (g.lowerBound + g.upperBound) * 0.5
        }
        // Spend at most four minutes on either side of a gap change.
        let handoff = min(0.045, 4 * CGFloat(gaps.count) / 690)
        let gap = gaps[index]
        let drift = min(1.5, (gap.upperBound - gap.lowerBound) * 0.18)
        let inGap = middle(index) - drift * cos(local * .pi)
        let neighbor = local < 0.5 ? index - 1 : index + 1
        let midpoint = (middle(index) + middle(neighbor)) / 2
        let blend = gaps.indices.contains(neighbor)
            ? Daylight.ease(1 - Double(min(local, 1 - local) / handoff)) : 0
        let along = inGap + (midpoint - inGap) * blend
        let rise = sin(.pi * p)
        let across = field.side ? b * (0.66 - 0.29 * rise) : b * (0.52 - 0.21 * rise)
        let r = min(9, max(4.5, b * 0.134), (gap.upperBound - gap.lowerBound) * 0.5 + 3.6)
        let body = Light(center: point(along, across), radius: r)
        return clear(body, of: controls, padding: 0.5) ? body : endPocket(p)
    }

    // Fade the whole crescent under a plate instead of clipping off the horns.
    // With no more than 3.6 pt under the edge, the moon is still in the gap.
    func visibility(of moon: Light) -> Double {
        let depth = tiles.reduce(CGFloat.zero) { overlap, tile in
            let dx = min(moon.center.x - tile.minX, tile.maxX - moon.center.x)
            let dy = min(moon.center.y - tile.minY, tile.maxY - moon.center.y)
            return max(overlap, moon.radius + min(dx, dy))
        }
        return 1 - Daylight.ease((depth - 3.6) / 3.5)
    }

    func stars(near moon: Light?) -> [Light] {
        let b = field.breadth
        var result = [Light]()
        func add(_ star: Light) {
            guard star.radius >= 2.45, clear(star, of: tiles + controls, padding: 0.25) else { return }
            if let moon, moon.frame.insetBy(dx: -3, dy: -3).intersects(star.frame) { return }
            if result.contains(where: { $0.frame.insetBy(dx: -3, dy: -3).intersects(star.frame) }) { return }
            result.append(star)
        }
        for (i, gap) in gaps.enumerated() {
            let t = (gap.lowerBound + gap.upperBound) / 2
            let r = min(4.5, (gap.upperBound - gap.lowerBound) / 2 - 0.3)
            let v = [0.27, 0.48, 0.19, 0.38, 0.24][i % 5]
            add(Light(center: point(t, v*b), radius: r))
        }
        // Also use the two ends, especially on side Docks with tight spacing.
        for control in controls {
            if field.side {
                for x in [0.21, 0.79] {
                    add(Light(center: CGPoint(x: x*b, y: control.midY), radius: min(5, b*0.09)))
                }
            } else if control.width < 4 {
                for (y, r) in [(0.24, 0.095), (0.49, 0.069)] {
                    add(Light(center: CGPoint(x: control.maxX + b*0.17, y: b*y), radius: min(5, b*r)))
                }
            }
        }
        return result
    }
}
