import Foundation
expectEqual(Day(2026,12,22).short,"a.d. XI Kal. Ian.")
expectEqual(Day(2026,12,31).full,"pridie Kalendas Ianuarias")
expectEqual(Day(2026,12,31).auc,2779)
expectEqual(Day(2027,1,1).full,"Kalendis Ianuariis")
expectEqual(Day(2028,2,24).short,"a.d. bis VI Kal. Mart.")
expectEqual(Day(2028,2,25).short,"a.d. VI Kal. Mart.")
expectEqual(Day(2028,2,23).count,7)
expectEqual(Day(2028,2,26).count,5)
expectEqual(Day(2028,2,29).short,"pridie Kal. Mart.")
expectEqual(Day(1900,2,29).d,28)
expectEqual(Day(2000,2,29).d,29)
expectEqual(Day(2026,3,15).full,"Idibus Martiis")
expectEqual(Day(2026,9,5).full,"Nonis Septembribus")
expectEqual(Day(2026,4,11).full,"ante diem tertium Idus Apriles")
expectEqual(Day(2026,8,14).short,"a.d. XIX Kal. Sept.")
expectEqual(Day(Int.max,Int.max,Int.max).title,"31 December 9999")
expectEqual(Day(Int.min,0,-4).title,"1 January 1")
expectEqual(Day(2026,12,1).start,1)
for m in 1...12 {
    let n=[3,5,7,10].contains(m) ? 7:5
    expectEqual(Day(2025,m,n).anchor,"Nones")
    expectEqual(Day(2025,m,n+8).count,1)
    expectEqual(Day(2025,m,n+7).prefix,"pridie")
    for y in [2025,2028]{
        let days=(1...Day.length(y,m)).map{Day(y,m,$0)}
        expectEqual(Set(days.map{$0.short}).count,days.count)
        expect(days.allSatisfy{!$0.full.isEmpty && (1...19).contains($0.count)},"all dates render")
    }
}
var record=Record(nil)
expect(record.best==nil,"empty record")
record.finish(4)
record.finish(2)
record.finish(Int.max)
expectEqual(Record(record.saved).best,4)
expectEqual(Record("3").best,3)
expect(Record("v1:-1").best==nil && Record("garbage").best==nil,"reject invalid scores")
let questions=Question.round()
expectEqual(questions.count,5)
expect(questions.allSatisfy{Set($0.options).count==3 && $0.options.contains($0.day.short)},"quiz choices")

var localCalendar = Calendar(identifier: .gregorian)
if let midnight = localCalendar.date(from: DateComponents(year: 2027, month: 1, day: 1)) {
    expectEqual(Day.today(midnight.addingTimeInterval(-1)).short, "pridie Kal. Ian.")
    expectEqual(Day.today(midnight).short, "Kal. Ian.")
} else {
    expect(false, "Local midnight must exist")
}

expectEqual(Day(2026,12,22).glyphLines,["XI","Kal."])
expectEqual(Day(2026,12,31).glyphLines,["prid.","Kal."])
expectEqual(Day(2026,3,15).glyphLines,["Id.","Mart."])
expectEqual(Day(2028,2,24).glyphLines,["bis VI","Kal."])
expectEqual(Day(2026,3,6).glyphLines,["prid.","Non."])
expectEqual(Day(2026,3,1).landmark(1),"K")
expectEqual(Day(2026,3,1).landmark(7),"N")
expectEqual(Day(2026,3,1).landmark(15),"Id")
expectEqual(Day(2026,2,1).landmark(13),"Id")
expect(Day(2026,3,1).landmark(13)==nil,"No early Ides in March")
expectEqual(Day(2021,2,1).weeks,4)
expectEqual(Day(2026,12,1).weeks,5)
expectEqual(Day(2026,3,1).weeks,6)

let lettering = WaxCut("a.d. XI Kal. Ian.", area: CGRect(x:0,y:0,width:132,height:26),font:21)
for tick in 0..<14 {
    let tip = lettering.contact(Double(tick)/14)
    expect(lettering.path.contains(tip),"Stylus meets a stroke at writing frame \(tick)")
}
