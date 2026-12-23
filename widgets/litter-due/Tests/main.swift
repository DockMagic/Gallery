import Foundation
let day = farmCal.date(from:DateComponents(year:2024,month:1,day:31,hour:23)) ?? Date()
var checks=0
func check(_ x:Bool,_ message:String){
    expect(x,message)
    checks+=1
}
for (k,n) in [(Kind.goat,150),(.dog,63),(.cat,65),(.rabbit,31),(.sheep,147),(.cattle,283),(.horse,340)]{
    check(days(day,Entry(kind:k,mating:day).due)==n,k.rawValue)
}
var e=Entry(name:" Doe ",kind:.rabbit,mating:day)
check(label(e.due)=="Mar 2, 2024","leap year")
check(days(day,day.addingTimeInterval(3601))==1,"midnight")
check(e.count(e.due)=="Today","today")
check(e.count(shift(e.due,1))=="1 day late","overdue")
check(e.progress(shift(day,-1))==0 && e.progress(shift(day,100))==1,"clamp")
check(e.window=="Feb 29 – Mar 4","range")
e.estimate=shift(day,-2)
check(e.problem(day) != nil,"bad date")
e.estimate=shift(day,25)
e.remind=true
check(e.alarm.map{days(day,$0)}==18,"reminder")
var l=Ledger()
check(l.next.isEmpty,"empty")
l.draft=e
l.commit(day)
check(l.next.first?.name=="Doe","trim")
e.birth=shift(day,24)
check(e.alarm==nil,"cancel")
for bad in ["-1","3.5","",String(repeating:"9",count:200)] {
    e.young=bad
    check(e.problem(shift(day,25)) != nil,"invalid number")
}
e.young="02"
check(e.problem(day) != nil,"future birth")
l.draft=e
l.commit(shift(day,25))
check(l.next.isEmpty && l.rows.first?.young=="2","birth history")
l.draft=Entry(notes:"🌾")
let restored=try Ledger.read(l.encoded())
check(restored.rows==l.rows && restored.draft==l.draft,"round trip")
let old=String(decoding:try JSONEncoder().encode(l.rows),as:UTF8.self)
check((try? Ledger.read(old))?.rows==l.rows,"migration")
check((try? Ledger.read("{"))==nil,"bad storage")
check((try? Ledger(rows:[e,e]).encoded()).flatMap{try? Ledger.read($0)}==nil,"duplicate")
check((try? Ledger(draft:Entry(notes:String(repeating:"x",count:510000))).encoded())==nil,"storage limit")
check(Entry(name:"  ").problem(day) != nil,"blank")
var doe=Entry(name:"Ivy",kind:.rabbit,mating:day)
doe.estimate=shift(day,29)
let second=Entry(name:"June",kind:.goat,mating:day,estimate:doe.due)
let feb=BarnMonth(day,offset:1,entries:[doe,second,e])
check(feb.count==29 && feb.gap==4,"leap month board")
check(feb.marks[29]?.map(\.name)==["Ivy","June"],"shared due day")
check(feb.marks.count==1,"completed entries excluded")
check(feb.shaded==Set(24...29),"overlapping windows")
let march=BarnMonth(day,offset:2,entries:[doe])
check(march.shaded==Set(1...2) && march.marks.isEmpty,"window across month end")
check(BarnMonth(day,offset:0,entries:[]).shaded.isEmpty,"empty calendar")
check(doe.span==29,"edited rope length")
check(Rope.knots(21,150)==[7.0/21,14.0/21],"weekly knots")
check(Rope.knots(7,45).isEmpty,"one week ends at flag")
check(Rope.knots(340,50).allSatisfy{abs($0*340/7-($0*340/7).rounded())<0.0001},"grouped knots stay on week boundaries")
print("\(checks) checks passed")
