import Foundation

for (d,name) in [(0,"Steady"),(-9,"Steady"),(9,"Steady"),(10,"Rising"),(-10,"Falling"),(30,"Rising"),(-30,"Falling"),(-31,"Falling fast"),(31,"Rising fast"),(Int.min,"Falling fast")] {
    expectEqual(trend(d),name)
}
expectEqual(decimal(10123),"1012.3")
expect(Town.search(" ") == nil,"blank search")
expect(Town.search(String(repeating:"x",count:301)) == nil,"overlong")
expect(Town.search("A&B")?.contains("%26")==true,"escaped")
let places = #"{"results":[{"name":"Bay","latitude":51,"longitude":1}]}"#
let town=try JSONDecoder().decode(Town.Matches.self,from:Data(places.utf8)).results?.first
expect(town?.valid==true,"town parsed")
expect(!Town(name:"Bad",latitude:1e200,longitude:0).valid,"bad coordinates")
let hour=Date(timeIntervalSince1970:1709251200)
let times=(-48...48).map{String(1709251200+$0*3600)}.joined(separator:",")
func response(_ center:String)->Data {
    var a=Array(repeating:"1010.1",count:97)
    a[48]=center
    return Data("{\"hourly\":{\"time\":[\(times)],\"pressure_msl\":[\(a.joined(separator:","))]}}".utf8)
}
let s=try Series.parse(response("1013.1"),at:hour.addingTimeInterval(3599))
expectEqual(s.hour,hour)
expectEqual(s.delta,30)
expectEqual(s.values.count,97)
expectEqual(s.change,"+3.0")
expect(s.stale(hour.addingTimeInterval(3600)),"new hour")
expect(!s.stale(hour),"fresh")
var cal=Calendar(identifier:.gregorian)
cal.timeZone=TimeZone(secondsFromGMT:0) ?? .current
expectEqual(cal.component(.day,from:s.hour.addingTimeInterval(-10800)),29)
for bad in ["null","1e300","-400","true"]{
    expect((try? Series.parse(response(bad),at:hour))==nil,"reject invalid pressure")
}
expect((try? Series.parse(Data(#"{"hourly":{"time":[],"pressure_msl":[]}}"#.utf8),at:hour))==nil,"empty series")
var b=try JSONDecoder().decode(Book.self,from:Data("{}".utf8))
expect(b.pins.isEmpty,"older book")
b.town=town
b.series=s
b.draft="  "
b.pin(hour)
expect(b.pins.isEmpty,"no blank pin")
b.draft=String(repeating:"a",count:181)
expect(!b.canPin,"too long")
b.draft=String(repeating:"a",count:180)
expect(b.canPin,"limit")
b.draft="  Good catch "
b.pin(hour)
expectEqual(b.pins.first?.text,"Good catch")
expectEqual(b.draft,"")
b.draft="offline"
b.pin(hour.addingTimeInterval(7200))
expect(b.pins.first?.context==nil,"no stale pressure")
b.draft="unfinished"
let saved=try JSONEncoder().encode(b)
let copy=try JSONDecoder().decode(Book.self,from:saved)
expectEqual(copy.draft,b.draft)
expectEqual(copy.pins.count,2)
expectEqual(copy.pins.last?.time,hour)
expectEqual(copy.series?.reading,"1013.1")
expectEqual(copy.town,town)
expect((try? JSONDecoder().decode(Book.self,from:Data(#"{"pins":"broken"}"#.utf8)))==nil,"protect damaged journal")
expectEqual(s.expiresIn(hour),3600)
expectEqual(s.expiresIn(hour.addingTimeInterval(3599)),1)
expect(s.expiresIn(hour.addingTimeInterval(3600))==nil,"expired readings need no wakeup")
expect(s.expiresIn(hour.addingTimeInterval(-1))==nil,"future readings need no wakeup")
let shift=LiquidShift(start:hour,from:0,to:1)
expectEqual(shift.level(at:hour),0)
expect(abs(shift.level(at:hour.addingTimeInterval(0.2))-0.75)<0.00001,"ease out")
expectEqual(shift.level(at:hour.addingTimeInterval(1)),1)
expectEqual(Series(hour:hour,values:[]).level,0)
let firstWave=shift.wobble(at:hour.addingTimeInterval(0.47))
expect((2...3).contains(firstWave.bounce),"first bounce in points")
expect(firstWave.tilt>0,"meniscus tilts")
expect(shift.wobble(at:hour.addingTimeInterval(0.61)).bounce<0,"returns below target")
expect(shift.wobble(at:hour.addingTimeInterval(0.75)).bounce<firstWave.bounce,"damping")
expectEqual(shift.wobble(at:hour.addingTimeInterval(1.2)).bounce,0)
expectEqual(shift.wobble(at:hour.addingTimeInterval(0.3)).tilt,0)
expectEqual(LiquidShift(start:hour,from:1,to:0).wobble(at:hour.addingTimeInterval(0.47)).bounce,-firstWave.bounce)
expectEqual([-31,-30,-10,-9,0,9,10,30,31].map(direction),["↓↓","↓","↓","→","→","→","↑","↑","↑↑"])
