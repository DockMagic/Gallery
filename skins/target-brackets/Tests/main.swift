import Foundation

expectEqual(LockTravel.position(0), 0, "open")
expectEqual(LockTravel.position(1), 1, "settled")
expect(LockTravel.position(0.65) - LockTravel.position(0.54) > 0.45, "snap")
expectEqual(LockTravel.flash(0.68), 1, "preview catches flash")
expectEqual(LockTravel.flash(1), 0, "no repeat")
for side in [false, true] {
    let open = LockTravel.inset(side: side, position: 0)
    let lock = LockTravel.inset(side: side, position: 1)
    let peak = LockTravel.inset(side: side, position: LockTravel.position(0.65))
    expect(lock.x-open.x >= 5.5 && lock.y-open.y >= 5.5, "diagonal travel")
    expect(peak.x-lock.x > 0.8 && peak.y-lock.y > 0.8, "visible overshoot")
    let gap = side ? 6 + open.y*2 : 9 + open.x*2
    expect((4...6).contains(gap - 0.7), "resting gap including edge highlight")
}
var last: CGFloat = 0
for n in 0...100 {
    let t = CGFloat(n)/100
    let p = LockTravel.position(t)
    expect(n <= 65 ? p >= last : p <= last, "one glide and one settle")
    last = p
}
for count in [3,5,7] {
    var previous: CGFloat = 0
    for i in 0..<count {
        let t = LockTravel.tickTime(i, count: count)
        expect(t - previous > 0.1 && t < 0.9, "distinct tick in sequence")
        previous = t
    }
}

for side in [false, true] {
    let minor = LockTravel.endTick(side: side, centre: false)
    let major = LockTravel.endTick(side: side, centre: true)
    expectEqual(minor.length, 3, "short end marks")
    expectEqual(major.length, 4, "long centre mark")
    for tick in [minor, major] {
        let gutter: CGFloat = side ? 6 : 9
        expect(gutter + 2 * tick.start >= 3, "clear glass between opposing marks")
        expect(tick.start + tick.length <= (side ? 2.5 : 1), "limited reach into face")
    }
}
