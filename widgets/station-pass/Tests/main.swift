import Foundation

// Trimmed responses from api.wheretheiss.at/v1/satellites/25544/positions.
// Use the last requested timestamp as the clock for each response.
let positions = """
[
    {
        "name":"iss", "id":25544, "latitude":8.8850846494219, "longitude":120.27459860364,
        "altitude":420.62847372236, "velocity":27571.527305655, "visibility":"eclipsed",
        "timestamp":1797955860, "units":"kilometers"
    },
    {
        "name":"iss", "id":25544, "latitude":14.908956557803, "longitude":124.79611349352,
        "altitude":420.23584949176, "velocity":27575.11761818, "visibility":"eclipsed",
        "timestamp":1797955980, "units":"kilometers"
    }
]
"""
let daylight = """
[
    {
        "name":"iss", "id":25544, "latitude":-37.476003220783, "longitude":80.145775298115,
        "altitude":432.9164171608, "velocity":27538.02616232, "visibility":"daylight",
        "timestamp":1797954900, "units":"kilometers"
    }
]
"""
// Trimmed /v1/coordinates responses for the last position and a point on land.
let ocean = #"{"latitude":"14.90896","longitude":"124.79611","country_code":"??"}"#
let country = #"{"latitude":"37.77493","longitude":"-122.41942","country_code":"US"}"#

