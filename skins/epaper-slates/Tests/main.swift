import Foundation

expect(Refresh.progress(0.16) == 0, "brief inversion")
expect(abs(Refresh.progress(0.61) - 0.5) < 0.001, "midpoint")
expect(Refresh.progress(Refresh.duration) == 1, "complete")
var previous = 0.0
for frame in 0...24 {
    let current = Refresh.progress(Double(frame) / 12)
    expect(current >= previous && current <= 1, "monotone scan")
    previous = current
}
for row in 0..<2 {
    let resting = (0..<20).map { Refresh.dot($0, row, alternate: false) }
    let hovered = (0..<20).map { Refresh.dot($0, row, alternate: true) }
    expect(hovered.filter { $0 }.count == 8, "two dark cells per five")
    expect(zip(resting, hovered).filter { $0 != $1 }.count == 10, "half the cells change")
    for x in 0..<20 {
        expect(resting[x] != Refresh.dot(x, 1 - row, alternate: false), "checker")
        expect(hovered[x] == Refresh.dot(x + row, 0, alternate: true), "diagonal shift")
    }
    expect(resting.filter { $0 }.count == 10, "dither density")
}
for short: CGFloat in [16, 24, 40, 56, 96] {
    for factor in 1...5 {
        let long = short * CGFloat(factor)
        let pitch = Refresh.pitch(short, long)
        expect(pitch == Refresh.pitch(long, short), "orientation independent")
        expect(4 * pitch <= short * 0.31, "clear middle")
        if short >= 32 { expect((2...2.4).contains(pitch), "coarse pitch") }
        for length in [short, long] {
            let count = (length / pitch).rounded()
            expect(count >= 6 && abs(length / count - pitch) < pitch * 0.04, "square pixels")
        }
    }
}

expect((4...5).contains(Refresh.channelWidth), "stylus channel")
expect(Refresh.channelMargin >= Refresh.channelWidth + 1.3, "room for lip and gap")
