import SwiftUI

// Bound contrast against the brightest possible background (including a passing leaf).
func contrast(wash: Double, glaze: Double) -> Double {
    let pine = Grove.pine.resolve(in: EnvironmentValues())
    let jade = Grove.jade.resolve(in: EnvironmentValues())
    func component(_ base: Float, _ tint: Float) -> Double {
        let darkened = 1 - wash + Double(base) * wash
        let channel = darkened * (1 - glaze) + Double(tint) * glaze
        return pow((channel + 0.055) / 1.055, 2.4)
    }
    let r = component(pine.red, jade.red)
    let g = component(pine.green, jade.green)
    let b = component(pine.blue, jade.blue)
    return 1.05 / (0.05 + 0.2126*r + 0.7152*g + 0.0722*b)
}
for (wash, glaze) in [(Grove.wash, 0.0), (Grove.wash, 0.08), (Grove.litWash, 0.07),
                      (Grove.wash, 0.055), (Grove.litWash, 1 - 0.93 * 0.92)] {
    let ratio = contrast(wash: wash, glaze: glaze)
    print("White on panel", ratio)
    expect(ratio >= 4.5, "white text remains legible")
}

expectEqual(Grove.ease(-1), 0)
expectEqual(Grove.ease(0.5), 0.5)
expectEqual(Grove.ease(1.5), 1)
for side in [true, false] {
    for width: CGFloat in [26, 48, 84] {
        for count in [0, 1, 6, 22] {
            var tiles: [CGRect] = []
            var along = width * 0.25
            for i in 0..<count {
                let length = width * (0.8 + CGFloat(i % 3) * 0.95)
                let rect = side
                    ? CGRect(x: 2, y: along, width: width-4, height: length)
                    : CGRect(x: along, y: 2, width: length, height: width-4)
                tiles.append(rect)
                along += length + 3
            }
            let length = along + width * 1.2
            let size = side ? CGSize(width: width, height: length) : CGSize(width: length, height: width)
            let scene = Grove(size: size, side: side)
            let stems = scene.stems(tiles: tiles)
            let control = CGRect(x: side ? 4 : along+3, y: side ? along+3 : 4,
                                 width: width*0.33, height: width*0.33)
            for rect in tiles + [control] {
                let rim = scene.rim(rect).boundingRect
                expect(rect.contains(rim), "outline fits")
                expect(rim.width > rect.width * 0.8 && rim.height > rect.height * 0.8, "full rim")
                let y = side ? rect.midY : 0
                let offsets = stems.map { scene.offset($0, y: y, focus: rect) }
                expectEqual(offsets.filter { $0 < 0 }.count, 1)
                expectEqual(offsets.filter { $0 > 0 }.count, 1)
                if side {
                    expectEqual(scene.offset(stems[0], y: rect.maxY + width*2, focus: rect), 0)
                }
            }
            for stem in stems {
                expect(stem.x > 0 && stem.x < size.width, "stem within bar")
                expectEqual(scene.offset(stem, y: 0, focus: nil), 0)
                let wind = (0..<80).map { scene.sway(stem, time: CGFloat($0)/7) }
                expect(wind.allSatisfy { abs($0) <= 0.03001 }, "gentle wind")
                expect(wind.max()! - wind.min()! > 0.02, "stem moves")
            }
            let duration = side ? 8.0 : 5.6
            expect(scene.fallingLeaf(duration) == nil, "quiet interval begins")
            expect(scene.fallingLeaf(15.99) == nil, "quiet between leaves")
            expectEqual(scene.fallingLeaf(16)?.alpha, 0)
            for cycle in 0..<6 {
                var last: CGFloat = -1
                var angle: Double = 0
                for sample in 0..<40 {
                    let time = Double(cycle)*16 + Double(sample)*duration/40
                    guard let leaf = scene.fallingLeaf(time) else {
                        expect(false, "missing leaf")
                        continue
                    }
                    expect(scene.bounds.contains(leaf.position), "leaf in grove")
                    expect(leaf.position.y > last, "falls down the screen")
                    last = leaf.position.y
                    angle = leaf.angle
                }
                expect(angle > 4, "leaf spins")
            }
        }
    }
}
