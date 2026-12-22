import Foundation

var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func local(_ day: Int, _ hour: Int = 12) -> Date {
    cal.date(from:DateComponents(year:2026,month:3,day:day,hour:hour))!
}
let t = local(4)
func after(_ seconds: Double) -> Date { t.addingTimeInterval(seconds) }
func saved(_ g: Garden) -> Garden { try! Garden.decode(g.encoded()) }
func roundTrip(_ g: Garden) { expect(saved(g) == g, "state round trip \(g.phase)") }

var garden = Garden()
expectEqual(garden.clock(t),"25:00")
expect(garden.shelf.isEmpty,"no preview jars on first launch")
garden.apply(.length(15),at:t)
expectEqual(garden.minutes,25)
garden.apply(.choose(.mint),at:t)
garden.apply(.length(50),at:t)
garden.apply(.start,at:t)
garden.apply(.choose(.cosmos),at:t)
garden.apply(.length(25),at:t)
garden.apply(.start,at:after(1))
expectEqual(garden.plant.rawValue,"Mint")
expectEqual(garden.clock(after(1)),"49:59")
expectEqual(garden.stage(t),0)
expectEqual(garden.clock(after(59.9)),"49:01")
garden.apply(.tick,at:after(60))
expectEqual(garden.banked,60)
roundTrip(garden)
garden = saved(garden)
garden.apply(.pause,at:after(70.5))
expectEqual(garden.clock(after(3700)),"48:50")
expect(garden.end == nil,"pause cancels deadline")
roundTrip(garden)
garden.apply(.resume,at:after(3700))
expectEqual(garden.clock(after(3720)),"48:30")
garden.apply(.abandon,at:after(3751.25))
expectEqual(garden.shelf.count,1)
expectEqual(garden.shelf[0].seconds,121.75)
expect(!garden.shelf[0].mature,"give up becomes a sprout")
garden.apply(.abandon,at:after(3800))
expectEqual(garden.shelf.count,1)
garden.apply(.alerts,at:after(3800))
expect(!saved(garden).alerts,"quiet preference persists")
roundTrip(garden)

var gap = Garden()
gap.apply(.start,at:t)
gap.apply(.tick,at:after(42))
gap = saved(gap)
gap.apply(.tick,at:after(6000))
expect(gap.phase == .paused && gap.shelf.isEmpty,"long gap doesn't grow a plant")
expectEqual(gap.clock(after(6000)),"24:18")
gap.apply(.abandon,at:after(6250))
expectEqual(gap.shelf.first?.seconds,42)
gap.apply(.start,at:after(6350))
gap.apply(.tick,at:after(6300))
expect(gap.phase == .paused,"clock went back")
expectEqual(gap.clock(t),"25:00")

for duration in [25,50] {
    var run = Garden()
    run.apply(.length(duration),at:t)
    run.apply(.start,at:t)
    let end = Double(duration*60)
    var stages = Set<Int>()
    for n in stride(from:0.0,to:end,by:30) {
        run.apply(.tick,at:after(n))
        if n == end/2 { expectEqual(run.progress(after(n)),0.5) }
        stages.insert(run.stage(after(n)))
    }
    expectEqual(stages.sorted(),Array(0...10))
    expectEqual(run.clock(after(end-0.01)),"00:01")
    var stopped = run
    stopped.apply(.abandon,at:after(end-0.5))
    expect(!stopped.shelf[0].mature,"late stop still a sprout")
    run.apply(.abandon,at:after(end))
    run.apply(.tick,at:after(end+1))
    expect(run.phase == .grown,"completion wins at deadline")
    expectEqual(run.clock(after(end)),"00:00")
    expectEqual(run.shelf.count,1)
    expect(run.shelf[0].mature,"one mature jar")
    expectEqual(run.shelf[0].seconds,end)
    roundTrip(run)
    var skipped = run
    skipped.apply(.skip,at:after(end+4))
    expect(skipped.phase == .ready,"skip break")
    run.apply(.rest,at:after(end+10))
    expectEqual(run.clock(after(end+10)),"05:00")
    roundTrip(run)
    run.apply(.tick,at:after(end+309.99))
    expectEqual(run.clock(after(end+309.99)),"00:01")
    run.apply(.tick,at:after(end+310))
    expect(run.phase == .ready,"break ends on its own")
    expectEqual(run.shelf.count,1)
    expectEqual(run.shelf[0].seconds,end)
}
expectEqual(Garden.time(0),"0m")
expectEqual(Garden.time(59.999),"<1m")
expectEqual(Garden.time(3599),"59m")
expectEqual(Garden.time(3600),"1h")
expectEqual(Garden.time(4201),"1h 10m")
let interval = Garden.week(local(8),cal)
expectEqual(interval.start,local(2,0))
expectEqual(interval.end,local(9,0))
expectEqual(interval.duration,167*3600)
var weekly = Garden()
for day in [local(1),local(2,0),local(8,23),local(9,0)] {
    weekly.shelf.append(Specimen(plant:.cosmos,ended:day,seconds:1500,mature:true))
}
expectEqual(weekly.jars(local(8,23),cal).count,2)
expectEqual(weekly.jars(local(3),cal).count,1)
weekly.apply(.tick,at:local(9,0),calendar:cal)
expectEqual(weekly.shelf.count,1)
var utc = cal
utc.timeZone = TimeZone(secondsFromGMT:0)!
expectEqual(Garden.week(local(8,23),utc).start,local(8,20))
let jan = cal.date(from:DateComponents(year:2027,month:1,day:1))!
expectEqual(cal.component(.year,from:Garden.week(jan,cal).start),2026)

let good = try! Garden().encoded()
for bad in ["", "not JSON", "{}", good.replacingOccurrences(of:"25",with:"-3"),
            good.replacingOccurrences(of:"Cosmos",with:"Unknown"),
            good.replacingOccurrences(of:"ready",with:"growing")] {
    expect((try? Garden.decode(bad)) == nil,"reject invalid saved data")
}
print("Session, shelf, calendar, growth, clock and storage tests finished.")

var hidden = Garden()
hidden.apply(.start, at:t)
hidden.apply(.tick, at:after(1000), awakeSeconds:999.9)
expectEqual(hidden.clock(after(1000)),"08:20")
expect(hidden.phase == .growing,"hidden Dock keeps time")
hidden.apply(.tick, at:after(1650), awakeSeconds:650)
expect(hidden.phase == .grown,"hidden Dock finishes once")
expectEqual(hidden.shelf.first?.ended,after(1500))
hidden.apply(.rest, at:after(1650))
hidden.apply(.skip, at:after(1700))
expect(hidden.phase == .ready && hidden.end == nil,"stop break")
hidden.apply(.start, at:after(1800))
hidden.apply(.tick, at:after(2300), awakeSeconds:7)
expect(hidden.phase == .paused,"sleep pauses a session")
var corrupt = Garden()
corrupt.apply(.start,at:t)
corrupt.end = after(86400)
expect((try? Garden.decode(corrupt.encoded())) == nil,"impossible timer deadline")
var rollover = Garden()
let monday = local(9,0)
rollover.apply(.start, at:monday.addingTimeInterval(-1500), calendar:cal)
rollover.apply(.tick, at:monday, calendar:cal, awakeSeconds:1500)
expectEqual(rollover.jars(monday,cal).count,1)
expectEqual(rollover.shelf.first?.ended,monday)
