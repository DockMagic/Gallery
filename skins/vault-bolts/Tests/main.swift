import Foundation

var sizes = 0
for short in [18, 22, 28, 32, 36, 40, 44, 50, 51, 60, 72, 96] {
    for multiple in 4...20 {
        let a = CGFloat(short)
        let b = a * CGFloat(multiple) / 4
        for size in [CGSize(width: a, height: b), CGSize(width: b, height: a)] {
            sizes += 1
            let lock = Lockwork(size)
            let half = lock.count / 2
            expect(lock.across >= 2 && lock.down >= 2, "Bolts on all four sides")
            expect(lock.radius <= a / 4, "Rounded corners stay clear of content")
            var lastStart: CGFloat = -1
            for i in 0..<lock.count {
                let bolt = lock.bolt(i)
                let p = bolt.point
                let other = lock.bolt((i + half) % lock.count).point
                expect(abs(p.x + other.x - size.width) < 0.001 &&
                       abs(p.y + other.y - size.height) < 0.001, "Opposing cylinders align")
                let edge = [p.y, size.width - p.x, size.height - p.y, p.x][bolt.side]
                expect(edge == 0, "Bolt seated on frame")
                if i > 0 {
                    let previous = lock.bolt(i - 1)
                    let dx = p.x - previous.point.x
                    let dy = p.y - previous.point.y
                    if previous.side == bolt.side {
                        expect([dx, dy, -dx, -dy][bolt.side] >= 8.9 * lock.unit, "Clockwise sockets stay separate")
                    } else {
                        expect(bolt.side == previous.side + 1, "Clockwise turn")
                    }
                }
                expect(lock.travel(i, at: 0) == 0, "Locked at rest")
                expect(lock.travel(i, at: 0.63) == 1, "Fully retracted before lift")
                var last: CGFloat = 0
                var start: CGFloat = 1
                var smooth = true
                for tick in 0...100 {
                    let t = CGFloat(tick) / 100
                    let value = lock.travel(i, at: t)
                    if value > 0 { start = min(start, t) }
                    if value < last || value > 1 { smooth = false }
                    last = value
                }
                expect(smooth && start > lastStart, "Ordered travel without overshoot")
                lastStart = start
            }
        }
    }
}
expect(Lockwork.lift(at: 0.63) == 0, "No early opening")
expect(abs(Lockwork.lift(at: 0.815) - 0.5) < 0.0001, "Lift midpoint")
expect(Lockwork.lift(at: 1) == 1, "Fully open")
for width: CGFloat in [24, 40, 48, 56, 96] {
    for length: CGFloat in [40, 86, 142, 420, 872, 1600, 3200] {
        let n = Steel.panels(length: length, width: width)
        expect(n >= 1, "At least one panel")
        let pitch = length / CGFloat(n)
        expect(n == 1 || (pitch >= width * 0.98 && pitch <= width * 1.66), "Broad panels")
        expect(abs(CGFloat(n) * pitch - length) < 0.001, "No partial end panel")
    }
}
print("Checked \(sizes) tile geometries with 101 travel samples per bolt and 35 wall sizes.")
