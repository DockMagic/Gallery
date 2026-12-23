import Foundation
var count=0
func check(_ yes:Bool,_ what:String){
    expect(yes,what)
    count+=1
}
let response = #"{"timezone":"Europe/Zurich","daily":{"time":["2026-01-31","2026-02-01","2026-02-02"],"snowfall_sum":[8.5,12,null],"temperature_2m_max":[-2.7,1],"wind_speed_10m_max":[24.9,25,null]},"hourly":{"time":["2026-02-01T00:00"],"snow_depth":[1.24]}}"#
let geo = #"{"results":[{"id":1,"name":"Verbier","latitude":46.1,"longitude":7.23}]}"#
let decoder=JSONDecoder()
let report=try decoder.decode(Report.self,from:Data(response.utf8))
let matches=try decoder.decode(Matches.self,from:Data(geo.utf8))
guard let p=matches.results?.first,let midnight=ISO8601DateFormatter().date(from:"2026-01-31T23:00:00Z") else {fatalError("fixture")}
let days=report.days(midnight.addingTimeInterval(-1))
check(days.count==3,"before midnight")
check(days.first?.label=="Sat","weekday")
check(days.filter{$0.weekend}.count==2,"weekend")
check(report.days(midnight).first?.id=="2026-02-01","month rollover")
check(report.depth(midnight)==124,"metres to cm")
check(report.depth(midnight.addingTimeInterval(-1))==nil,"missing hour")
check(days.last?.temp==nil,"short response")
check(Day.best(days,25)?.snow==8.5,"strict limit")
check(Day.best(days,26)?.snow==12,"maximum")
check(Day.best(days,24)==nil,"all windy")
check(Day.best([],35)==nil,"empty")
check(cm(0.1)=="<1" && cm(8.5)=="9" && whole(-2.7)=="-3","rounding")
check(whole(.infinity)=="—" && whole(1e200)=="—","overflow")
var b=try decoder.decode(Book.self,from:Data(#"{"limit":-99}"#.utf8))
check(b.wind==1 && b.places.isEmpty,"older fields")
b.limit=Int.max
check(b.wind==300,"upper bound")
b.add(Place(id:0,name:" ",latitude:91,longitude:0))
check(b.selected==nil,"invalid")
b.add(p)
b.add(p)
check(b.places.count==1,"duplicate")
for i in 2...8 {b.add(Place(id:i,name:"Town",latitude:45,longitude:7))}
check(b.places.count==4 && b.selected?.id==4,"four spots")
b.reports=["1":report]
let data=try JSONEncoder().encode(b)
var copy=try decoder.decode(Book.self,from:data)
check(copy.selected?.id==4 && copy.report(p)?.depth(midnight)==124,"saved cache and pin")
copy.remove(4)
check(copy.selected?.id==1,"fallback pin")
copy.remove(1)
check(copy.report(p)==nil,"remove stale cache")
check((try? decoder.decode(Report.self,from:Data("bad".utf8)))==nil,"bad response")
check(Alps.progress(from:midnight,at:midnight)==0,"snow starts at base")
check(Alps.progress(from:midnight,at:midnight.addingTimeInterval(1))==0.5,"snow in motion")
check(Alps.progress(from:midnight,at:midnight.addingTimeInterval(3))==1,"snow stops at depth")
check(report.nextDisplayChange(after:midnight.addingTimeInterval(-1))==midnight,"wake at mountain midnight")
var cached=report
cached.fetched=midnight.addingTimeInterval(-10740)
check(cached.nextDisplayChange(after:midnight)==midnight.addingTimeInterval(60),"stale before next hour")
check(cached.nextDisplayChange(after:midnight.addingTimeInterval(60))==midnight.addingTimeInterval(3600),"resume hourly updates")
check(cached.nextDisplayChange(after:midnight.addingTimeInterval(864000))==nil,"expired forecast stays idle")
let week=["Wed","Thu","Fri","Sat","Sun","Mon","Tue"].map{Day(id:$0,label:$0,snow:$0=="Sun" ? 24 : 18,temp:-4,wind:$0=="Sun" ? 41 : 14)}
check(Day.tileDays(week).map(\.label)==["Fri","Sat","Sun"],"weekend on wide tile")
check(Day.best(week.filter{$0.weekend},35)?.label=="Sat","wind excludes snowier Sunday")
check(week[4].tooWindy(41) && !week[4].tooWindy(42),"wind warning boundary")
check(Day.tileDays(Array(week.suffix(3)+week.prefix(4))).filter{$0.weekend}.count==2,"Sunday start")
check(Day.tileDays([]).isEmpty,"no forecast")
let flakes=(0..<48).map{Alps.flake($0,0.95)}
check(flakes.allSatisfy{(2...4).contains($0.diameter)},"flake size in points")
check(flakes.contains{$0.x<0.1} && flakes.contains{$0.x>0.9},"sky coverage near end")
print("Passed",count,"checks")
