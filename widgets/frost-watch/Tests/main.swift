import Foundation

let places = #"{"results":[{"name":"York","latitude":53.96,"longitude":-1.08,"timezone":"Europe/London"},{"name":"Bad","latitude":91,"longitude":0,"timezone":"UTC"}]}"#
let matches = (try? Town.matches(places)) ?? []
expect(matches.count==1,"Reject invalid coordinates")
expect((try? Town.matches("{}"))?.isEmpty==true,"Empty search")
let town = Town(name:"York",latitude:53.96,longitude:-1.08,timezone:"Europe/London")
let jan = Date(timeIntervalSince1970:1704067200)
expect(town.format(town.night(jan),"yyyy-MM-dd")=="2023-12-31","New Year's midnight belongs to last evening")
expect(town.night(jan.addingTimeInterval(32399)) != jan,"Before nine remains covered")
expect(town.night(jan.addingTimeInterval(32400))==jan,"Nine starts the new watch")
expect(town.format(town.night(jan,offset:60),"yyyy-MM-dd")=="2024-02-29","Leap year")
let times = (0..<192).map{String(1704067200+$0*3600)}.joined(separator:",")
var temps = Array(repeating:"5",count:192)
temps[17] = "-10"
temps[18] = "2"
temps[32] = "-2.1"
temps[33] = "-12"
temps[44] = "0"
let report = """
{"hourly_units":{"temperature_2m":"°C"},"hourly":{"time":[\(times)],"temperature_2m":[\(temps.joined(separator:","))]}}
"""
let noon = jan.addingTimeInterval(43200)
let nights = (try? town.parse(report,now:noon)) ?? []
expect(nights.map(\.low)==[-2.1,0,5,5,5,5,5],"Include dawn and exclude 5 pm and 9 am")
expect((try? town.parse(report.replacingOccurrences(of:"-2.1",with:"null"),now:noon))==nil,"Missing hour cannot give false clear")
expect((try? town.parse(report.replacingOccurrences(of:"-2.1",with:"1e300"),now:noon))==nil,"Extreme reading rejected")
expect((try? town.parse(report.replacingOccurrences(of:"°C",with:"°F"),now:noon))==nil,"Reject wrong units")
expect((try? town.parse("{}",now:noon))==nil,"Reject broken forecast")
expect(Night(day:jan,low:2).risk(2),"Inclusive frost")
expect(!Night(day:jan,low:2.1).risk(2),"Above line")
expect(!Night(day:jan,low:-2).hard,"Hard frost strict")
expect(Night(day:jan,low:-2.1).hard,"Below minus two")
expect(Night(day:jan,low:4).risk(5),"Custom line")
expect(degrees(-2.14)=="−2.1°" && degrees(-0.01)=="0°","Rounded without negative zero")
let march = Date(timeIntervalSince1970:1711800000)
expect(town.night(march,offset:2).timeIntervalSince(town.night(march,offset:1))==82800,"UK March 31 2024 is 23 hours")
var garden = Garden()
garden.choose(town)
garden.nights = nights
garden.fetched = noon
garden.draft = "   "
garden.commit()
expect(garden.plants.isEmpty,"No blank plants")
garden.draft = " Basil  "
garden.commit()
expect(garden.plants.first?.name=="Basil","Trim plant name")
garden.editing = garden.plants.first?.id
garden.draft = "Purple basil"
garden.commit()
expect(garden.plants.count==1 && garden.plants.first?.name=="Purple basil","Edit in place")
garden.plants = [Plant(name:"Courgettes",covered:jan)]
garden.alerts = true
garden.draft = "Beans"
let saved = try? garden.encoded()
let restored = try? Garden.restore(saved)
expect(saved != nil && restored==garden,"Save and restore town, cache, settings, cover and draft")
expect(garden.week(noon.addingTimeInterval(86400)).compactMap{$0}.count==6,"Old week loses elapsed night")
expect(garden.week(noon.addingTimeInterval(864000)).compactMap{$0}.isEmpty,"Expired cache cannot imply all clear")
expect((try? Garden.restore(#"{"plants":[],"line":999999}"#))?.line==20,"Older storage and upper limit")
expect((try? Garden.restore(#"{"plants":[],"line":-50}"#))?.line == -2,"Lower limit")
expect((try? Garden.restore("garbage"))==nil,"Damaged storage blocked")
expect((try? Garden.restore(#"{"plants":[],"version":42}"#))==nil,"Unknown version protected")
garden.choose(nil)
expect(garden.nights.isEmpty && garden.plants.first?.name=="Courgettes" && garden.plants.first?.covered==nil,"Changing town clears local dates only")
expect(Pane.reach(nil,2)==0,"Missing low leaves clear glass")
expect(Pane.reach(.nan,2)==0,"Invalid low cannot produce ice")
expect(Pane.reach(10,2)==0,"Warm night has no frost")
expect(Pane.reach(2.1,2)==0,"Just clear has no ice")
expect(Pane.reach(4,2)==0,"Cool clear night leaves glass clear")
expect((0.30...0.34).contains(Pane.reach(2,2)),"Inclusive risk grows about a third")
expect((0.33...0.38).contains(Pane.reach(-2,2)),"Minus two remains ordinary frost")
expect(Pane.reach(-2.1,2)>0.5,"Hard frost reaches above halfway")
expect(Pane.reach(-5,2)>Pane.reach(-3,2),"Hard frost length increases with cold")
expect(Pane.reach(-100,2)<=0.64,"Extreme frost stays beneath the roof")
expect(Pane.reach(5,5)>=0.30 && Pane.reach(5,4)<=0.06,"Custom line controls visual risk")
expect(SmallPots(covers:[]).count==0,"Empty bed has no sample pots")
expect(SmallPots(covers:[true,false,false]).covered==1,"One of three plants shows one dome")
expect(SmallPots(covers:[false,false,false,true,true,true,true]).covered==2,"Pots represent the whole list")
expect(SmallPots(covers:[true,true]).covered==2,"Both covered pots have domes")
expect(SmallPots(covers:Array(repeating:true,count:9)+[false]).covered==2,"A remaining uncovered plant stays visible")
expect(SmallPots(covers:Array(repeating:false,count:9)+[true]).covered==1,"One covered plant still shows a dome")
