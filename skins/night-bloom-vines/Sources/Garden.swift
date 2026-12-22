import SwiftUI
import DockMagicKit

struct Bloom {
    var center: CGPoint
    var radius: CGFloat
    var phase: Double
    var tile: Int? = nil

    func openness(_ time: Double, focus: Double) -> Double {
        let wave = cos(time * 2 * .pi / (24 + 3 * sin(phase)) + phase)
        let ordinary = 0.32 + 0.68 * (1 - pow((1 - wave) / 2, 2))
        return ordinary + (1 - ordinary) * focus
    }
}

struct Flight {
    var center: CGPoint
    var radius: CGFloat
    var orbit: CGSize
    var phase: Double
    func position(_ time: Double) -> CGPoint {
        let a: Double = time * 2 * .pi / (phase == 0 ? 17 : 22) + phase
        return CGPoint(x: center.x + CGFloat(cos(a)) * orbit.width, y: center.y + CGFloat(sin(a)) * orbit.height)
    }
}

struct Garden {
    let size: CGSize
    let side: Bool
    let right: Bool
    let tiles: [CGRect]
    let buttons: [CGRect]
    let divider: CGRect?
    var length: CGFloat { side ? size.height : size.width }
    var breadth: CGFloat { side ? size.width : size.height }
    var corner: CGFloat { 6 }
    var flowers: [Bloom] = []
    var flights: [Flight] = []
    var moon = CGPoint.zero
    var moonRadius: CGFloat = 0

    init(_ c: SkinContext) {
        self.init(size: c.size, side: c.edge != .bottom, right: c.edge == .right, tiles: c.tiles,
                  buttons: [c.pinButton, c.addButton, c.settingsButton].compactMap { $0 }, divider: c.separator)
    }

