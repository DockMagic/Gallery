import Foundation
let decoder=JSONDecoder()
let search=#"{"results":[{"name":"Town","latitude":57,"longitude":-2}]}"#
let matches=try decoder.decode(Matches.self,from:Data(search.utf8))
expect(matches.results?.first?.valid==true,"search result")
expect(!Place(name:"A",latitude:91,longitude:0).valid,"invalid coordinates")
expect(Place.search("  ")==nil,"blank")
expect(Place.search("A&B")?.contains("A%26B")==true,"query escaping")
expect(Place.search(String(repeating:"a",count:400))==nil,"oversize query")
expectEqual(degrees(-0.01),"0°")
expectEqual(degrees(-4.57),"−4.6°")
expectEqual(degrees(1e200),"—")
let raw=#"{"timezone":"UTC","hourly":{"time":[1738346400,1738350000,1738353600,1738357200,1738360800,1738364400,1738368000,1738371600,1738375200,1738378800,1738382400,1738386000],"temperature_2m":[2,1,0,-1,-2,-3.4,0,1,2,3,4,5]}}"#
var weather=try decoder.decode(Weather.self,from:Data(raw.utf8))
let evening=Date(timeIntervalSince1970:1738346400)
let midnight=evening.addingTimeInterval(21600)
let result=weather.nights(now:midnight,count:1)
expectEqual(result.first?.hours,3)
expectEqual(result.first?.low,-3.4)
expectEqual(result.first?.start,evening)
expect(weather.nights(now:midnight.addingTimeInterval(21600),count:1).isEmpty,"6 am rollover")
expect(weather.nights(now:evening).isEmpty,"partial week")
weather.hourly.temperature_2m[0]=nil
expect(weather.nights(now:midnight,count:1).isEmpty,"missing hour")
weather.hourly.temperature_2m[0]=1e250
expect(weather.nights(now:midnight,count:1).isEmpty,"impossible reading")
var d=Cottage()
expectEqual(d.label(midnight,"d MMM"),"1 Feb")
expectEqual(d.limit,-2)
d.draft="   "
d.add()
expect(d.chores.isEmpty,"ignore whitespace")
d.draft="  Drain tap "
d.add()
expectEqual(d.chores.first?.text,"Drain tap")
d.place=matches.results?.first
d.fetched=evening
d.nights=(0..<8).map{i in
    let date=evening.addingTimeInterval(Double(i)*86400)
    return Night(start:date,end:date.addingTimeInterval(43200),low:-2,hours:4)
}
d.chores[0].done=true
d.prepare(evening)
expect(d.chores[0].done,"exact limit")
d.nights[0].low = -3
d.prepare(evening)
expect(!d.chores[0].done,"new spell")
d.chores[0].done=true
d.nights[1].low = -4
d.prepare(evening)
expect(d.chores[0].done,"same spell extended")
d.nights[0].low=2
d.nights[1].low=2
d.nights[4].low = -5
d.prepare(evening)
expect(!d.chores[0].done,"distinct spell")
expect(d.old(midnight),"expired")
let copy=try decoder.decode(Cottage.self,from:JSONEncoder().encode(d))
expectEqual(copy.chores.first?.text,"Drain tap")
expectEqual(copy.nights.count,8)
expectEqual(copy.spell,d.spell)
let legacy=try decoder.decode(Cottage.self,from:Data(#"{"limit":-999}"#.utf8))
expectEqual(legacy.limit,-40)
expect(legacy.nights.isEmpty,"old version defaults")
print("Checks complete")
for (date,length) in [("2026-03-28T18:00:00Z",11),("2026-10-24T17:00:00Z",13)] {
    if let start=ISO8601DateFormatter().date(from:date){
        let stamps=(0..<length).map{start.timeIntervalSince1970+Double($0)*3600}
        let w=Weather(timezone:"Europe/London",hourly:Weather.Hours(time:stamps,temperature_2m:Array(repeating:-1,count:length)))
        expectEqual(w.nights(now:start,count:1).first?.hours,length)
    }
}

expectEqual(Glass.progress(-1), 0)
expectEqual(Glass.progress(1.1), 0.5)
expectEqual(Glass.progress(2.2), 1)
expectEqual(Glass.progress(300), 1)
expect(Cottage().nextChange(after: evening) == nil, "empty widget stays idle")
let expiry = evening.addingTimeInterval(10800)
expectEqual(copy.nextChange(after: evening), expiry)
expect(copy.old(expiry), "forecast marked old at deadline")
expectEqual(copy.nextChange(after: expiry), copy.nights.first?.end)
expectEqual(copy.nextChange(after: copy.nights[0].end), copy.nights[1].end)
expect(copy.nextChange(after: copy.nights[1].end) == nil, "no wakeups for unchanged cached week")

let mild = Frost(depth:1,limit:-2)
let severe = Frost(depth:10,limit:-2)
let pane = CGSize(width:330,height:120)
expectEqual(Frost(depth:0,limit:-2).reach,0)
expectEqual(mild.corners(pane).count,1)
expectEqual(severe.corners(pane).count,4)
expect(mild.reach < 0.2 && severe.reach > 0.5,"frost spreads across the pane")
expect(mild.plumes < severe.plumes && mild.opacity < severe.opacity,"denser and brighter when colder")
expect(Frost(depth:1,limit:0).opacity > mild.opacity,"warning brightens ice")
expectEqual(Frost(depth:80,limit:0).reach,severe.reach)
let scale = GardenScale(low:-4.6,limit:-40)
expect(scale.position(-40) > scale.position(-4.6),"marker below warmer column")
expect(scale.position(-40) <= 0.73 && scale.position(10) >= 0.12,"limits fit scale")
var jobs = Cottage()
jobs.draft="My own job"
expect(jobs.chores.isEmpty && jobs.suggestions.count == 3,"suggestions opt in")
jobs.suggest("Drain outside tap")
jobs.suggest("Drain outside tap")
expectEqual(jobs.chores.count,1)
expectEqual(jobs.draft,"My own job")
expectEqual(jobs.suggestions.count,2)
