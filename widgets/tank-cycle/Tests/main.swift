import Foundation
let cal=Calendar.current
let base=cal.date(from:DateComponents(year:2024,month:2,day:26,hour:12)) ?? Date()
func day(_ d:Int)->Date {cal.date(byAdding:.day,value:d,to:base) ?? base}
func row(_ d:Int,_ a:Double=0,_ n:Double=0,_ r:Double=10)->Entry {Entry(date:day(d),values:[a,n,r,7.2])}
var b=Book()
expect(b.cycle.0=="Waiting","Empty log")
b.entries=[row(0,1)]
expect(b.cycle.0=="Starting","Ammonia starts cycle")
b.entries.append(row(1,0,1))
expect(b.cycle.0=="Middle","Nitrite marks middle")
b.entries += (2...7).map{row($0)}
expect(b.cycle.1==6 && b.cycle.0=="Middle","Feb 28 to Mar 4 inclusive in leap year")
b.entries.append(row(7))
expect(b.cycle.1==6,"Duplicate day")
b.entries.append(row(8))
expect(b.cycle.0=="Cycled","March 5 is seventh day")
b.entries.append(Entry(date:day(9),values:[30]))
expect(b.cycle.0=="Cycled" && b.change?.values==[30],"Change independent")
var interrupted=b
interrupted.entries.append(row(5,0.25))
expect(interrupted.cycle.1==3,"Mixed results block the whole day")
var weekly=b
weekly.entries += [row(15),row(22),row(29)]
expect(weekly.cycle.0=="Cycled","Weekly tests preserve earned status")
weekly.entries.append(row(36,0,0,0))
expect(weekly.cycle.0=="Cycled","No nitrate after cycling preserves status")
var spike=weekly
spike.entries.append(row(43,0,0.25))
expect(spike.cycle.0=="Middle","Nitrite ends Cycled")
weekly.entries.append(row(43,0.5))
expect(weekly.cycle.0=="Middle","Ammonia ends Cycled")
weekly.entries += (44...50).map{row($0)}
expect(weekly.cycle.0=="Cycled","Can earn it again")
b.entries.removeAll{$0.date==day(8)}
b.entries.append(row(10))
expect(b.cycle.1==1,"Missed day")
b.entries.append(row(11,0,0,0))
expect(b.cycle.1==0,"Needs nitrate")
expect(Book(entries:[row(0,0,2)]+(1...9).map{row($0)}).cycle.0=="Middle","Needs ammonia history")
expect(days(base,day(4))==4 && cal.component(.day,from:day(4))==1,"Leap day crossing")
expect(days(day(1).addingTimeInterval(-43201),day(1))==1,"Midnight")
expect(number("0,25",0)==0.25,"Decimal comma")
expect(number("14",3)==14 && number("14.01",3)==nil,"pH bounds")
expect(number("0",4)==nil && number("100",4)==100 && number("101",4)==nil,"Percent bounds")
expect(number("-1",0)==nil && number("nan",0)==nil && number("1e500",2)==nil,"Bad inputs")
expect(number(String(repeating:"9",count:400),2)==nil,"Overflow")
expect(fmt(0.25)=="0.25" && fmt(20)=="20","Precision")
b.alarms=[60,-1]
b.targets=[[0,1],[],[],[6,8]]
b.draft=Draft(kind:"Change",fields:["25"])
let monday=RepeatRule(weekday:2,anchor:base)
let next=monday.upcoming(720,after:base)
expect(next==[day(7),day(14),day(21),day(28)],"Monday at noon across leap day")
let interval=RepeatRule(interval:3,anchor:base)
expect(interval.upcoming(720,after:day(4))==[day(6),day(9),day(12),day(15)],"Interval stays anchored after a restart")
expect(b.rules.allSatisfy{$0.daily},"Existing alarms default to daily")
b.schedules=[monday,interval]
let saved=try b.encode()
let loaded=try Book.read(saved)
expect(loaded==b,"Save and reopen log including settings and draft")
let old=String(decoding:try JSONEncoder().encode(b.entries),as:UTF8.self)
let migrated=try Book.read(old)
expect(migrated.entries==b.entries,"Legacy list survives migration")
expect((try? Book.read("broken"))==nil,"Corruption refused")
expect((try? Book.read(nil))==Book(),"New install")
expect((try? Book.read(Book(entries:[Entry(values:[])]).encode()))==nil,"Invalid row refused")

let graph=GraphScale([2,4,3],[base,base.addingTimeInterval(600),base.addingTimeInterval(2400)],[0,8])
expect(graph.low==0 && graph.high==8,"Targets expand both ends of the graph")
expect(graph.x(base.addingTimeInterval(600))==0.25,"10 minutes is one quarter of 40 minutes")
expect(graph.y(2)==0.75,"2 on a scale from 0 to 8")
let single=GraphScale([4],[base],[4,4])
expect(single.y(4)==0.5 && single.x(base)==0.5,"One reading and exact target stay centred")

expect(changeAge(base,base)=="today","Same-day water change")
expect(changeAge(base,day(1))=="1 day ago","Singular water change age")
expect(changeAge(base,day(4))=="4 days ago","Water change across month end")
let oneYear=GraphScale([1,2],[base,day(4)],[])
expect(oneYear.label(base)=="Feb 26" && oneYear.label(day(4))=="Mar 1","Same-year axis omits year")
let years=GraphScale([1,2],[day(309),day(310)],[])
expect(years.label(day(309))=="Dec 31, 2024" && years.label(day(310))=="Jan 1, 2025","Year boundary labels both years in full")
