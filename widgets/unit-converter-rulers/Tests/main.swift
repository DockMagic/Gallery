import Foundation
func check(_ k: Kind, _ x: Double, _ y: Double) {
    expect(abs(Pair(k).convert(x)-y)<1e-9,k.rawValue)
}
check(.length,12,30.48)
check(.weight,0.45359237,1)
check(.temperature,-40,-40)
check(.temperature,100,212)
check(.volume,3.785411784,1)
check(.data,1.073741824,1)
check(.speed,1.609344,1)
check(.web,24,1.5)
check(.printSize,3000,10)
for kind in Kind.allCases {
    var p = Pair(kind)
    for i in p.units.indices {
        for j in p.units.indices where i != j {
            p.a = i
            p.b = j
            var q = p
            q.a = j
            q.b = i
            expect(abs(q.convert(p.convert(17.23))-17.23)<1e-9,p.label)
        }
    }
}
expectEqual(digits(30.48),"30.48")
expectEqual(parseValue(" −3,25 "),-3.25)
expectEqual(parseValue("2e-3"),0.002)
for bad in ["","-","1.2.3","inf","nan","0xff","1e99","1e-90"] { expect(parseValue(bad) == nil,bad) }
var b = Book()
b.star()
b.reverse()
expectEqual(b.current.raw,"30.48")
expectEqual(b.pinned.raw,"12")
b.current.pair = Pair(.web)
b.current.pair.setting = 20
b.star()
expectEqual(b.current.pair.convert(30),1.5)
b.current.raw = "-"
let data = try JSONEncoder().encode(b)
let loaded = try JSONDecoder().decode(Book.self,from:data)
expect(loaded.valid && loaded == b,"round trip")
b.star()
expectEqual(b.favorites.count,1)
b.pinned.pair.b = 99
expect(!b.valid,"invalid stored unit")
expectEqual(dragValue(12,72,2),10)
expectEqual(dragValue(12,-72,2),14)
expectEqual(dragValue(12.345,0,2),12.345)
expectEqual(interval(1.8),2)
expectEqual(interval(0.024),0.05)
