import AppKit
func roundtrip(_ s:Score)->Score {
    Score.decode(String(decoding:try! JSONEncoder().encode(s),as:UTF8.self))
}
expectEqual(Score.decode("invalid"),Score())
expectEqual(roundtrip(Score(values:[],step:-1)),Score())
expectEqual(roundtrip(Score(ink:5)),Score())
expectEqual(roundtrip(Score(paper:-1)),Score())
expectEqual(roundtrip(Score(step:12001)),Score())
let saved = Score(values:[50,500,360,100],ink:4,paper:4,step:700)
expectEqual(roundtrip(saved),saved)
let start = Score().position(0)
expect(abs(start.x-754)<0.001 && abs(start.y-299)<0.001,"phase")
let circle = Score(values:[100,100,0,0])
expect(abs(circle.position(600).x-955)<0.001,"period")
expect(saved.position(12000).x < 650,"decay")
for _ in 0..<100 {
    let s = Score.surprise()
    expectEqual(roundtrip(s),s)
    for i in stride(from:0,through:12000,by:43) {
        let p = s.position(i)
        expect(hypot(p.x-500,p.y-500)<455.01,"within paper")
    }
}
MainActor.assumeIsolated {
let m = Machine(Score())
m.start()
expectEqual(m.score.step,0)
m.tick(0)
m.tick(0.1)
expectEqual(m.score.step,30)
m.pause()
m.tick(9)
expectEqual(m.score.step,30)
m.start()
for i in 0...980 {m.tick(Double(i)/24)}
expectEqual(m.score.step,12000)
expectEqual(m.running,false)
}
let png = PrintPlate.png(saved)!
expectEqual(NSBitmapImageRep(data:png)?.pixelsWide,2400)
print("PNG bytes",png.count)
