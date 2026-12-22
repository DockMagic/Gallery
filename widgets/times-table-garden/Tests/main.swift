import Foundation
var g = try! Garden.read(nil)
expectEqual(g.flowers,0)
g.input("enter")
expect(!g.checked,"empty")
for key in ["erase","0","0","2","a","-","9","3","4","erase"] { g.input(key) }
expectEqual(g.digits,"29")
g.practicing = true
let saved = try! Garden.read(g.encoded())
expectEqual(saved.digits,"29")
expect(saved.practicing,"tab")
g.input("enter")
let missed = g.index
g.input("enter")
expect(g.index != missed,"no immediate repeat")
expect(g.weight(missed) > g.weight(0),"prioritize missed")
var hits = 0
for t in 0..<g.growth.indices.map(g.weight).reduce(0,+) {
    if g.pick(t) == missed { hits += 1 }
}
expectEqual(hits,80)
for x in 1...12 {
    for y in 1...12 {
        g.index = (x-1)*12+y-1
        for _ in 0..<4 {
            g.checked = false
            g.digits = ""
            for d in String(x*y) { g.input(String(d)) }
            g.input("enter")
            expect(g.correct && g.checked,"product")
        }
    }
}
expectEqual(g.flowers,144)
let full = try! Garden.read(g.encoded())
expectEqual(full.growth,g.growth)
expectEqual(full.misses,g.misses)
expect(full.checked && full.correct,"feedback saved")
g.checked = false
g.digits = "0"
g.input("enter")
expectEqual(g.flowers,143)
expectEqual(g.growth[143],2)
g.index = 144
expect((try? Garden.read(g.encoded())) == nil,"invalid index")
expect((try? Garden.read("broken")) == nil,"bad save")
print("All 144 facts, selection weights, entry and persistence checked")