let now = 1797955980
let response = Data(positions.utf8)
let parsed = Track.parse(response, at: now)
expect(parsed != nil,"parse two consecutive station positions")
expectEqual(Track.parse(Data(daylight.utf8),at:1797954900)?.latest.light,"Sunlight")
if var t=parsed {
    expectEqual(t.fixes.count,2)
    expectEqual(t.fixes.first?.timestamp,now-120)
    expectEqual(t.latest.timestamp,now)
    expectEqual(t.latest.light,"Shadow")
    expectEqual(Int(t.latest.velocity.rounded()),27575)
    expectEqual(Int(t.latest.altitude.rounded()),420)
    expectEqual(t.coordinateURL,"https://api.wheretheiss.at/v1/coordinates/14.90896,124.79611")
    expectEqual(t.ageLabel(now+37),"37s ago")
    expectEqual(t.ageLabel(now+60),"1m ago")
    expectEqual(t.ageLabel(now+3600),"1h ago")
    expectEqual(t.ageLabel(now+86400),"1d ago")
    expect(t.isOld(now-11),"future timestamp")
    expect(!t.isOld(now+180),"background reading fresh")
    expect(t.isOld(now+241),"outdated")
    t.code=Track.country(Data(ocean.utf8))
    expectEqual(t.title,"Pacific Ocean")
    t.code=Track.country(Data(country.utf8))
    expectEqual(t.place,"United States")
    expectEqual(t.short,"US")
    let record=Saved(track:t,home:City(name:"London, GB",point:PointLL(51.5,0)),draft:"Par",editing:true)
    let saved=Saved.read(record.json ?? "")
    expectEqual(saved.track?.latest.timestamp,now)
    expectEqual(saved.home,record.home)
    expect(saved.editing && saved.draft == "Par","draft persists")
    t.fixes.reverse()
    expect(!t.valid,"out of order")
}
expectEqual(Track.country(Data(ocean.utf8)),"??")
expectEqual(Track.country(Data(country.utf8)),"US")
for invalid in ["", "{}", #"{"country_code":"US""#] {
    expectEqual(Track.country(Data(invalid.utf8)),nil)
}
expect(Track.url(1080).hasSuffix("timestamps=0,120,240,360,480,600,720,840,960,1080"),"18 minute window")
expect(Track.parse(Data("".utf8),at:now)==nil,"empty body")
expect(Track.parse(Data("[]".utf8),at:now)==nil,"empty position list")
expect(Track.parse(Data(positions.dropLast().utf8),at:now)==nil,"truncated JSON")
expect(Track.parse(response,at:now+5) != nil,"timestamp at tolerance limit")
expect(Track.parse(response,at:now+6)==nil,"stale response")
expect(Track.parse(response,at:now-6)==nil,"future response")
let miles = positions.replacingOccurrences(of:"kilometers",with:"miles")
let missingUnits = positions.replacingOccurrences(of:#", "units":"kilometers""#,with:"")
expect(Track.parse(Data(miles.utf8),at:now)==nil,"wrong units")
expect(Track.parse(Data(missingUnits.utf8),at:now)==nil,"missing units")
expect(Saved.read("{").home == nil,"corrupt storage")
let broken=Saved(track:Track(fixes:[]),home:City(name:"bad",point:PointLL(91,0)),draft:String(repeating:"a",count:500))
let restored=Saved.read(broken.json ?? "")
expect(restored.home==nil && restored.track==nil && restored.draft.count==80,"invalid cached data")
let origin=PointLL(0,0)
expectEqual(origin.distance(origin),0.0)
expect(abs(origin.distance(PointLL(0,180))-20015)<1,"antipodes")
expect(abs(PointLL(0,179).distance(PointLL(0,-179))-222.39)<0.1,"dateline")
expect(PointLL(90,25).distance(PointLL(90,150))<0.001,"north pole")
expectEqual(PointLL(-37,80).ocean,"Indian")
expectEqual(PointLL(35,-47).ocean,"Atlantic")
expectEqual(PointLL(-30,-125).ocean,"Pacific")
expectEqual(PointLL(0,179).moved(dx:-20,dy:900,radius:70),PointLL(89,-161))
let projection=Lens(origin,CGSize(width:380,height:260))
expectEqual(projection.project(Vector(origin)),projection.center)
expect(projection.project(Vector(PointLL(0,180))) == nil,"hide back of sphere")
expect(Monitor.due(last:nil,now:now,open:false),"first load")
expect(!Monitor.due(last:now,now:now+10,open:true),"no early open poll")
expect(Monitor.due(last:now,now:now+30,open:true),"popup refresh")
expect(!Monitor.due(last:now,now:now+150,open:false),"background throttle")
expect(Monitor.due(last:now,now:now+180,open:false),"background refresh")
expect(Monitor.due(last:now,now:now-60,open:false),"clock moved backward")
let near=Display(Monitor.shared,true,nil,"Close pass",now)
expect(near.near,"celebrate near home")
expect(!Display(Monitor.shared,true,nil,nil,now).near,"no false celebration")
expect(Display(Monitor.shared,true,nil,"Last reading",now).old,"offline status")
expectEqual(City.search("21.03,105.85").first?.point,PointLL(21.03,105.85))
expect(City.search("100, 200").isEmpty,"invalid coordinates")
expect(City.search("NaN, 0").isEmpty,"NaN")
expect(City.search(" ").isEmpty,"blank query")

// Release velocities are points per second. Use a fixed clock for gesture playback.
func flick(_ vx:Double, _ vy:Double, reduced:Bool=false, start:PointLL=PointLL(0,0)) -> GlobeRotation {
    var rotation = GlobeRotation()
    rotation.drag(from:start, by:.zero, radius:140, at:9)
    rotation.drag(from:start, by:CGSize(width:20,height:10), radius:140, at:9.8)
    rotation.release(velocity:CGSize(width:vx,height:vy),radius:140,at:10,reduceMotion:reduced)
    return rotation
}
var moving = flick(200,80)
expectEqual(moving.manual,PointLL(5,-10))
expect(moving.coast != nil,"flick starts coast")
if let coast=moving.coast {
    expectEqual(coast.position(at:10),moving.manual)
    expectEqual(coast.end,11.5)
    let stop=coast.position(at:11.5)
    expectEqual(stop,PointLL(25,-60))
    expectEqual(coast.position(at:30),stop)
    let points=(0...3).map {coast.position(at:10+Double($0)*0.5)}
    let steps=zip(points,points.dropFirst()).map { abs($0.lon-$1.lon) }
    expect(steps[0]>steps[1] && steps[1]>steps[2] && steps[2]>0,"speed decreases until rest")
    var settled=moving
    settled.stop(at:coast.end)
    expect(settled.coast==nil && settled.manual==stop,"detach animation at rest")
    let caught=coast.position(at:10.4)
    moving.drag(from:origin,by:.zero,radius:140,at:10.4)
    expect(moving.coast==nil && moving.manual==caught,"touch stops without snapping back")
    moving.drag(from:origin,by:CGSize(width:-10,height:0),radius:140,at:10.5)
    expectEqual(moving.manual,caught.moved(dx:-10,dy:0,radius:140))
    moving.release(velocity:.zero,radius:140,at:10.6,reduceMotion:false)
    expect(moving.coast==nil,"stationary release stays stopped")
    var reduced=flick(200,80)
    reduced.stop(at:10.4)
    expect(reduced.coast==nil && reduced.manual==caught,"Reduce Motion during coast")
}
let direct=flick(200,80,reduced:true)
expect(direct.coast==nil && direct.manual==PointLL(5,-10),"Reduce Motion preserves direct drag only")
expect(flick(30,20).coast==nil,"slow release")
expect(flick(.infinity,0).coast==nil,"ignore invalid velocity")
expectEqual(flick(9000,0).coast?.position(at:11.5),PointLL(5,-132.5))
expectEqual(flick(200,0,start:PointLL(0,-160)).coast?.position(at:11.5),PointLL(5,140))
expectEqual(flick(0,400,start:PointLL(80,0)).coast?.position(at:11.5),PointLL(89,-10))
var following=GlobeRotation()
following.drag(from:origin,by:.zero,radius:140,at:0)
following.release(velocity:.zero,radius:140,at:1,reduceMotion:false)
expect(following.manual==nil && following.coast==nil,"a tap while following keeps tracking")
var recentered=flick(200,80)
recentered=GlobeRotation()
expect(recentered.coast==nil && recentered.manual==nil,"Recenter clears manual rotation and coast")
