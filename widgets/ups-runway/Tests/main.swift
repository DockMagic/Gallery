import Foundation
var count = 0
func check(_ ok: Bool, _ label: String) {
    count += 1
    print(ok ? "PASS" : "FAIL",label)
    expect(ok,label)
}
var p = Plan()
check(p.devices.isEmpty && p.runtime == nil && p.load == 0,"empty")
check(p.efficiency == "85" && p.health == "100","defaults")
p.wh = "200"; p.health = "80"; p.rating = "125"
p.draft = Device(name:"Switch",watts:"100")
p.commit()
check(abs((p.runtime ?? 0)-81.6)<0.00001,"efficiency and health")
check(!p.high,"at threshold")
p.rating = "124"
check(p.high,"above threshold")
p.indirect = true; p.volts = "20"; p.ah = "10"
check(p.energy == 200,"V times Ah")
p.draft = Device(name:"Router",watts:"100"); p.commit()
let first = p.devices[0].id, second = p.devices[1].id
check(p.flip(first) == "+41 min" && p.load == 100,"gain")
check(p.flip(second) == nil && p.runtime == nil,"last off clears gain")
p.editing = first; p.draft = Device(name:"Edited",watts:"20"); p.commit()
check(!p.devices[0].on && p.devices[0].watts == "20","edit preserves off")
p.remove(second)
check(p.devices.count == 1,"delete")
_ = p.flip(first)
p.health = "0"
check(p.runtime == 0,"dead battery")
p.health = "101"
check(p.runtime == nil,"invalid health")
p.health = "100"; p.efficiency = "0"
check(p.runtime == nil,"zero efficiency")
p.efficiency = "85"
check(["","NaN","-2","1e99","1.2.3","0",String(repeating:"9",count:500)].allSatisfy{number($0) == nil},"bad input")
check(number(" 2,5 ") == 2.5 && number("2.5") == 2.5,"decimal separators")
check(number("1000000000") != nil && number("1000000001") == nil,"input bounds")
check(minutes(0.1) == "<1" && minutes(1.5) == "2","rounding")
p.draft.name = "Unfinished"
let saved = try p.encoded()
let restored = try Plan.read(saved)
check(restored == p,"round trip including draft")
let older = try Plan.read(#"{"wh":200,"devices":[]}"#)
check(older.energy == 200 && older.efficiency == "85","legacy")
check((try? Plan.read("broken")) == nil,"corrupt data")
check((try? Plan.read(#"{"wh":"200","version":12}"#)) == nil,"future version")
let calendar = Calendar(identifier:.gregorian)
for month in [2,12] {
    let date = calendar.date(from:DateComponents(year:2024,month:month,day:month == 2 ? 29 : 31,hour:23,minute:59)) ?? Date()
    let after = date.addingTimeInterval(60)
    let again = try Plan.read(saved)
    check(calendar.component(.day,from:after) == 1 && again.runtime == p.runtime,"no date dependency across midnight month \(month)")
}
check(RuntimeGauge.level(nil) == 0 && RuntimeGauge.level(0) == 0, "unavailable and zero are empty")
check(RuntimeGauge.level(120) == 8 && RuntimeGauge.level(99999) == 8,"full scale and cap")
check(RuntimeGauge.level(60) == 4,"half runtime")
let level = RuntimeGauge.level(67.5)
check((0..<8).map { RuntimeGauge.fraction($0,at:level) } == [1,1,1,1,0.5,0,0,0],"partial fifth cell")
for step in 0...80 {
    let position = Double(step)/10
    let cells = (0..<8).map { RuntimeGauge.fraction($0,at:position) }
    if cells.filter({$0 > 0 && $0 < 1}).count > 1 || abs(cells.reduce(0,+)-position) > 0.00001 {
        check(false,"cell sequence")
    }
}
var demo = Plan.sample
let server = demo.devices[2].id
let initial = RuntimeGauge.level(demo.runtime)
check(demo.flip(server) == nil && RuntimeGauge.level(demo.runtime) < initial,"switch on drains")
check(demo.flip(server) == "+22 min" && RuntimeGauge.level(demo.runtime) == initial,"switch off refills")
demo.health = "0"
check(demo.flip(demo.devices[0].id) == nil && RuntimeGauge.level(demo.runtime) == 0,"no false gain at zero health")
let previous = try Plan.read(#"{"wh":"144","reduced":true,"devices":[]}"#)
check(previous.energy == 144,"old marker flag ignored")
print(count,"checks passed")
