import Foundation
var p = Manifest(size:"1",speed:"100")
expectEqual(p.efficiency,"80")
expectEqual(p.seconds(),100)
expectEqual(p.seconds(1000),10)
expectEqual(p.seconds(10000),1)
p.unit = "GiB"
expect(abs((p.seconds() ?? 0)-107.3741824)<0.00001,"binary")
p.unit = "TB"
p.speed = "1"
p.rate = "Gbps"
expectEqual(p.seconds(),10000)
p.unit = "MB"
expectEqual(p.seconds(),0.01)
expectEqual(p.duration,1)
for s in ["-1","0","NaN","inf","1a","",String(repeating:"9",count:500)] {
    p.size = s
    expect(p.seconds() == nil,"reject invalid size")
}
p.size = "1"
p.efficiency = "101"
expect(p.seconds() == nil,"invalid efficiency")
p.efficiency = "80"
p.speed = "0"
expect(p.seconds() == nil,"zero rate")
expectEqual(Manifest.read("1.500,5",Locale(identifier:"de_DE")),1500.5)
p = Manifest(size:"1",speed:"100")
let midnight = Date(timeIntervalSince1970:2678400)
p.deadline = midnight
expectEqual(p.latest(),midnight.addingTimeInterval(-100))
p.start = midnight
expectEqual(p.progress(midnight.addingTimeInterval(50)),0.5)
expectEqual(p.progress(midnight.addingTimeInterval(200)),1)
expectEqual(p.progress(midnight.addingTimeInterval(-8)),0)
let data = try JSONEncoder().encode(p)
let copy = try Manifest.restore(String(decoding:data,as:UTF8.self))
expectEqual(copy.end,p.end)
expectEqual(copy.deadline,midnight)
let old = try Manifest.restore(#"{"size":1,"speed":100}"#)
expectEqual(old.seconds(),100)
expect((try? Manifest.restore("bad")) == nil,"corrupt storage")
expectEqual(Manifest.label(4800),"1h 20m")
var clock = Manifest(size:"1",speed:"100")
expect(clock.nextChange(after:midnight,popup:false) == nil,"no idle redraw")
clock.start = midnight
expectEqual(clock.nextChange(after:midnight,popup:false),midnight.addingTimeInterval(1))
expectEqual(clock.nextChange(after:midnight.addingTimeInterval(99.7),popup:true),clock.end)
expect(clock.nextChange(after:midnight.addingTimeInterval(100),popup:true) == nil,"finished clock stops")
clock.size = "48"
expectEqual(clock.nextChange(after:midnight,popup:false),midnight.addingTimeInterval(31))
expectEqual(clock.nextChange(after:midnight,popup:true),midnight.addingTimeInterval(16))
clock.start = nil
clock.deadline = midnight.addingTimeInterval(5000)
let windowWake = clock.nextChange(after:midnight,popup:true)
expect(abs((windowWake?.timeIntervalSince(midnight) ?? 0)-20.01)<0.001,"start window refreshes on minute change")
expect(clock.nextChange(after:midnight,popup:false) == nil,"deadline only changes popup")
expectEqual(Manifest.label(4800,short:true),"80m")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
expectEqual(stamp(midnight.addingTimeInterval(2454),now:midnight,calendar:cal),"Today 00:40")
expectEqual(stamp(midnight.addingTimeInterval(2454),now:midnight.addingTimeInterval(-1),calendar:cal),"Tomorrow 00:40")
expectEqual(stamp(midnight.addingTimeInterval(172800),now:midnight,calendar:cal),"Feb 3 · 00:00")
expectEqual(Manifest().startAdvice(midnight),"Enter size and speed to compare links")
clock.deadline = midnight.addingTimeInterval(clock.duration+6779)
expectEqual(clock.startAdvice(midnight),"Start within 1h 52m")
expectEqual(clock.startAdvice(midnight.addingTimeInterval(6720)),"Start now")
expectEqual(clock.startAdvice(midnight.addingTimeInterval(6780)),"Too late to finish by the deadline")
clock.start = midnight
expectEqual(clock.startAdvice(midnight),"Started on time")
expectEqual(clock.progress(midnight),0)
expectEqual(clock.progress(midnight.addingTimeInterval(1980)),0.4125)
expectEqual(clock.progress(midnight.addingTimeInterval(4800)),1)
