import Foundation

for i in 0..<18 {
    let levels = (0...348).map { Music.level(i, Double($0) * 0.1) }
    expect(levels.min()! == 0 && levels.max()! > 0.99, "Every voice rises and releases")
    expect(abs(levels[0] - levels.last!) < 0.000001, "Continuous repeat")
    expect(zip(levels, levels.dropFirst()).allSatisfy { abs($0 - $1) < 0.045 }, "Gentle crossfade")
}
for i in -10...110 {
    let tint = Tint.at(Double(i) / 100)
    expect([tint.r,tint.g,tint.b].allSatisfy { (0...1).contains($0) }, "Colour in range")
}
func luminance(_ r: Double, _ g: Double, _ b: Double) -> Double {
    func linear(_ v: Double) -> Double { pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
}
let worst = (luminance(0.90, 0.93, 1) + 0.05) / (luminance(0.38, 0.38, 0.38) + 0.05)
print("Worst secondary contrast on fully lit plate center", worst)
expect(worst >= 4.5, "Secondary contrast")

var layouts = 0
var checked = 0
for side in [false, true] {
    for breadth: Double in [28, 36, 48, 56, 68, 84] {
        for n in [0, 1, 2, 6, 14, 27] {
            var cursor: Double = side ? 17 : 8
            var tiles = [CGRect]()
            for i in 0..<n {
                let span = breadth * (side ? [1.25,0.86,0.66][i%3] : [0.78,1.7,2.6,4.6][i%4])
                let rect = side ? CGRect(x: 3, y: cursor, width: breadth - 6, height: span)
                                : CGRect(x: cursor, y: 4, width: span, height: breadth - 8)
                tiles.append(rect)
                cursor += span + (side ? 4 : 6)
            }
            let divider = side ? CGRect(x: 5, y: cursor, width: breadth - 10, height: 1)
                               : CGRect(x: cursor, y: 5, width: 1, height: breadth - 10)
            let length = cursor + (side ? 31 : 52)
            let size = side ? CGSize(width: breadth, height: length) : CGSize(width: length, height: breadth)
            let scene = OrganScene(size: size, side: side, tiles: tiles, separator: divider)
            expect(scene.banks.filter { $0.index != nil }.count == n, "Every tile has pipes")
            expect(scene.banks.last?.index == nil, "Artwork behind controls")
            layouts += 1
            for bank in scene.banks {
                let pipes = bank.pipes.sorted { $0.rank < $1.rank }
                let count = pipes.count
                if bank.index != nil { expect(count >= 3, "Pipes span each tile") }
                var lastOnset = -1.0
                for (rank, p) in pipes.enumerated() {
                    checked += 1
                    expect(bank.slot.contains(p.frame) && !p.frame.intersects(divider), "Whole pipe clear of separator")
                    expect(p.frame.width >= 4 && p.frame.height > p.frame.width, "Upright pipes at Dock size")
                    expect(p.rank == rank && (rank == 0 || p.frame.height >= pipes[rank-1].frame.height), "Ascending heights")
                    let onset = (0...150).first { Music.strike(rank: rank, count: count, age: Double($0)/100) > 0 }!
                    expect(Double(onset) > lastOnset, "Distinct onset")
                    lastOnset = Double(onset)
                    let peak = Music.light(p, count: count, time: 1, age: lastOnset/100 + 0.25, power: 1)
                    let settled = Music.light(p, count: count, time: 1, age: 3, power: 1)
                    let off = Music.light(p, count: count, time: 1, age: 3, power: 0)
                    expect(peak.accent == 1 && peak.height == 1 && peak.brightness == 1, "Fully lit")
                    expect(settled.accent == 0.63 && settled.height >= off.height && off.accent == 0, "Settles, then releases")
                }
            }
        }
    }
}
print(layouts, "layouts,", checked, "pipes")
