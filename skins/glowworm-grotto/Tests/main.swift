import DockMagicKit
import SwiftUI

func relativeLuminance(_ color: Color, over base: Color = .black) -> Double {
    let f = color.resolve(in: EnvironmentValues())
    let b = base.resolve(in: EnvironmentValues())
    func linear(_ front: Float, _ back: Float) -> Double {
        let v = Double(front * f.opacity + back * (1 - f.opacity))
        return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(f.red, b.red) + 0.7152 * linear(f.green, b.green) + 0.0722 * linear(f.blue, b.blue)
}

let colors = GlowwormGrottoSkin().colors
let rock = Color(red: 0.06, green: 0.16, blue: 0.22)
var minimum = Double.infinity
for label in [colors.text!, colors.secondaryText!] {
    let rgb = label.resolve(in: EnvironmentValues())
    expect(rgb.green > rgb.blue && rgb.blue > rgb.red, "pale mint")
    for fill in [Color.clear, colors.hover!, colors.pressed!, colors.selected!] {
        let ratio = (relativeLuminance(label) + 0.05) / (relativeLuminance(fill, over: rock) + 0.05)
        minimum = min(minimum, ratio)
        expect(ratio >= 4.5, "text contrast on tinted stone")
    }
}
print("Lowest contrast on test swatch", minimum)

func checkLayout(_ edge: DockEdge, _ thickness: Double, _ count: Int) {
    let side = edge != .bottom
    var offset = 12.0
    var tiles = [CGRect]()
    for i in 0..<count {
        let span = (thickness - 8) * (i % 3 == 1 ? 2.4 : 1)
        let frame = side
            ? CGRect(x: 3, y: offset, width: thickness - 6, height: span)
            : CGRect(x: offset, y: 4, width: span, height: thickness - 8)
        tiles.append(frame)
        offset += span + (side ? 4 : 6)
    }
    let size = side ? CGSize(width: thickness, height: offset + 24) : CGSize(width: offset + 24, height: thickness)
    func scene(_ index: Int?) -> Cavern {
        Cavern(SkinContext(size: size, edge: edge, tiles: tiles, hoveredIndex: index))
    }
    let idle = scene(nil)
    expect(idle.drop == nil && scene(count).drop == nil, "no drop without a valid hover")
    expect(!idle.silk.isEmpty, "lit on short Docks")
    expect(idle.water < size.height && idle.water >= tiles.map(\.maxY).max()!, "pool below all tiles")
    expect(Set(idle.silk.map(\.period)).count == idle.silk.count, "separate periods")
    expect(idle.silk.allSatisfy { s in
        s.x > 0 && s.x < size.width && s.root < s.tip && s.tip < idle.water &&
        s.period >= 4.8 && s.period < 11 && s.near == 0 &&
        abs(s.light(0) - s.light(s.period)) < 0.000001
    }, "hanging silk and smooth periodic breathing")
    for i in Set([0, count / 2, count - 1]) {
        let live = scene(i)
        expectEqual(live.silk.map(\.tip), idle.silk.map(\.tip), "hover keeps every thread in place")
        expect(live.silk.contains { $0.near == 1 }, "lights up the hovered tile")
        if count >= 8 { expect(live.silk.contains { $0.near == 0 }, "distant lights stay quiet") }
        expect(zip(live.silk, idle.silk).allSatisfy { a, b in
            let peak = a.light((Double.pi / 2 - a.phase) * a.period / (2 * .pi))
            let trough = a.light((1.5 * Double.pi - a.phase) * a.period / (2 * .pi))
            return trough > 0 && peak <= 1 && peak > trough &&
                (a.near > 0 ? a.light(3) > b.light(3) : a.light(3) == b.light(3))
        }, "local breathing stays in bounds")
        guard let d = live.drop else { expect(false, "missing drop"); continue }
        let tile = tiles[i]
        let start = d.start
        expect(start.y >= 0 && start.y < d.water && start.x > 0 && start.x < size.width, "fall starts in the cave")
        expect(side ? (start.y >= tile.minY && start.y <= tile.maxY + 2) : abs(start.x - tile.maxX) < 10, "drop originates beside hovered tile")
        expect(!tiles.contains { start.x > $0.minX && start.x < $0.maxX }, "fall clears labels")
        expect(d.stage(-1) == nil && d.stage(0) == .fall(start.y), "entry")
        expect(d.stage(d.duration / 2) == .fall(start.y + (d.water - start.y) / 4), "accelerating fall")
        expect(d.duration >= 0.6 && d.stage(d.duration) == .ring(0), "one impact")
        expect(d.stage(d.duration + 1.15) == nil && d.stage(60) == nil, "ring ends and does not repeat")
    }
}

for edge in [DockEdge.bottom, .left, .right] {
    for thickness in [30.0, 48.0, 88.0] {
        for count in [1, 3, 14] { checkLayout(edge, thickness, count) }
    }
}
