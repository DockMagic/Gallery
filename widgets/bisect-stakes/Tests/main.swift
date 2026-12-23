import Foundation

expect(Hunt().range == nil,"empty input")
for bad in ["-1","2.1","3x"," ",String(Int.max),String(repeating:"9",count:120)] {
    expect(Hunt(count:bad).range == nil,"reject \(bad)")
}
expectEqual(Hunt(count:" 0 ").range?.checks,0)
expectEqual(Hunt(count:"7").range?.checks,3)
expectEqual(Hunt(count:"8").range?.checks,4)
expectEqual(Hunt(count:String(Int.max-1)).range?.checks,63)
let named = Hunt(count:"2",names:"first\r\n\r\nlast\n")
expectEqual(named.label(1),"Build 2")
expectEqual(named.label(2),"last")
expectEqual(Hunt(count:"5").label(5),"First bad")
expect(!Hunt(count:"1",names:"a\nb\nc").valid,"excess names")
var hunt = Hunt(count:"11",moves:[.good,.bad])
expectEqual(hunt.range?.next,7)
expectEqual(hunt.range?.remaining,3)
hunt.moves.append(.skip)
expectEqual(hunt.range?.next,6)
expectEqual(hunt.range?.remaining,3)
hunt.moves.removeLast()
expectEqual(hunt.range?.next,7)
hunt.moves.append(.good)
expectEqual(hunt.range?.next,8)
expect(hunt.range?.done == true,"adjacent boundary")
let retry = Hunt(count:"1",moves:[.skip])
expect(retry.range?.revisit == true,"revisit required")
expect(Hunt(count:"0",moves:[.bad]).range == nil,"no extra steps")
let book = Book(hunt:hunt,draft:named)
expectEqual(Book.read(book.encoded() ?? ""),book)
expectEqual(Book.read(#"{"count":"2","names":"","moves":["bad"]}"#)?.hunt?.range?.remaining,2)
expect(Book.read("{}") == nil,"malformed")
expect(Book.read("not json") == nil,"corrupt")
expect(Book(draft:Hunt(names:String(repeating:"a",count:450000))).encoded() == nil,"storage limit")
for n in 1...80 {
    for target in 0..<n {
        var search = Search(n)
        let budget = search.checks
        var used = 0
        while !search.done && used<=budget {
            _ = search.apply(search.next<target ? .good:.bad)
            used += 1
        }
        expect(search.next==target && used<=budget && search.done,"all boundaries")
    }
}
let calendar = Calendar(identifier:.gregorian)
let midnight = calendar.date(from:DateComponents(year:2024,month:3,day:1)) ?? Date()
let saved = book.encoded() ?? ""
for date in [midnight.addingTimeInterval(-1),midnight] {
    expectEqual(Book.read(saved)?.hunt?.range,hunt.range)
    print("Date-independent restore",date)
}
var many = Search(10001)
for _ in 0..<10000 { _ = many.apply(.skip) }
expect(many.revisit,"all tests deferred")
expect(many.apply(.good),"resolve a deferred test")
expectEqual(many.low,5001)
let large = Hunt(count:"1",names:String(repeating:"x",count:185000))
expect(Book(hunt:large,draft:large).encoded() != nil,"room to edit")

func plot(_ moves:[Verdict],_ start:Int = 0,_ count:String = "11")->Plot {
    Plot(search:Hunt(count:count,moves:moves).range,start:start,capacity:13)
}
let before = plot([.good])
let after = plot([.good,.bad])
let half = Passage(old:before,new:after,progress:0.5)
expectEqual(half.jump,1.0)
expectEqual(half.reach(true,overview:false),6.0)
expectEqual(half.reach(false,overview:false),1.5)
expectEqual(half.reach(false,overview:true),0.125)
expectEqual(half.reach(true,overview:true),0.5)
expect(half.location(overview:false) > after.position(7) && half.location(overview:false) < before.position(8),"flag passes between stakes")
let skip = Passage(old:after,new:plot([.good,.bad,.skip]),progress:0.4)
expectEqual(skip.reach(false,overview:false),3.0)
expectEqual(skip.reach(true,overview:false),6.0)
let undo = Passage(old:after,new:before,progress:0.75)
expectEqual(undo.reach(false,overview:false),0.75)
expectEqual(undo.reach(true,overview:false),6.0)
let across = Passage(old:plot([],494,"999"),new:plot([.bad],247,"999"),progress:0.5)
expectEqual(across.reach(false,overview:true),0.25)
expectEqual(across.reach(false,overview:false),0.0)
expect(abs(across.location(overview:false)-4.5/14) < 1e-12,"page hop midpoint")
expectEqual(Passage(old:before,new:after,progress:1).jump,0)
