import Foundation
var b = Book()
expect(b.current.available.isEmpty, "first run")
b.current.edit("  Tacos  \r\n\t\n寿司\nTacos\rPizza\n🍜\n")
expectEqual(b.current.entries, ["Tacos","寿司","Pizza","🍜"])
b.current.pick("Pizza")
expectEqual(b.current.available.count,4)
b.current.eliminate = true
for name in b.current.entries {
    b.current.pick(name)
    expect(!b.current.available.contains(name),"removed")
    expect(b.current.display.contains(name),"winner still visible")
}
expect(b.current.available.isEmpty,"complete")
let end = b.current
b.current.pick("Tacos")
expectEqual(b.current,end)
b.current.reset()
expectEqual(b.current.available.count,4)
b.current.revert()
expect(b.current.available.isEmpty,"undo reset")
b.add()
b.current.edit("Solo")
b.current.eliminate = true
b.current.pick("Solo")
expectEqual(b.current.display,["Solo"])
b.sound = false
let saved = try b.encoded()
let copy = try Book.decode(saved)
expectEqual(copy,b)
expectEqual(copy.wheels[0].round,end.round)
b.current.revert()
expectEqual(b.current.available,["Solo"])
b.current.pick("Solo")
b.current.edit("New")
expectEqual(b.current.round,Round())
b.delete()
b.delete()
expectEqual(b.wheels,[Wheel()])
expect((try? Book.decode("bad")) == nil,"bad save")
for n in [1,2,3,7,24,120,501] {
    let names = (0..<n).map(String.init)
    for i in names.indices {
        let s = Spin(choices:names,index:i,start:100)
        expectEqual(s.progress(99),0)
        expectEqual(s.progress(104),1)
        expect(abs(s.rotation(1) + Double(i)/Double(n) - 4) < 0.000001,"pointer centered")
        let last = s.crossing(4*n-i-1)
        expect(last < s.duration && last > s.crossing(0),"tick timing")
        expect(abs((s.turns-s.rotation(last/s.duration))*Double(n)-0.5)<0.000001,"last tick")
    }
}
print("Round, storage, parsing and spin checks passed")
for origin in 0..<8 {
    for i in 0..<8 {
        let s = Spin(choices:(0..<8).map(String.init),index:i,start:0,origin:origin)
        expectEqual(s.rotation(0),-Double(origin)/8)
        expectEqual(s.rotation(1),4-Double(i)/8)
        expect(abs(s.rotation(s.crossing(s.crossings-1)/s.duration)*8 - (31.5-Double(i)))<0.00001,"final flap")
    }
}
