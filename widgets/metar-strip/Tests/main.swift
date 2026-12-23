import Foundation

for width: CGFloat in [35, 150, 330, 468] {
    func paper(_ seconds: Double) -> CGFloat {
        StripFeed.offset(width: width, elapsed: seconds)
    }
    expect(paper(0) == -width, "Sheet starts fully outside the \(width) pt holder")
    expect(paper(0.22) == paper(0.27), "First printer stop at \(width) pt")
    expect(paper(0.38) == paper(0.42), "Second printer stop at \(width) pt")
    expect(paper(0.22) < -0.2 * width && paper(0.38) > -0.1 * width && paper(0.38) < -0.05 * width,
           "Two distinct advances remain visible at \(width) pt")
    let frames = (0...15).map { paper(Double($0) / 30) }
    expect(frames == frames.sorted(), "Paper travels forward through the rails at \(width) pt")
    expect(paper(0.5) == 0 && paper(10) == 0, "Feed stops after half a second at \(width) pt")
}

expect(Category.classify(499,miles:10) == .lifr, "Below 500 feet")
expect(Category.classify(500,miles:10) == .ifr, "At 500 feet")
expect(Category.classify(999,miles:6) == .ifr, "Below 1000 feet")
expect(Category.classify(1000,miles:10) == .mvfr, "At 1000 feet")
expect(Category.classify(3000,miles:7) == .mvfr, "3000 is included")
expect(Category.classify(3001,miles:5.01) == .vfr, "Above both boundaries")
expect(Category.classify(nil,miles:0.99) == .lifr, "Below 1 mile")
expect(Category.classify(nil,miles:1) == .ifr, "At 1 mile")
expect(Category.classify(nil,miles:2.99) == .ifr, "Below 3 miles")
expect(Category.classify(nil,miles:3) == .mvfr, "At 3 miles")
expect(Category.classify(nil,miles:5) == .mvfr, "At 5 miles")
expect(Category.classify(800,miles:0.5) == .lifr, "Visibility more restrictive")
expect(Category.classify(-10,miles:4) == nil, "Invalid negative base")
expect(Category.classify(Int.max,miles:.infinity) == nil, "No infinite input")
expect(Visibility.parse("1/0SM") == nil, "No divide by zero")
expect(Visibility.parse("1 1/2SM")?.miles == 1.5, "Mixed fraction")
expect(Visibility.parse("P6SM")?.label == ">6 mi", "More than")
expect(Visibility.parse("M1/4SM")?.label == "<0.25 mi", "Less than")
expect(Visibility.parse("9999")?.label == "≥6.21 mi", "Ten kilometres")
expect(Visibility.parse(String(repeating:"9",count:800)+"SM") == nil, "Oversize speed or visibility")
let us = """
[{"icaoId":"KJFK","obsTime":1709251140,"rawOb":"METAR KJFK 292359Z 09010KT 10SM FEW001 BKN030 OVC009 14/12 A2992 RMK AO2","visib":"10+","fltCat":"VFR","clouds":[{"cover":"FEW","base":100},{"cover":"BKN","base":3000},{"cover":"OVC","base":900}]}]
"""
func parseReport(_ groups:String) -> Report? {
    let json = """
    [{"icaoId":"EGLL","obsTime":1709251140,"rawOb":"METAR EGLL 292359Z \(groups)"}]
    """
    return (try? Report.parse(json,stations:["EGLL"]))?["EGLL"]
}
let r = (try? Report.parse(us,stations:["KJFK"]))?["KJFK"]
expect(r?.ceiling == 900, "Lowest broken or overcast")
expect(r?.category == .ifr, "Does not trust provider category")
expect(r?.stamp == "29 FEB  23:59Z","Leap day UTC")
expect(r?.age(Date(timeIntervalSince1970:1709251260)) == "2 min ago","March 1 midnight")
if let r {
    let firstMinute = r.observed.addingTimeInterval(60)
    let expiry = r.observed.addingTimeInterval(5400)
    let day = r.observed.addingTimeInterval(86400)
    expect(r.nextChange(after:r.observed, showsAge:false) == expiry, "Tile waits until 90 minutes")
    expect(r.nextChange(after:expiry, showsAge:false) == nil, "Old tile has no next update")
    expect(r.nextChange(after:firstMinute.addingTimeInterval(-0.1), showsAge:true) == firstMinute, "Age follows observation minutes across midnight")
    expect(r.nextChange(after:firstMinute, showsAge:true) == firstMinute.addingTimeInterval(60), "Skip the current minute boundary")
    expect(r.nextChange(after:day.addingTimeInterval(-1), showsAge:true) == day, "Last minute before whole days")
    expect(r.nextChange(after:day, showsAge:true) == day.addingTimeInterval(86400), "Day label sleeps until next day")
    expect(r.age(day) == "1 d ago", "Day label matches update schedule")
    var view = Display(phase:.ready)
    view.rack.reports[r.station] = r
    expect(!view.old(r.station,at:expiry.addingTimeInterval(-1)), "Still fresh before 90 minutes")
    expect(view.old(r.station,at:expiry), "Stale exactly at 90 minutes")
    view.phase = .offline
    expect(view.old(r.station,at:firstMinute), "Offline marks a recent cached report immediately")
    expect(!view.old("EGLL",at:expiry), "No report has no stale marker")
} else { expect(false,"Age test report must parse") }
expect(parseReport("00000KT CAVOK TEMPO 0200 VV001")?.category == .vfr,"Ignore forecast")
expect(parseReport("8000 SCT001 RMK BKN001")?.category == .mvfr,"Eight km below five miles")
expect(parseReport("1600 SKC")?.category == .lifr,"Metric before rounding")
expect(parseReport("10SM VV004")?.category == .lifr,"Vertical visibility")
expect(parseReport("10SM VV///")?.category == nil,"Indefinite missing height")
expect(parseReport("10SM BKN///")?.category == nil,"Unknown ceiling")
expect(parseReport("CLR")?.category == nil,"Missing visibility")
expect(parseReport("M1SM CLR")?.category == .lifr,"Less than boundary")
expect(parseReport("1 1/2SM BKN080")?.groups.contains("1 1/2SM") == true,"One tappable fraction")
expect(parseReport("10SM FEW003 SCT005")?.category == .vfr,"Few and scattered are not ceilings")
expect((try? Report.parse("[]",stations:["KJFK"]))?.isEmpty == true,"No observations")
expect((try? Report.parse("{",stations:[])) == nil,"Truncated response")
expect((try? Report.parse(us,stations:["EGLL"])) == nil,"No mismatched stations")
expect(Reader.meaning("23010G18KT",station:"KJFK").contains("gusting to 18 knots"),"Wind gust")
expect(Reader.meaning("M02/M05",station:"KJFK").contains("-5°C"),"Negative dew point")
expect(Reader.meaning("A3000",station:"KJFK").contains("30.00"),"Altimeter precision")
expect(Reader.meaning("SLP132",station:"KJFK",remark:true).contains("1013.2"),"Pressure remarks")
expect(Reader.meaning("T10120044",station:"KJFK",remark:true).contains("-1.2"),"Signed tenths")
expect(Reader.meaning("-RA",station:"KJFK") == "Light rain.","Light rain")
expect(Reader.meaning("BKN018",station:"KJFK").contains("1,800 ft"),"Hundreds of feet")
expect(Reader.meaning("ZZZZZZ",station:"KJFK").contains("study key"),"Unknown token")
var rack = Rack()
expect(rack.add(" kjfk\n") == nil && rack.home == "KJFK","Normalize first station")
expect(rack.add("KJFK") != nil && rack.codes.count == 1,"No duplicates")
expect(rack.add("KJ&K") != nil && rack.add("éabc") != nil && rack.add("K") != nil,"Invalid station codes")
for s in ["KSEA","EGLL","LFPG","VVTS"] { expect(rack.add(s) == nil,"Valid station \(s)") }
expect(rack.add("EDDM") != nil && rack.codes.count == 5,"Limit enforced")
rack.reports["KJFK"] = r
rack.quiz = true
rack.draft = "ED"
do {
    let restored = try Rack.read(rack.encoded())
    expect(restored.codes == rack.codes && restored.home == "KJFK" && restored.selected == "VVTS","Saved airports")
    expect(restored.quiz && restored.draft == "ED" && restored.reports["KJFK"] == r,"Saved preferences and cache")
    var legacy = try Rack.read(#"{"airports":[" kjfk ","KJFK","EGLL"],"home":"egll"}"#)
    expect(legacy.home == "EGLL" && legacy.codes.count == 2,"Earlier storage")
    legacy.removeSelected()
    expect(legacy.home == "KJFK","Remove home")
    legacy.removeSelected()
    expect(legacy.home.isEmpty && legacy.selected.isEmpty,"Last airport removed")
} catch { expect(false,"Persistence \(error)") }
expect((try? Rack.read("broken")) == nil, "Corruption must not overwrite saved data")
expect((try? Rack.read(#"{"version":2,"codes":[]}"#)) == nil, "Protect unknown schema")
