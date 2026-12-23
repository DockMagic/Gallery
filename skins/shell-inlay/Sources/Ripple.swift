import SwiftUI

// The hue is measured in turns. Take the short way around the colour wheel
// on a pointer change, then add the ongoing rotation of the hovered shell.
struct ShellLight {
    let hue: Double
    let activity: Double
    let crest: Double

    func toward(_ next: ShellLight, by t: Double) -> ShellLight {
        let shift = next.hue - hue
        return ShellLight(hue: hue + (shift - shift.rounded()) * t,
                          activity: activity + (next.activity - activity) * t,
                          crest: crest + (next.crest - crest) * t)
    }
}

struct Ripple {
    // All plates share a monotonic time base across changes in frame rate.
    private static let epoch = ContinuousClock.now
    static var now: Double {
        let time = epoch.duration(to: .now).components
        return Double(time.seconds) + Double(time.attoseconds) * 1e-18
    }

    static let duration = 0.60
    static let fade = 0.24
    var target: Int?
    var start = 0.0
    var previous: [ShellLight] = []
    var delays: [Double] = []

    static func delay(point: CGPoint, origin: CGPoint, reach: Double) -> Double {
        let distance = hypot(point.x - origin.x, point.y - origin.y)
        return (duration - fade) * min(1, distance / max(1, reach))
    }

    static func progress(_ elapsed: Double, delay: Double) -> Double {
        let f = min(1, max(0, (elapsed - delay) / fade))
        return f * f * (3 - 2 * f)
    }

    // Capture the actual colour of every cut if a second move interrupts a ripple.
    func redirected(to next: Int?, now: Double, index: Int, pieces: [Sliver],
                    tiles: [CGRect], room: Double) -> Ripple {
        guard tiles.indices.contains(index) else { return Ripple() }
        let source = next ?? target ?? index
        let tile = tiles[index]
        let from = tiles.indices.contains(source) ? tiles[source] : tile
        let origin = CGPoint(x: from.midX, y: from.midY)
        let bounds = tiles.reduce(CGRect.null) { $0.union($1) }
        let dx = max(bounds.maxX - origin.x, origin.x - bounds.minX)
        let dy = max(bounds.maxY - origin.y, origin.y - bounds.minY)
        let reach = hypot(dx, dy)
        var result = Ripple(target: next, start: now)
        for (i, piece) in pieces.enumerated() {
            let box = piece.path.boundingRect
            let point = CGPoint(x: tile.minX - room + box.midX, y: tile.minY + box.midY)
            result.delays.append(Self.delay(point: point, origin: origin, reach: reach))
            result.previous.append(light(piece, at: i, index: index, elapsed: now - start))
        }
        return result
    }

    func light(_ piece: Sliver, at i: Int, index: Int, elapsed: Double) -> ShellLight {
        let active = index == target
        let phase = active ? Sliver.phase(at: max(0, elapsed)) : 0
        let tilt = target.map { Double($0 + 1) * 0.165 + ($0 < index ? -0.08 : 0.08) } ?? 0
        let base = active ? 2 * piece.position + 0.30 * piece.hue : piece.hue + tilt * piece.angle
        var light = ShellLight(hue: base, activity: active ? 1 : 0, crest: active ? piece.wave(phase) : 0)
        var t = 1.0
        if elapsed < Self.duration, previous.indices.contains(i), delays.indices.contains(i) {
            t = Self.progress(elapsed, delay: delays[i])
            light = previous[i].toward(light, by: t)
        }
        return ShellLight(hue: light.hue + t * phase, activity: light.activity, crest: light.crest)
    }
}
