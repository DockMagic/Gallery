import Foundation

// Independent worked cases for the supplied storage chart. Each purchase
// year here lands on the use-this-year boundary in 2026.
let chart: [(String, Int, Int)] = [
    ("Onion",1,2025), ("Parsnip",1,2025), ("Sweet corn",2,2024), ("Pepper",2,2024),
    ("Bean",3,2023), ("Pea",3,2023), ("Carrot",3,2023), ("Tomato",4,2022),
    ("Brassicas",4,2022), ("Cucumber",5,2021), ("Squash",5,2021), ("Lettuce",5,2021)
]
var tin=Inventory()
for (crop,life,bought) in chart {
    let p=Packet(crop:crop,variety:"",year:bought)
    expect(tin.life(crop)==life, "\(crop) storage chart")
    expect(tin.status(p,2025) == .fresh,"\(crop) one year before boundary")
    expect(tin.status(p,2026) == .due,"\(crop) use in 2026")
    expect(tin.status(p,2027) == .test,"\(crop) test in 2027")
}
expect(Crops.standard("  SWEET   corn \n")==2, "trim paste and normalize spaces")
expect(Crops.standard("tomatoes")==4,"plural tomatoes")
expect(Crops.standard("Kale")==4,"brassica family")
expect(Crops.standard("Beans")==3,"plural beans")
expect(Crops.standard("Dill")==nil,"no invented shelf life")
expect(Crops.parseLife("  4 \n")==4,"pasted shelf life")
for invalid in ["-3","0",""," ","–","1.5","3 years","101",String(repeating:"9",count:1000)] {
    expect(Crops.parseLife(invalid)==nil,"bad storage life")
}
expect(Crops.parseLife("100")==100,"maximum life")
let utc = TimeZone(secondsFromGMT:0) ?? .current
let iso=ISO8601DateFormatter()
func fixed(_ s:String) -> Date { iso.date(from:s) ?? Date(timeIntervalSince1970:0) }
let newYear=fixed("2027-01-01T00:00:00Z")
let yesterday=newYear.addingTimeInterval(-86400)
let tomorrow=newYear.addingTimeInterval(86400)
expect(Crops.year(yesterday,zone:utc)==2026,"yesterday was Dec 31")
expect(Crops.year(newYear,zone:utc)==2027,"today at New Year")
expect(Crops.year(tomorrow,zone:utc)==2027,"tomorrow is Jan 2")
expect(Crops.year(newYear,zone:TimeZone(secondsFromGMT:-3600) ?? utc)==2026,"same instant before local midnight")
let leap=fixed("2024-02-29T23:59:59Z")
let onion=Packet(crop:"Onion",variety:"",year:2023)
expect(tin.status(onion,Crops.year(leap,zone:utc)) == .due,"leap day")
expect(tin.status(onion,Crops.year(leap.addingTimeInterval(1),zone:utc)) == .due,"month end does not advance age")
expect(tin.status(onion,Crops.year(fixed("2025-01-01T00:00:00Z"),zone:utc)) == .test,"past due becomes test")
expect(Crops.year() == Calendar(identifier:.gregorian).component(.year,from:Date()),"current local year")
expect(Crops.years(0)=="0 years" && Crops.years(1)=="1 year" && Crops.years(2)=="2 years","years grammar")
expect(Crops.packets(0)=="0 packets" && Crops.packets(1)=="1 packet" && Crops.packets(2)=="2 packets","packet grammar")
expect(tin.count(.due,2026)==0,"first run has no use-now count")
var tomato=Packet(crop:" Tomato ",variety:" Black   Krim ",year:2022,level:2,months:[12,1,3])
expect(tomato.age(2022)==0 && tomato.age(2023)==1 && tomato.age(2024)==2,"age in whole calendar years")
expect(tomato.matches("  black  ",month:1),"case insensitive variety and month")
expect(!tomato.matches("Tomato",month:2),"exclude other months")
expect(tomato.matches("2022",month:nil),"search by purchase year")
expect(!onion.matches("",month:1),"unset months excluded from filter")
expect(tomato.calendarLabel=="Jan · Mar · Dec","wrap between December and January")
expect(onion.calendarLabel=="Not set","empty months")
expect(tomato.fullness=="½ full","fullness")
var bad=tomato
for year in [Int.min,-5,0,999,2027,Int.max] {
    bad.year=year
    expect(bad.issue(2026) != nil,"invalid year")
    expect(bad.age(2026)>=0,"invalid year cannot overflow")
}
bad=tomato
bad.crop="   "
expect(bad.issue(2026) != nil,"empty crop")
bad.crop=String(repeating:"A",count:81)
expect(bad.issue(2026) != nil,"crop length")
bad=tomato
bad.variety=String(repeating:"b",count:161)
expect(bad.issue(2026) != nil,"variety length")
bad=tomato
bad.level=Int.max
expect(bad.issue(2026) != nil && bad.fullness=="Unknown","out of range fullness")
bad=tomato
bad.months=[0,13]
expect(bad.issue(2026) != nil,"invalid months")
bad.months=Set(1...12)
expect(bad.calendarLabel=="All year","all sowing months")
var d=Draft(packet:tomato,life:"",editing:false)
expect(!tin.apply(d,year:2026) && tin.packets.isEmpty,"unfinished life never committed")
d.life="4"
expect(tin.apply(d,year:2026),"add first packet")
expect(tin.packets.first?.variety=="Black Krim","cleaned saved name")
expect(tin.count(.due,2026)==1,"one due")
var other=tomato
other.id=UUID()
expect(tin.apply(Draft(packet:other,life:"4",editing:false),year:2026),"another packet of same variety")
expect(tin.count(.due,2026)==2,"count packets individually")
d.editing=true
d.life="3"
d.packet.level=0
expect(tin.apply(d,year:2026),"edit")
expect(tin.packets.count==2 && tin.count(.due,2026)==0 && tin.count(.test,2026)==2,"shared override updates both packets")
var note=Draft(packet:Packet(crop:"Dill",variety:"",year:2026),life:"",editing:false)
tin.draft=note
do {
    let stored = try tin.saved()
    let restored = try Inventory.read(stored)
    expect(restored==tin,"round trip complete inventory")
    expect(restored.draft==note && restored.life("Tomato")==3,"draft and override survive")
    expect(restored.packets.last?.level==0 && restored.packets.first?.months==[1,3,12],"restore fullness and months")
    let old = try Inventory.read(#"[{"crop":"Pea","year":2023}]"#)
    expect(old.packets.first?.year==2023 && old.count(.due,2026)==1,"migration of old packet list")
    let empty = try Inventory.read(nil)
    expect(empty.packets.isEmpty && empty.draft==nil,"first read without saved state")
} catch { expect(false,"save and restore threw an error") }
for broken in ["", "{", "null", #"{"version":9,"packets":[],"lives":{}}"#, #"[{"crop":"Pea","year":2020,"months":[13]}]"#, #"{"packets":[],"lives":{"tomato":-5}}"#] {
    expect((try? Inventory.read(broken))==nil,"failed decode is distinct from empty")
}
tin.remove(tomato.id)
expect(tin.count(.test,2026)==1 && tin.packets.first?.id==other.id,"remove only the selected packet")
expect(!tin.apply(d,year:2026),"stale edit cannot resurrect removed packet")
tin.remove(other.id)
expect(tin.packets.isEmpty && tin.count(.due,2026)==0,"delete last packet")
note.packet.variety=String(repeating:"x",count:520000)
tin.draft=note
expect((try? tin.saved())==nil,"oversized writes rejected")

var herbs=Inventory()
let herb=Packet(crop:"Dill",variety:"Bouquet",year:2024,level:1,months:[3,4])
let entry=Draft(packet:herb,life:"2",editing:false)
expect(herbs.apply(entry,year:2026),"save custom crop")
expect(!herbs.apply(entry,year:2026),"new packet may not overwrite the same identifier")
expect(herbs.count(.due,2026)==1 && herbs.life(" dill ")==2,"custom life honored")
herbs.draft=Draft(packet:herb,life:"",editing:true)
let reopened=try? Inventory.read(herbs.saved())
expect(reopened==herbs,"incomplete edit restored with original packet intact")
herbs.draft?.packet.year=Int.min
expect((try? Inventory.read(herbs.saved()))==nil,"malformed draft year refused")
herbs.remove(herb.id)
expect(herbs.draft==nil && herbs.life("Dill")==nil,"last custom packet removal clears draft and custom rule")
let repeated=Inventory(packets:[onion,onion])
expect((try? Inventory.read(repeated.saved()))==nil,"duplicate packet identifiers refused")

expect(PacketTitle.lines("Onion")==["ONION"],"short crop stays on one line")
expect(PacketTitle.lines("Sweet corn")==["SWEET CORN"],"ten-character heading stays intact")
expect(PacketTitle.lines("  Runner  bean ")==["RUNNER","BEAN"],"long crop splits between words")
expect(PacketTitle.lines("Swiss chard")==["SWISS","CHARD"],"custom crop gets its own heading")
let longName=String(repeating:"W",count:80)
expect(PacketTitle.lines(longName).joined()==longName,"entire maximum length single word survives wrapping")
expect(PacketTitle.lines("Purple sprouting broccoli").joined(separator:" ")=="PURPLE SPROUTING BROCCOLI","long multiword crop preserved")
expect(PacketTitle.lines("Chicorée frisée")==["CHICORÉE","FRISÉE"],"accented heading retains both words")
expect(PacketArtwork.key("Runner bean")=="bean","runner bean gets the flat pod")
expect(PacketArtwork.key("Swiss chard")=="chard","Swiss chard gets veined leaves")
expect(PacketArtwork.key("Purple sprouting broccoli")=="brassicas","descriptive broccoli heading gets a tight head")
expect(PacketArtwork.key("Sweet corn")=="sweet corn","compound corn name preserved")
expect(PacketArtwork.key("Red onions")=="onion","plural onion heading uses bulb")
expect(PacketArtwork.key("Butternut squash")=="butternut","butternut silhouette")
expect(Crops.standard("Runner bean")==nil,"artwork does not change storage rules for custom crops")
