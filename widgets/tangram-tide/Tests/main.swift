import Foundation
for f in reef {
 var bad = 0
 for x in -152...152 { for y in -152...152 {
 let p = point(Double(x)+0.317,Double(y)+0.213)
 if f.parts.filter({$0.contains(p)}).count != (f.outline.contains(p) ? 1 : 0) { bad += 1 }
 }}
 print(f.name,bad,f.parts.map{Int(max($0.boundingRect.width,$0.boundingRect.height))})
 expect(bad == 0, f.name)
}
var b = Logbook()
expectEqual(reef.count,12)
expectEqual(Set(reef.map{$0.name}).count,12)
for n in reef.indices {
    b.index = n
    expectEqual(reef[n].parts.count,6)
    b.current.started = true
    for i in 0..<6 {
        b.current.turns[i] = 1
        b.drop(i,.zero)
        expect(!b.current.placed[i],"rotation")
        b.current.turns[i] = 0
        b.current.mirrored[i] = true
        b.drop(i,.zero)
        expect(!b.current.placed[i],"reflection")
        b.current.mirrored[i] = false
        b.drop(i,point(26,1))
        expect(!b.current.placed[i],"outside snap")
        b.drop(i,point(10,24))
        expect(b.current.placed[i],"snap boundary")
        expectEqual(b.current.won,i==5)
    }
    expectEqual(b.last,n)
    b.current.tick(1)
    expectEqual(b.current.seconds,0)
}
b.current = Round()
b.current.tick(1)
expectEqual(b.current.seconds,0)
b.current.started = true
b.current.seconds = 59.5
b.current.tick(1)
b.current.tick(-2)
b.current.tick(3600)
expectEqual(b.current.elapsed,"01:00")
b.hidden = true
func roundTrip(_ b:Logbook)->Logbook? {
    Logbook.decode(String(decoding:try! JSONEncoder().encode(b),as:UTF8.self))
}
let saved = roundTrip(b)!
expect(saved.hidden && saved.rounds[1].won && !saved.current.won,"resume")
expectEqual(saved.last,11)
expectEqual(saved.current.seconds,60.5)
expectEqual(saved.current.turns,b.current.turns)
expectEqual(saved.current.mirrored,b.current.mirrored)
b.index = 12
expect(roundTrip(b)==nil,"bad index")
b.index = 0
b.current.turns = []
expect(roundTrip(b)==nil,"missing piece")
expect(Logbook.decode("broken")==nil,"bad data")
