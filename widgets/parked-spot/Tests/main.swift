import Foundation
let t = Date(timeIntervalSince1970:1706745300)
var m = try Meter.read(nil)
expect(!m.active && m.recent == nil,"empty")
m.add(30,at:t)
expect(!m.active,"no bay")
m.place.bay = "West 12"
m.add(Int.max,at:t)
expect(!m.active,"overflow")
m.add(-1,at:t)
expect(!m.active,"negative")
m.add(30,at:t)
expect(m.left(t)==30,"duration")
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
expect(cal.component(.month,from:t)==1 && cal.component(.month,from:m.end ?? t)==2,"midnight January to February")
expect(m.alert(t)==t.addingTimeInterval(1200),"alert")
m.alerts = false
expect(m.alert(t)==nil,"opt out")
expect(!m.urgent(t.addingTimeInterval(1200)) && m.urgent(t.addingTimeInterval(1201)),"urgent threshold")
expect(m.left(t.addingTimeInterval(1799))==1,"last second")
expect(m.label(t.addingTimeInterval(1800))=="Expired","expiry")
m.add(15,at:t)
expect(m.left(t)==45,"extend")
m.add(15,at:t.addingTimeInterval(3000))
expect(m.left(t.addingTimeInterval(3000))==15 && m.paid==60,"restart expired")
m.place.price = "3,25"
expect(m.cost=="3.25","decimal")
let saved = try Meter.read(m.encode())
expect(saved.place == m.place && saved.end == m.end && !saved.enabled,"roundtrip")
for value in ["NaN","-1","2.111","1e3",String(repeating:"9",count:500)] {
    m.place.price = value
    expect(m.rate==nil,"bad rate")
}
m.clear()
expect(!m.active && m.recent?.first?.bay=="West 12","reuse")
let old = try Meter.read(#"{"place":{"level":"2","bay":"42"}}"#)
expect(old.duration==60 && old.enabled,"older format")
expect((try? Meter.read("broken"))==nil,"corruption")
expect((try? Meter.read(#"{"place":{"level":"A","bay":"1"},"minutes":0}"#))==nil,"invalid saved duration")

var meterClock = Meter()
expect(meterClock.nextChange(after:t,animate:true)==nil,"empty stays idle")
meterClock.end = t.addingTimeInterval(660)
func next(_ seconds:Double, _ motion:Bool = true) -> Date? {
    meterClock.nextChange(after:t.addingTimeInterval(seconds),animate:motion)
}
expect(next(15)==t.addingTimeInterval(60),"aligned to paid minute")
expect(next(60)==t.addingTimeInterval(60.05),"urgent just under ten")
expect(next(60.05)==t.addingTimeInterval(120),"resume minute updates")
expect(next(659,false)==meterClock.end,"expiry with reduced motion")
expect(next(660,false)==nil,"no animation with reduced motion")
expect(next(660)==t.addingTimeInterval(660.38),"stop after flag rises")
expect(next(661)==nil,"expired stays idle")
expect(abs(meterClock.flagProgress(at:t.addingTimeInterval(660.19))-0.5)<0.001,"flag halfway")
expect(meterClock.flagProgress(at:t.addingTimeInterval(700))==1,"no replay")
for i in 1...14 {
    m.place.bay = String(i)
    m.add(10,at:t)
    m.clear()
}
expect(m.recent?.count==12 && m.recent?.first?.bay=="14","most recent first")
expect(meterClock.flagAngle(at:t.addingTimeInterval(660)) > 90,"flag begins below hinge")
expect(meterClock.flagAngle(at:t.addingTimeInterval(660.28)) < 0,"overshoot")
expect(meterClock.flagAngle(at:t.addingTimeInterval(661)) == 0,"flag settles upright")
var ticket = Meter()
ticket.end = t.addingTimeInterval(600)
expect(ticket.expiryText(at:t,calendar:cal) == "until Feb 1, 12:05 AM","tomorrow shows date")
expect(ticket.expiryText(at:t.addingTimeInterval(301),calendar:cal) == "until 12:05 AM","today omits date")
ticket.end = t.addingTimeInterval(622)
expect(ticket.nextChange(after:t.addingTimeInterval(290),animate:false,calendar:cal)==t.addingTimeInterval(300),"drop date exactly at midnight")
expect(Meter().sameDisplay(t,t.addingTimeInterval(86400)), "idle ticket ignores time")
expect(meterClock.sameDisplay(t,t.addingTimeInterval(59)), "same minute skips drawing")
expect(!meterClock.sameDisplay(t,t.addingTimeInterval(60)), "minute changes redraw")
expect(!meterClock.sameDisplay(t.addingTimeInterval(60),t.addingTimeInterval(61)), "urgent color changes even when label stays at ten")
expect(!meterClock.sameDisplay(t.addingTimeInterval(660),t.addingTimeInterval(661)), "remove animation when raised")
expect(meterClock.sameDisplay(t.addingTimeInterval(661),t.addingTimeInterval(670)), "settled flag stays idle")
expect(!ticket.sameDisplay(t.addingTimeInterval(299),t.addingTimeInterval(301),calendar:cal), "refresh date at midnight")

var parked = Meter(place:Place(level:"B",bay:"42",price:"3.50"),recent:[Place(level:"C",bay:"7")])
parked.add(60,at:t)
parked.add(15,at:t)
let original = parked
var draft = parked.place
draft.level = "B2"
draft.bay = "West 24"
expect(parked.place == original.place,"discarding a draft leaves the saved location untouched")
for bad in [Place(level:" ",bay:"12"), Place(level:"A",bay:"\n"), Place(bay:String(repeating:"x",count:2049))] {
    parked.correctLocation(bad)
    expect(parked.place == original.place,"invalid correction cannot partially replace location")
}
draft.price = nil
parked.correctLocation(draft)
let corrected = try Meter.read(parked.encode())
expect(corrected.place.level == "B2" && corrected.place.bay == "West 24","correction persists")
expect(corrected.end == original.end && corrected.paid == 75 && corrected.left(t.addingTimeInterval(600)) == 65,"editing after extension preserves elapsed time across midnight")
expect(corrected.alert(t) == original.alert(t) && corrected.cost == original.cost && corrected.place.price == "3.50","price and reminder unchanged")
expect(corrected.recent == original.recent,"editing does not archive the typo")
parked.correctLocation(Place(level:"B2",bay:"25"))
expect(parked.label(t.addingTimeInterval(5000)) == "Expired","correction does not restart expired meter")
parked.clear()
expect(parked.recent?.first?.bay == "25","found it remembers corrected bay")
parked.correctLocation(draft)
expect(!parked.active && parked.place == Place(),"stale edit ignored after clear")
