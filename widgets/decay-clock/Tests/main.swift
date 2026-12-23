import Foundation
import CoreGraphics
var checks = 0
func verify(_ ok:Bool,_ message:String){
    expect(ok,message)
    checks += 1
}
let base = Date(timeIntervalSince1970:1709251140)
var vial = Sample(name:"Test",amount:"100",reference:base)
for (i,seconds) in [6588.0,21636,1235520,692928,166308552,949883760,180825048000].enumerated(){
    vial.isotope = presets[i]
    verify(abs(vial.half-seconds)<0.01,vial.isotope)
    verify(abs(vial.fraction(base.addingTimeInterval(seconds))-0.5)<0.000001,"half")
}
vial.isotope = "Custom"
vial.life = "1"
vial.scale = "minutes"
verify(vial.issue(base) != nil,"missing custom")
vial.custom = "X"
verify(vial.issue(base) == nil,"custom")
verify(vial.activity(base.addingTimeInterval(120)) == "25 MBq","two periods")
verify(vial.issue(base.addingTimeInterval(-1)) != nil,"future")
verify(vial.fraction(base.addingTimeInterval(-20)) == 1,"before start")
verify(percent(0.009) == "<1%" && percent(0.625) == "63%","round")
for s in ["","NaN","-2","0","infinity","1e400","1.2.3"] {verify(positive(s)==nil,s)}
verify(positive("1,5",locale:Locale(identifier:"de_DE")) == 1.5,"comma")
vial.amount = "1e308"
verify(vial.activity(base.addingTimeInterval(66000)).contains("e-"),"large activity")
vial.life = "1e307"
verify(vial.issue(base) != nil,"overflow")
vial.life = "1"
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
verify(cal.component(.day,from:base) == 29 && cal.component(.day,from:base.addingTimeInterval(60)) == 1,"leap midnight")
var shelfTest = try Shelf.read(nil)
verify(shelfTest.current == nil,"empty")
shelfTest.commit(vial)
vial.name = "Edited"
shelfTest.commit(vial)
shelfTest.draft = Sample(name:"Partial")
let restored = try Shelf.read(shelfTest.encode())
verify(restored.items == [vial] && restored.current == vial,"edit round trip")
verify(restored.draft == shelfTest.draft,"draft")
let old = try Shelf.read(String(decoding:JSONEncoder().encode([vial]),as:UTF8.self))
verify(old.current == vial,"old list")
verify((try? Shelf.read("{")) == nil,"corrupt")
verify(minute(base.addingTimeInterval(59.99)) == base,"one reading throughout the minute")
verify(minute(base.addingTimeInterval(60)) == base.addingTimeInterval(60),"rollover at midnight")
verify(minute(base.addingTimeInterval(3603)) == base.addingTimeInterval(3600),"catch up after hidden interval")
verify(PlotScale.position(43,width:446) == 0,"reference at left tick")
verify(PlotScale.position(413,width:446) == 1,"end at right tick")
verify(PlotScale.position(135.5,width:446) == 0.25,"half-life marker on four-period chart")
verify(PlotScale.elapsed(0) == "Start","origin label")
verify(PlotScale.elapsed(21636) == "+6.01 h","hour label")
verify(PlotScale.elapsed(1235520) == "+14.3 d","day label")
verify(PlotScale.elapsed(180825048000) == "+5730 yr","year label")
verify(DialInput.time("10:45",on:base,using:cal) == base.addingTimeInterval(-47640),"10:45 on leap day")
verify(DialInput.time("00:00",on:base,using:cal) == cal.startOfDay(for:base),"midnight on selected day")
verify(DialInput.time("23:59",on:base,using:cal) == base,"last minute")
for bad in ["24:00","12:60","9:00","1a:00","10.45","-1:10","10:5 ",""] {
    verify(DialInput.time(bad,on:base,using:cal) == nil,"reject invalid time "+bad)
}
verify(DialInput.year("7756") == 7756,"long projection year")
for bad in ["0000","-100","10000","abc1","20"] {
    verify(DialInput.year(bad) == nil,"reject invalid year "+bad)
}
let bounds = TraceBounds(CGSize(width:446,height:156),scaled:true)
let halfPoint = bounds.point(0.25,periods:1)
verify(PlotScale.position(halfPoint.x,width:446) == 0.25,"handle matches drag position")
verify(halfPoint.y == bounds.top+bounds.height/2,"dot lands at 50 percent")
verify(bounds.top > 23,"knob clears plot")
print(checks,"checks passed")
