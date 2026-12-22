for k in 1...9 {
    let s = Settings(speed: 1.5, spread: Double(k), top: true)
    let saved = Settings.read(s.encoded)
    expect(saved.top && saved.speed == 1.5 && saved.spread == Double(k), "round trip")
    for i in 0..<15 {
        expect(abs(s.angle(i, s.reunion) - 0.69) < 1e-9, "alignment")
        expect(abs(s.angle(i, s.reunion/2) - (i%2 == 0 ? 0.69 : -0.69)) < 1e-9, "opposing rows")
        expect(s.length(i) > s.length(i+1), "graduated lengths")
        expect(abs(s.angle(i, 12.3) - s.angle(i, s.reunion + 12.3)) < 1e-9, "repeat")
    }
    let wave = (0..<15).map { s.angle($0, s.reunion/15) }
    expect(wave.max()! > 0.65 && wave.min()! < -0.65, "wave")
}
var m = Movement(settings: Settings(), origin: 100)
m.change(Settings(speed: 2), at: 105)
expectEqual(m.elapsed(105), 5)
expectEqual(m.elapsed(107), 9)
m.change(Settings(spread: 9), at: 110)
expectEqual(m.elapsed(110), 0)
expectEqual(Settings.read(nil).speed, 1)
expectEqual(Settings.read("bad").spread, 5)
let limits = Settings.read(Settings(speed: -1, spread: 999).encoded)
expect(limits.speed == 0.25 && limits.spread == 9, "bounds")
