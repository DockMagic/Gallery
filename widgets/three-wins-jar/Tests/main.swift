import Foundation
var b = Book()
expect(b.draw(except:nil) == nil,"empty draw")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0)!
let start = cal.date(from:DateComponents(year:2024,month:3,day:1))!
b.draft = "   \n"
b.add(start)
expect(b.wins.isEmpty,"reject blanks")
b.draft = "  Hello ⭐️\nthere  "
b.add(start.addingTimeInterval(-1))
expectEqual(b.wins.first?.note,"Hello ⭐️\nthere")
expectEqual(b.draw(except:0),0)
expectEqual(b.month(start,calendar:cal),0)
cal.timeZone = TimeZone(secondsFromGMT:25200)!
expectEqual(b.month(start,calendar:cal),1)
for i in 2...41 {
    b.draft = "Star \(i)"
    b.add(start)
    expectEqual(b.level,i%20)
    expectEqual(b.shelf,i/20)
    expectEqual(b.draft,"")
}
expectEqual(b.month(start,calendar:cal),41)
for i in b.wins.indices {
    let pick = b.draw(except:i)!
    expect(pick != i && b.wins.indices.contains(pick),"valid new memory")
}
b.draft = "Draft 🌿"
let restored = try! Book.read(b.encoded())
expectEqual(restored,b)
let empty = try! Book.read(nil)
expectEqual(empty,Book())
expect((try? Book.read("{bad")) == nil,"reject corrupt save")
for i in 0..<20 {
    let p = Glass.slot(i)
    expect(p.x >= 17 && p.x <= 83 && p.y >= 34 && p.y <= 110,"star in glass")
    if i >= 4 { expectEqual(Glass.slot(7-i%4+(i/4-2)*4).y > p.y,true) }
}
