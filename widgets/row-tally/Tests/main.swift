import Foundation

var checks = 0
func check(_ ok: Bool, _ name: String) {
    expect(ok,name)
    checks += 1
}
let cable = Instruction(title:"Cross",interval:"8",start:"8")
let decrease = Instruction(title:"Decrease",interval:"6",start:"40")
check(!cable.applies(7) && cable.applies(8),"first cable")
check(!decrease.applies(34) && decrease.applies(40) && decrease.applies(46),"inclusive start")
check([cable,decrease].filter{$0.applies(40)}.count == 2,"simultaneous")
check(!Instruction(title:"Bad",interval:"0",start:"1").applies(1),"zero interval")
check(["-2","0","2.3","NaN","1e9",String(repeating:"9",count:5000)].allSatisfy{number($0)==nil},"invalid numbers")
check(number(" 999999999 ") == 999999999 && number("1000000000")==nil,"limit")
check(rowText(123456789) == "123M" && rowText(40) == "40","display")
var p = KnitProject(name:"Scarf",target:"30",rules:[cable])
check(p.problem == nil && KnitProject(name:" ",target:"1").problem != nil,"validation")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
let now = cal.date(from:DateComponents(year:2024,month:2,day:29,hour:23)) ?? Date()
p.step(false,at:now,calendar:cal)
check(p.done == 0 && p.row == 1,"floor")
for _ in 1...28 { p.step(true,at:now,calendar:cal) }
check(p.pace(now,calendar:cal)==2,"net pace")
check(p.finish(now,calendar:cal) == cal.date(byAdding:.day,value:1,to:now),"leap month finish")
check(p.pace(now.addingTimeInterval(14*86400),calendar:cal)==0,"expired day")
p.step(false,at:now.addingTimeInterval(3600),calendar:cal)
check(p.pace(now.addingTimeInterval(3600),calendar:cal)==27.0/14,"midnight unpick")
for _ in 0..<5 { p.step(true,at:now,calendar:cal) }
check(p.finished && p.done == 30 && p.row == 30,"cap")
p.step(false,at:now,calendar:cal)
check(!p.finished && p.row == 30,"undo finish")
p.repeatStep(false)
p.repeatStep(true)
check(p.repeats == 1 && p.done == 29,"independent repeats")
var b = Basket()
check(b.current == nil,"empty")
b.draft = p
b.commit()
b.draft = KnitProject(name:"Draft")
do {
    let raw = try b.encoded()
    let saved = try Basket.read(raw)
    check(saved.current?.days == p.days && saved.current?.rules.first?.applies(16) == true,"round trip")
    check(saved.draft?.name == "Draft" && saved.current?.repeats == 1,"draft and repeats")
    let legacy = try Basket.read(#"[{"id":"7D17C722-02EF-4666-86F7-73847E590047","name":"Hat","target":"20","done":5,"rules":[]}]"#)
    check(legacy.current?.row == 6,"older project")
    check((try? Basket.read("broken")) == nil,"preserve corrupt data")
    check((try? Basket.read(#"{"version":99,"projects":[],"index":0}"#)) == nil,"future data")
} catch { preconditionFailure("Unexpected persistence failure \(error)") }
print("\(checks) checks passed")
