import Foundation

let town = Town(id:1,name:"Town",latitude:0,longitude:0)
let center = town.point
let fixture = """
{"time":1700000000,"states":[
 ["abc001"," TEST22 ","Spain",1700000000,1700000000,0.1,0,3048,false,100,90],
 ["abc002",null,"Germany",1699999995,1699999998,0,0.2,null,false,null,null,0,null,6096],
 ["abc003","      ","",1699999988,1699999988,0.04,0,null,false,null,null],
 ["abc004","OUT","France",1700000000,1700000000,0.2,0.2,3000,false,100,320],
 ["abc005","GROUND","Italy",1700000000,1700000000,0.15,0,0,true,30,50],
 ["abc006","STALE","Italy",1699900000,1699900000,0,0.1,1000,false,100,50],
 ["abc007","BAD","Italy",null,1700000000,0,null,null,false,0,0],
 ["abc001","TEST22","Spain",1700000000,1700000000,0.1,0,3048,false,100,90],
 ["x"],[]]}
"""
let report = try! Report.parse(Data(fixture.utf8),center:center,radius:25)
expectEqual(report.planes.count,3)
expectEqual(report.sorted(highest:false).map(\.id),["abc003","abc001","abc002"])
expectEqual(report.sorted(highest:true).map(\.id),["abc002","abc001","abc003"])
let first = report.planes[0]
expectEqual(first.altitude,"10000 ft")
expectEqual(first.velocity,"360 km/h")
expectEqual(first.label,"TEST22")
expectEqual(report.planes[1].label,"ABC002")
expectEqual(report.planes[1].altitude,"20000 ft")
expectEqual(report.planes[2].altitude,"— ft")
expect(abs(first.distance-11.1195)<0.001,"distance in km")
let east = first.projected(from:center,now:report.time+30,radius:25)
expect(abs(east.x-first.distance-3)<0.00001 && abs(east.y)<0.00001,"30 seconds east")
expect(abs(first.projected(from:center,now:report.time+180,radius:25).x-first.distance-6)<0.00001,"60 s cap")
expect(abs(first.projected(from:center,now:report.time+180,radius:14).x - 14) < 0.00001,"clamp to radar edge")
expect(center.project(Point(lat:1,lon:0)).y < 0,"north up")
let seam = Point(lat:20,lon:179.98)
expectEqual(seam.requests(radius:50).count,2)
expectEqual(Point(lat:-30,lon:-179.999).requests(radius:25).count,2)
expect(abs(seam.project(Point(lat:20,lon:-179.98)).x-4.18)<0.02,"shortest way")
expect(Point(lat:89.99,lon:10).requests(radius:50)[0].contains("lomin=-180.000000"),"polar bounds")
expectEqual(center.requests(radius:25).count,1)
expect(Town.search("  São + &  ")!.contains("%2B%20%26"),"escaped search")
expectEqual(try! Town.parse(Data("{}".utf8)).count,0)
let emptyData = Data(#"{"time":1700000000,"states":null}"#.utf8)
let empty = try! Report.parse(emptyData,center:center,radius:50)
expect(empty.planes.isEmpty,"no aircraft")
expect((try? Report.parse(Data("{}".utf8),center:center,radius:50)) == nil,"malformed response is a failure")
var book = Journal()
let now = report.time
expect(!book.due(now:now,open:true),"no requests before setup")
book.reset(town:town,radius:25)
expect(book.due(now:now,open:false),"new town")
book.lastRequest = now
expect(!book.due(now:now+30,open:true),"no double fetch")
expect(book.due(now:now+60,open:true),"minute open")
expect(!book.due(now:now+540,open:false),"nine minutes closed")
expect(book.due(now:now+600,open:false),"ten minutes closed")
book.accept(report)
book.following = first.id
book.highest = true
book.query = "Berlin"
book.accept(report)
expectEqual(book.trails[first.id]?.count,1)
for i in 1...16 {
    var planes = report.planes
    planes[0] = Aircraft(id:first.id,call:first.call,country:first.country,point:Point(lat:0,lon:0.1+Double(i)*0.001),time:now+Double(i)*60,metres:3048,speed:100,track:90,distance:12)
    book.accept(Report(time:now+Double(i)*60,planes:planes))
}
book.limit(now:now+960)
var saved = try! Journal.decode(book.encoded())
expectEqual(saved.trails[first.id]?.count,12)
expectEqual(saved.report?.planes.count,3)
expectEqual(saved.countries.count,2)
expectEqual(saved.countries["Spain"]?.first,now)
expectEqual(saved.countries["Spain"]?.last,now+960)
expectEqual(saved.following,first.id)
expectEqual(saved.town,town)
expect(saved.highest && saved.radius == 25 && saved.query == "Berlin","preferences round trip")
expect(!saved.due(now:now+4559,open:true),"rate limit survives restart")
expect(saved.due(now:now+4560,open:true),"retry after hour")
saved.accept(empty)
expect(saved.issue == nil && saved.following == nil && saved.trails.isEmpty,"empty clears track and error")
saved.reset(town:nil,radius:50)
expectEqual(saved.countries.count,2)
expectEqual(age(-1),"Just now")
expectEqual(age(60),"1 min ago")
expectEqual(age(3600),"1 hr ago")
expectEqual(age(86400),"1 d ago")
expectEqual(localDate(1709208000),"Feb 29, 2024")
expectEqual(Journal.customRadius(" 42 "),42)
expectEqual(Journal.customRadius("1"),1)
expectEqual(Journal.customRadius("150"),150)
expect(Journal.customRadius("151") == nil && Journal.customRadius("0") == nil && Journal.customRadius("") == nil,"invalid radius")
expect(Journal.customRadius("NaN") == nil && Journal.customRadius("1.2") == nil,"whole kilometres")
