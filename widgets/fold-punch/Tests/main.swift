import Foundation
var count=0
func check(_ valid:Bool,_ name:String){
    expect(valid,name)
    if !valid {print("FAIL",name)}
    else {count+=1}
}
do {
    var r=try Record.decode(nil)
    check(!r.started && r.days.isEmpty,"empty")
    check(!r.submit(.now),"no sheet")
    r.start(0)
    check(!r.submit(.now),"empty guess")
    r.toggle(-1);r.toggle(Int.max)
    check(r.marks.isEmpty,"invalid positions")
    r.toggle(1);r.toggle(1)
    check(r.marks.isEmpty,"unmark")
    check(r.puzzle.answer==[0,3,12,15],"corners")
    for level in 0...9 {
        for seed in [Int.min,Int.max]+Array(0..<20){
            let p=Puzzle(level,seed)
            check(p.answer.count==1<<p.folds.count,"distinct reflections")
            for i in p.answer {
                var q=p.point(i)
                for fold in p.folds where fold.side(q)<0 {q=fold.flip(q)}
                check(i>=0 && i<p.n*p.n && q==p.point(p.punch),"forward match")
            }
        }
    }
    let date=Date(timeIntervalSince1970:1709251199)
    for i in 0..<10 {
        r.start(i)
        if i==3 {r.toggle(0)} else {r.marks=r.puzzle.answer}
        check(r.submit(date),"submit")
        check(!r.submit(date),"no duplicate")
        check(r.index==i,"round position")
    }
    check(r.days.count==1 && r.accuracy=="90%" && r.roundWins==9,"score")
    let restored=try Record.decode(r.encode())
    check(restored.marks==r.marks && restored.days==r.days && restored.index==9,"round trip")
    r.start(3)
    check(r.roundWins==0 && r.index==0 && r.total==10,"new round")
    var utc=Calendar(identifier:.gregorian)
    utc.timeZone=TimeZone(secondsFromGMT:0) ?? .current
    check(Record.day(date,utc) != Record.day(date.addingTimeInterval(1),utc),"leap month midnight")
    let old=try Record.decode(#"{"total":3,"wins":2}"#)
    check(old.accuracy=="67%" && old.days.isEmpty,"legacy")
    for bad in ["oops","{}",#"{"total":1,"wins":2}"#,#"{"total":-1,"wins":0}"#] {
        check((try? Record.decode(bad))==nil,"reject malformed")
    }
    var large=Record(total:Int.max,wins:Int.max,marks:[1],started:true)
    check(large.accuracy=="100%" && !large.submit(date),"overflow")
} catch {expect(false,"Unexpected error")}
for level in 0..<10 {
    let paper=Puzzle(level,3)
    let last=paper.folds.count
    var depth=paper.nextDepth(0,opening:true)
    expect(depth==last,"Replay begins at punch")
    for step in 1...last {
        depth=paper.nextDepth(depth,opening:true)
        expect(depth==last-step,"One crease opens")
        let before=paper.holes(depth+1)
        let after=paper.holes(depth)
        for i in before.indices {
            expect(paper.origin(i+before.count)==step,"New holes carry step number")
            expect(after[i+before.count]==paper.folds[depth].flip(before[i]),"Correct mirror")
        }
        expect(!paper.segments(depth).isEmpty,"Crease has visible segments")
        expect(paper.nextDepth(step-1,opening:false)==step,"Forward stepping")
    }
    expect(paper.origin(0)==0,"Original punch")
}