    func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        side ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across)
    }

    func start(_ rect: CGRect) -> CGFloat { side ? rect.minY : rect.minX }
    func end(_ rect: CGRect) -> CGFloat { side ? rect.maxY : rect.maxX }
    func rounding(_ tile: CGRect) -> CGFloat {
        min(breadth * 0.25, min(tile.width, tile.height) * 0.44)
    }

    // Signed distance to the same rounded corners that the plates use.
    static func clearance(_ p: CGPoint, _ rect: CGRect, _ r: CGFloat) -> CGFloat {
        let x = abs(p.x - rect.midX) - rect.width / 2 + r
        let y = abs(p.y - rect.midY) - rect.height / 2 + r
        return hypot(max(0,x), max(0,y)) + min(0,max(x,y)) - r
    }

    func room(_ p: CGPoint) -> CGFloat {
        var d = -Self.clearance(p, CGRect(origin: .zero, size: size), corner)
        for tile in tiles {
            // Petals can touch the border, but must stay outside the content inset.
            d = min(d, Self.clearance(p, tile, rounding(tile)) + min(2,breadth/38),
                    Self.clearance(p,tile.insetBy(dx:4,dy:4),5))
        }
        for button in buttons { d = min(d, Self.clearance(p, button, 0) - 0.3) }
        if let divider { d = min(d, Self.clearance(p, divider, 0) - 0.35) }
        return d
    }

    init(size: CGSize, side: Bool, right: Bool, tiles: [CGRect], buttons: [CGRect], divider: CGRect?) {
        self.size = size
        self.side = side
        self.right = right
        self.tiles = tiles
        self.buttons = buttons
        self.divider = divider

        let b = breadth
        let unit = min(b / 77, 1.45)
        let flip = side && right
        func edge(_ other: Bool, _ inset: CGFloat) -> CGFloat { other != flip ? b - inset : inset }
        let head = tiles.first.map(start) ?? (divider.map(start) ?? length * 0.5)
        let tail = divider.map(end) ?? tiles.last.map(end) ?? length * 0.5

        // The pin leaves two roomy shoulders. On the bottom the free corners are beside the buttons.
        let tip = min(12 * unit, (side ? head : length - tail) * 0.48)
        moon = point(side ? tip : length - tip, edge(false, tip + (side ? 2 : 0)))
        moonRadius = max(0, min(tip, room(moon)) - 0.25)

        func addFlower(_ p: CGPoint, _ cap: CGFloat, _ tile: Int? = nil) {
            let r = min(cap, room(p) - 0.12)
            guard r >= 2.5, hypot(p.x - moon.x,p.y - moon.y) > r + moonRadius else { return }
            guard flowers.allSatisfy({ hypot(p.x - $0.center.x,p.y - $0.center.y) > r + $0.radius }) else { return }
            let seed = Double(flowers.count) * 2.37 + 0.24
            flowers.append(Bloom(center: p, radius: r, phase: seed, tile: tile))
        }
        if side { addFlower(point(tip, edge(true, tip + 2)), tip, tiles.isEmpty ? nil : 0) }
        var pockets: [CGPoint] = []
        for i in tiles.indices {
            let a = start(tiles[i])
            let joint = i == 0 ? a * 0.77 : (a + end(tiles[i-1])) * 0.5
            if side && i == 0 && !flowers.isEmpty { continue }
            let far = i.isMultiple(of: 2)
            let inset = (side ? 8.4 : 10.6) * unit
            addFlower(point(joint, edge(far, inset)), inset, i)
            pockets.append(point(joint, edge(!far, inset)))
        }

        // Reserve the entire orbit before drawing either wing.
        func moth(_ p: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ cap: CGFloat) {
            let excursion = max(rx, ry)
            // A long narrow ellipse fits beside the controls. Bound it by its box
            // and measure against each obstacle expanded by that box.
            let bounds = CGRect(origin:.zero,size:size).insetBy(dx:rx,dy:ry)
            var r = min(cap, -Self.clearance(p,bounds,corner))
            for tile in tiles {
                let outer = tile.insetBy(dx:-rx,dy:-ry)
                r = min(r, Self.clearance(p,outer,rounding(tile)) + min(2,b/38),
                        Self.clearance(p,outer.insetBy(dx:4,dy:4),5))
            }
            for part in buttons + [divider].compactMap({$0}) {
                r = min(r, Self.clearance(p,part.insetBy(dx:-rx,dy:-ry),0)-0.4)
            }
            guard r >= 2.45, flights.count < 2 else { return }
            let reach = r + excursion
            guard hypot(p.x-moon.x,p.y-moon.y) > reach + moonRadius,
                  flowers.allSatisfy({ hypot(p.x-$0.center.x,p.y-$0.center.y) > reach + $0.radius }),
                  flights.allSatisfy({ hypot(p.x-$0.center.x,p.y-$0.center.y) > reach + $0.radius + max($0.orbit.width,$0.orbit.height) }) else { return }
            flights.append(Flight(center:p, radius:r, orbit: CGSize(width:rx,height:ry), phase: flights.isEmpty ? 0 : 2.4))
        }

        if !pockets.isEmpty {
            let slot = min(pockets.count-1, pockets.count / 3)
            let span = (side ? 1.4 : 2.0) * unit
            moth(pockets[slot], span, span * 0.75, 9 * unit)
        }
        if side {
            let low = length - min(13 * unit, (length-tail)*0.42)
            let shoulder = divider.map(start) ?? tail
            addFlower(point(low, edge(false, 7 * unit)), 9 * unit)
            addFlower(point(low, edge(true, 7 * unit)), 9 * unit)
            for far in [true,false] where flights.count < 2 {
                moth(point(shoulder + 1.5*unit, edge(far,7.4*unit)), unit, 3.5*unit, 8*unit)
            }
        } else {
            let innerEdge = buttons.map(start).filter { $0 > tail }.min() ?? tail + 24*unit
            let near = (innerEdge + tail) / 2
            addFlower(point(near, b - 14 * unit), 12 * unit)
            addFlower(point(length - tip, b - tip), tip)
            moth(point(near, 23 * unit), 2.2 * unit, 8.5 * unit, 10.5 * unit)
        }
        for p in pockets.reversed() where flights.count < 2 { moth(p, unit, unit, 8 * unit) }
    }
}
