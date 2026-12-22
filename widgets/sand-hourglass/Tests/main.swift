import Foundation

typealias GlassState = HourglassState
let iso = ISO8601DateFormatter()
let start = iso.date(from:"2028-02-29T23:59:30Z")!
func after(_ amount: Double) -> Date { start.addingTimeInterval(amount) }
func roundTrip(_ s: GlassState) -> GlassState {
    let text = try! s.encoded()
    let copy = GlassState.decode(text)
    expectEqual(copy, s)
    return copy
}
var timer = GlassState()
expectEqual(timer.phase, .ready)
expectEqual(timer.readout(start), "15:00")
expectEqual(timer.upper(start), 0)
timer.select(-100)
expectEqual(timer.minutes,1)
timer.select(Int.max)
expectEqual(timer.readout(start),"60:00")
timer.select(2)
timer.sand = .jade
timer.toggle(start)
timer.select(59)
expectEqual(timer.minutes, 2)
expectEqual(timer.deadline, iso.date(from:"2028-03-01T00:01:30Z"))
expectEqual(timer.tileMinutes(after(59.99)),2)
expectEqual(timer.tileMinutes(after(60)),1)
expectEqual(timer.readout(after(119.99)), "00:01")
expectEqual(timer.readout(after(-10)), "02:00")
expectEqual(timer.readout(after(120)), "00:00")
expectEqual(timer.upper(after(30)),0.75)
let restored = roundTrip(timer)
expectEqual(restored.readout(after(73)),"00:47")
var elapsed = restored
elapsed.settle(after(120.5))
expectEqual(elapsed.phase,.running)
elapsed.settle(after(121))
expectEqual(elapsed.phase,.done)
expectEqual(elapsed.deadline,nil)
elapsed = roundTrip(elapsed)
elapsed.toggle(after(203))
expectEqual(elapsed.deadline,after(323))
timer.toggle(after(25.25))
expectEqual(timer.phase,.paused)
expectEqual(timer.deadline,nil)
timer = roundTrip(timer)
expectEqual(timer.left(after(860000)),94.75)
timer.toggle(after(300))
expectEqual(timer.deadline,after(394.75))
timer.reverse(after(301))
expectEqual(timer.deadline,after(327.25))
timer.reverse(after(301))
expectEqual(timer.deadline,after(394.75))
timer.toggle(after(303))
timer.reverse(after(605))
expectEqual(timer.left(after(605)),28.25)
timer.alerts = false
timer.reset()
timer = roundTrip(timer)
expectEqual(timer.sand, .jade)
expectEqual(timer.alerts,false)
expectEqual(timer.phase,.ready)
expectEqual(timer.deadline,nil)
timer.toggle(start)
timer.reverse(start)
expectEqual(timer.deadline,after(120))
timer.settle(after(999999))
expectEqual(timer.phase,.done)

let spring = iso.date(from:"2026-03-08T01:59:30-08:00")!
timer.select(1)
timer.toggle(spring)
expectEqual(timer.deadline, iso.date(from:"2026-03-08T03:00:30-07:00"))
for bad: String? in [nil, "", "nan", "{}", "{\"minutes\":2}", "[]"] {
    expectEqual(GlassState.decode(bad), GlassState())
}
for broken in [GlassState(minutes:61), GlassState(minutes:0), GlassState(phase:.running),
               GlassState(phase:.paused,held:-2), GlassState(phase:.paused,held:901),
               GlassState(phase:.ready,deadline:start)] {
    expectEqual(GlassState.decode(try! broken.encoded()), GlassState())
}
for n in 1...60 {
    let angle = Dial.degrees(n) * .pi/180
    expectEqual(Dial.minutes(x:147*sin(angle),y:-147*cos(angle),previous:30),n)
}
expectEqual(Dial.minutes(x:0,y:0,previous:42),42)
expectEqual(Dial.minutes(x:0,y:100,previous:1),1)
expectEqual(Dial.minutes(x:0,y:100,previous:60),60)
expectEqual(Dial.minutes(x:.nan,y:1,previous:31),31)
let levels = Chamber.levels
expectEqual(levels.top.count,levels.base.count)
expect(levels.top.last! < 78 && levels.base.last! < 83, "headroom at both ends")
var monotone = true
var contained = true
for step in 0...100 {
    let f = Double(step)/100
    if step > 0 {
        for upper in [true, false] {
            monotone = monotone && levels.height(f,upper:upper) >= levels.height(f-0.01,upper:upper)
        }
    }
    let flow = Flow(fraction:f,sand:.rose,deadline:start)
    for p in flow.grains(at:after(-f*60)) {
        if p.y < 0 || p.y > 84 || abs(p.x) > Chamber.radius(p.y) { contained = false }
    }
}
expect(monotone,"sand heights increase with area")
expect(contained,"all airborne grains remain in glass")
let tail = Flow(fraction:0,sand:.honey,deadline:start)
expect(!tail.grains(at:after(0.16)).isEmpty,"tumble after zero")
expect(tail.grains(at:after(1)).isEmpty,"last grains settle")
expect(Flow(fraction:0.3,sand:.honey,deadline:nil).grains(at:start).isEmpty,"no motion at rest")
var alert = GlassState(minutes:1)
expectEqual(alert.alertTime(at:start),nil)
alert.toggle(start)
expectEqual(alert.alertTime(at:start),after(60))
alert.reverse(after(12))
expectEqual(alert.alertTime(at:after(12)),after(24))
expectEqual(alert.alertTime(at:after(24)),nil)
alert.alerts = false
expectEqual(alert.alertTime(at:after(13)),nil)
alert.alerts = true
alert.toggle(after(15))
expectEqual(alert.alertTime(at:after(16)),nil)
alert.toggle(after(21))
expectEqual(alert.alertTime(at:after(21)),after(30))
alert.reset()
expectEqual(alert.alertTime(at:after(22)),nil)
print("Timing, storage, alerts, dial and flow checks completed")
