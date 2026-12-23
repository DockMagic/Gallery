import Foundation
var checks = 0
func check(_ ok:Bool,_ why:String) {
    expect(ok,why)
    checks += 1
}
var r = Rack()
check(r.plan() == nil,"empty")
r.target = "105"
check(r.plan()?.plates == [2500,1500,250],"largest first")
check(r.plan(40)?.total == 4000,"40 percent")
check(r.plan(60)?.total == 6250,"60 percent")
check(r.plan(80)?.total == 8250,"80 percent")
r.target = "102,5"
check(r.value == 10250,"decimal comma")
check(r.plan()?.lower == false,"exact decimal")
r.target = "19"
check(r.plan() == nil,"too light")
r.target = "20"
check(r.plan()?.plates == [],"bar alone")
check(r.plan(80) == nil,"warmup below bar")
r.kg = [2500,1500]
r.target = "80"
check(r.plan()?.plates == [1500,1500],"skip unusable largest")
r.target = "79.99"
check(r.plan()?.total == 7000 && r.plan()?.lower == true,"nearest below")
r.selected = []
check(r.plan()?.total == 2000,"no plates")
r.bar = 45
r.target = "228"
check(r.plan()?.total == 22500 && r.plan()?.plates == [4500,4500],"pounds")
for bad in ["-25","0","2e3","NaN","10.125","1,2.3",String(repeating:"9",count:10000)] {
    r.target = bad
    check(r.plan() == nil,"invalid input")
}
r.target = "999.99"
r.nudge(true)
check(r.target == "999.99" && r.plan()?.total == 99500,"upper limit")
r.target = ""
r.nudge(true)
check(r.target == "45","start with bar")
let legacy = try Rack.read(#"{"target":75,"bar":15}"#)
check(legacy.plan()?.total == 7500,"older settings")
check((try? Rack.read("broken")) == nil,"corrupt storage")
let initial = try Rack.read(nil)
check(initial == Rack(),"first run")
let clock = ISO8601DateFormatter()
var storage = [Date:String]()
for stamp in ["2024-02-29T23:59:59Z","2026-12-31T23:59:59Z"] {
    if let before = clock.date(from:stamp) {
        storage[before] = try r.save()
        let after = before.addingTimeInterval(1)
        let restored = try Rack.read(storage.filter{$0.key < after}.max(by:{$0.key < $1.key})?.value)
        check(restored == r && restored.plan() == r.plan(),"persistent across midnight")
    }
}
check(storage.count == 2,"both dates")
print("\(checks) checks passed")
