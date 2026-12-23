import Foundation

var checks = 0
func check(_ ok:Bool, _ name:String) {
    expect(ok,name)
    checks += 1
}
var r = Recipe()
check(r.target == nil && r.shape == nil,"empty")
check(Stage.allCases.map(r.range) == ["106–112°C","112–116°C","118–120°C","121–130°C","132–143°C","146–154°C"],"sea level")
check(Recipe.altitude(" 600 ") == 600,"spaces")
check(Recipe.altitude("") == 0,"blank")
check(Recipe.altitude("9e3") == nil,"scientific notation")
check(Recipe.altitude(String(repeating:"9",count:300)) == nil,"overflow")
check(Recipe.altitude("-501") == nil && Recipe.altitude("-500") == -500,"lower bound")
check(Recipe.altitude("9000") == 9000 && Recipe.altitude("9001") == nil,"upper bound")
r.metres = "600"
check(r.range(.firm) == "116–118°C","elevation")
r.fahrenheit = true
check(r.range(.snap) == "291–306°F","convert after adjustment")
r.drag(2)
check(r.shape == .snap,"clamp hot")
r.drag(-1)
check(r.shape == .thread,"clamp cool")
let before = r
r.drag(.nan)
check(r == before,"invalid drag")
r = Recipe()
r.drag(6.0/48)
check(r.matches == [.thread,.soft],"overlap")
r.drag(11.0/48)
check(r.matches.isEmpty,"gap")
for stage in Stage.allCases {
    r.select(stage)
    check(r.shape == stage,"selected shape")
}
r.metres = "320"
r.fahrenheit = true
r.drag(0.33)
let saved = try r.encoded()
check(try Recipe.restore(saved) == r,"round trip")
let old = try Recipe.restore(#"{"target":"Firm ball"}"#)
check(old.reading == 119 && old.metres == "","older settings")
check((try? Recipe.restore("broken")) == nil,"broken data")
let odd = try Recipe.restore(#"{"reading":1e200,"target":"obsolete"}"#)
check(odd.shape == nil,"unknown target")
r.select(nil)
check(r.target == nil && r.reading == nil,"clear")
for timestamp in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z","2027-01-01T00:00:00Z"] {
    let record = try Recipe.restore("{\"target\":\"Firm ball\",\"savedAt\":\"\(timestamp)\"}")
    check(record == old,"legacy timestamp never expires a target")
}
check(Pour(phase:0).fall == 22,"drop starts above rim")
check(Pour(phase:0.35).fall == 88,"waterline impact")
check(Pour(phase:0.5).ripple > 0 && Pour(phase:0.5).set == 0,"ripple precedes setting")
check(Pour(phase:1).sink == 1 && Pour(phase:1).set == 1,"settled at rest")
print("Passed",checks,"checks")
