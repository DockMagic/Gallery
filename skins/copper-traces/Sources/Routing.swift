import SwiftUI
import DockMagicKit

// Lay out the circuit lengthwise. The pin near the desktop is always on the signal rail.
struct Circuit {
    let length: CGFloat
    let breadth: CGFloat
    let vertical: Bool
    let mirror: Bool
    let tiles: [CGRect]
    let buttons: [(frame: CGRect, active: Bool)]
    let separator: CGRect?
    let target: Int?
    let pressed: Bool

    init(_ c: SkinContext) {
        let side = c.edge != .bottom
        let flip = c.edge == .left
        length = side ? c.size.height : c.size.width
        breadth = side ? c.size.width : c.size.height
        vertical = side
        mirror = flip
        func frame(_ rect: CGRect) -> CGRect {
            if !side { return rect }
            return CGRect(x: rect.minY, y: flip ? c.size.width - rect.maxX : rect.minX,
                          width: rect.height, height: rect.width)
        }
        tiles = c.tiles.map(frame)
        separator = c.separator.map(frame)
        buttons = [
            c.addButton.map { (frame($0), c.hoveredControl == .add || c.pressedControl == .add) },
            c.settingsButton.map { (frame($0), c.hoveredControl == .settings || c.pressedControl == .settings) },
            c.pinButton.map { (frame($0), c.hoveredControl == .pin || c.pressedControl == .pin) }
        ].compactMap { $0 }
        target = (c.pressedIndex ?? c.hoveredIndex).flatMap { c.tiles.indices.contains($0) ? $0 : nil }
        pressed = c.pressedIndex != nil
    }

    func orient(_ g: inout GraphicsContext) {
        if vertical {
            g.concatenate(CGAffineTransform(a: 0, b: 1, c: mirror ? -1 : 1, d: 0, tx: mirror ? breadth : 0, ty: 0))
        }
    }

    var rail: CGFloat { vertical ? 1.75 : 2.1 }
    var origin: CGFloat { min(6, length / 6) }

    func chip(_ i: Int) -> CGRect {
        let tile = tiles[i]
        return tile.insetBy(dx: min(2.05, tile.width * 0.10), dy: min(3.05, tile.height * 0.105))
    }

    func banks(_ r: CGRect) -> [CGFloat] {
        if r.width < 36 { return [r.midX] }
        let offset = min(14, r.width * 0.26)
        return [r.minX + offset, r.maxX - offset]
    }

    // A branch leaves the bus at 45 degrees, then meets the central lead head on.
    func route(_ i: Int, ambient: Bool) -> Trace {
        let r = chip(i)
        let contacts = banks(r)
        let x = ambient ? contacts.last! : contacts[0]
        let rise = max(0, r.minY - rail)
        let bend = min(rise * 0.6, max(0, x - origin))
        let start = ambient ? max(origin, x - min(135, max(34, r.width))) : origin
        return Trace(start: start, x: x, y: r.minY, rail: rail, bend: bend)
    }
}

struct Trace {
    let start, x, y, rail, bend: CGFloat
    var fork: CGFloat { x - bend }
    var length: CGFloat { fork - start + bend * sqrt(2) + abs(y - rail - bend) }
    func point(at distance: CGFloat) -> CGPoint {
        let d = max(0, min(distance, length))
        let along = fork - start
        if d <= along { return CGPoint(x: start + d, y: rail) }
        let turn = min(bend, (d - along) / sqrt(2))
        let tail = max(0, d - along - bend * sqrt(2))
        return CGPoint(x: fork + turn, y: rail + turn + (y < rail ? -tail : tail))
    }
}

enum Pulse {
    static let interval = 4.8

    static func duration(_ distance: CGFloat, ambient: Bool) -> Double {
        ambient ? 0.65 + min(1.15, distance / 100) : 0.24 + min(0.56, distance / 1100)
    }

    static func phase(_ age: Double, distance: CGFloat, ambient: Bool) -> CGFloat? {
        let fraction = age / duration(distance, ambient: ambient)
        guard fraction > 0, fraction < 1 else { return nil }
        return ambient ? fraction : fraction * (1.5 - 0.5 * fraction)
    }

    static func idle(_ t: Double, count: Int) -> (index: Int, age: Double)? {
        guard count > 0, t.isFinite, t >= 0 else { return nil }
        let cycle = (t / interval + 1e-9).rounded(.down)
        let age = max(0, t - cycle * interval)
        guard age < 1.81 else { return nil }
        return (Int(cycle.truncatingRemainder(dividingBy: Double(count))), age)
    }
}
