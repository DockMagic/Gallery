import SwiftUI

for side in [true, false] {
    for length in [1, 6, 36] {
        for size: CGFloat in [28, 40, 51, 80] {
            var start: CGFloat = 10
            for i in 0..<length {
                let span = size * CGFloat(1 + i % 3)
                let tile = side ? CGRect(x: 3, y: start, width: size, height: span)
                                : CGRect(x: start, y: 5, width: span, height: size)
                let ch = Channel(tile: tile, side: side, index: i)
                let bounds = tile.insetBy(dx: side ? -3 : -5, dy: side ? -1 : -5)
                expect(bounds.contains(ch.meter(0)) && bounds.contains(ch.meter(1)), "meters fit")
                expect(!ch.meter(0).intersects(ch.meter(1)), "stereo gap")
                expect(ch.cap(1).midY < ch.cap(0.5).midY && ch.cap(0.5).midY < ch.cap(0).midY, "glide")
                expect(bounds.contains(ch.cap(1)) && bounds.contains(ch.cap(0)), "caps fit")
                expect(ch.accent == Channel(tile: tile, side: side, index: i+6).accent, "colour cycle")
                for lane in 0...1 {
                    let samples = (0...160).map { ch.level(Double($0)/8, lane) }
                    expect(samples.allSatisfy { (0...1).contains($0) }, "meter range")
                    expect(samples.max()! - samples.min()! > 0.45, "active")
                    expect(zip(samples, samples.dropFirst()).allSatisfy { abs($0-$1) < 0.1 }, "smooth")
                }
                start += span + (side ? 3 : 6)
            }
        }
    }
}
print("Channel checks finished")
