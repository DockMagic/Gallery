import Foundation

let jan = Date(timeIntervalSince1970: 1704067200) // 2024-01-01 00:00 UTC
let dec = Date(timeIntervalSince1970: 1703980800)
let feb = Date(timeIntervalSince1970: 1709164800)
let mar = Date(timeIntervalSince1970: 1709251200)
let instant = jan.addingTimeInterval(86399)
let a = Record(date:jan,type:1,urgency:.high,blood:true,pain:false)
var b = Record(date:Days.time(jan,minute:90),type:2,urgency:.low,blood:false,pain:true)
let c = Record(date:dec,type:2,urgency:.none,blood:false,pain:false)
let d = Record(date:Days.time(jan,minute:92),type:4,urgency:.none,blood:false,pain:false)
let e = Record(date:jan,type:7,urgency:.medium,blood:false,pain:true)
let sample = [a,b,c,d,e]

expect(Days.day(instant) == jan,"23:59:59 belongs to today")
expect(Days.day(instant.addingTimeInterval(1)) == jan.addingTimeInterval(86400),"midnight begins the next day")
expect(Days.label(dec,today:jan) == "Yesterday","New Year sees yesterday")
expect(Days.label(jan,today:jan) == "Today","today label")
expect(Days.label(jan.addingTimeInterval(86400),today:jan) == "Jan 2, 2024","tomorrow has an explicit date")
expect(Days.adding(1,to:dec) == jan,"year rolls forward")
expect(Days.adding(-1,to:mar) == feb,"leap day")
expect(Days.month(feb,offset:1) == mar,"leap month ends")
expect(Days.format(Days.adding(-1,to:Days.month(mar,offset:12)),"MMM d, yyyy") == "Feb 28, 2025","ordinary February")
expect(Days.format(Days.month(dec,offset:1),"MMM d, yyyy") == "Jan 1, 2024","month step across years")
expect(Days.time(jan,minute:Int.min) == jan,"earliest time clamped safely")
expect(Days.minute(Days.time(jan,minute:Int.max)) == 1439,"latest minute clamped safely")
expect(Days.format(b.date,"HH:mm") == "01:30","24 hour time")
if let east = TimeZone(secondsFromGMT:25200) {
    expect(Days.local(dec.addingTimeInterval(61200),zone:east) == jan,"local midnight in UTC+7")
}
expect(Report.entryCount(0) == "0 entries" && Report.entryCount(1) == "1 entry" && Report.entryCount(2) == "2 entries","entry units")
expect(Report.dayCount(0) == "0 days" && Report.dayCount(1) == "1 day" && Report.dayCount(2) == "2 days","day units")
// Shape checks against the NHS and Cleveland Clinic charts, in ascending order.
let descriptions = ["Hard, separate lumps","Lumpy sausage","Sausage with cracks","Smooth, soft snake","Soft blobs, clear edges","Fluffy pieces, ragged edges","Liquid, no solids"]
expect(Record.shapes.map { $0.replacingOccurrences(of:"\n",with:" ") } == descriptions,"seven Bristol shapes in chart order")
for (index,answer) in [0,0,1,1,2,2,2].enumerated() {
    var record = a
    record.type = index+1
    expect(record.group == answer && record.problem(at:jan) == nil,"type \(index+1) belongs to the requested group")
}
for invalid in [Int.min,-1,0,8,Int.max] {
    var record = a
    record.type = invalid
    expect(record.problem(at:jan) == "Choose a Bristol type.","reject an invalid or unfinished selection \(invalid)")
}
expect(a.problem(at:dec) != nil && b.problem(at:jan) != nil,"tomorrow and later today cannot be saved")
expect(a.problem(at:jan) == nil && c.problem(at:jan) == nil,"today and yesterday can be saved")
let report = Report(sample,ending:instant)
expect(report.days.count == 28 && report.range == "Dec 5, 2023 – Jan 1, 2024","28 inclusive calendar days")
expect(report.counts == [2,1,1],"Jan 1 overlaps three groups, Dec 31 only the first")
expect(report.entries[jan]?.count == 4 && report.entries[dec]?.count == 1,"all movements retained")
expect(Report([a,b],ending:jan).counts == [1,0,0],"two entries from group one still count one day")
expect(Report([],ending:jan).counts == [0,0,0],"empty report")
expect(Report(sample,ending:Days.adding(27,to:jan)).counts == [1,1,1],"inclusive left edge")
expect(Report(sample,ending:Days.adding(28,to:jan)).entries.isEmpty,"the 29th day drops out")
expect(Report(sample,ending:dec).counts == [1,0,0],"future days excluded")
expect(report.text.contains("01:30 · Type 2 · Urgency low · Blood no · Pain yes"),"copy contains exact flags and time")
expect(report.text.contains("Mon, Jan 1, 2024 · 4 entries") && report.text.contains("Types 1–2 · 2 days"),"copy dates and totals")
expect(report.text.contains("Tue, Dec 5, 2023 · 0 entries"),"empty dates explicitly marked")
var ledger = Ledger()
expect((try? ledger.changed(a,deleting:false,now:jan)) == nil,"write before load blocked")
do {
    try ledger.load(nil)
    expect(ledger.records.isEmpty && ledger.phase == .ready,"first launch empty")
    for item in sample { ledger = try ledger.changed(item,deleting:false,now:instant) }
    let saved = try Archive.write(ledger.records)
    var restarted = Ledger()
    try restarted.load(saved)
    expect(restarted.records == sample && restarted.phase == .ready,"save and reopen compares IDs, dates and every field")
    var changed = b
    changed.date = dec
    changed.type = 5
    restarted = try restarted.changed(changed,deleting:false,now:instant)
    expect(restarted.records.count == 5 && restarted.records[1] == changed,"edit preserves identity")
    restarted = try restarted.changed(changed,deleting:true,now:instant)
    expect(restarted.records == [a,c,d,e],"delete exactly the edited entry")
    let next = try Archive.write(restarted.records)
    try restarted.load(next)
    expect(restarted.records == [a,c,d,e],"deletion persists")
    let legacy = try JSONEncoder().encode(sample)
    try restarted.load(legacy)
    expect(restarted.records == sample,"read earlier array storage")
    let duplicates = try JSONEncoder().encode([a,a])
    expect((try? Archive.read(duplicates)) == nil,"duplicate identities rejected")
    var bad = a
    bad.type = 999
    expect((try? Archive.write([bad])) == nil,"invalid saved type blocked")
    let corrupt = try JSONEncoder().encode([bad])
    expect((try? Archive.read(corrupt)) == nil,"invalid type in old data rejected")
} catch { expect(false,"valid storage transactions succeed") }
for raw in ["", "  ", "{", "{\"version\":3,\"entries\":[]}", "[{\"type\":1}]"] {
    try? ledger.load(Data(raw.utf8))
    expect(ledger.phase == .failed && (try? ledger.changed(a,deleting:false,now:jan)) == nil,"unreadable data is never overwritten")
}
for n in [0,1,2,3,4,5,16,500,Int.max] {
    let dots = DotPlan(count:n,size:CGSize(width:21,height:23))
    expect(dots.points.count + dots.extra == n && dots.points.count <= 4,"no silent loss in tiny tray for \(n)")
}
for size in [CGSize(width:30,height:32),CGSize(width:35,height:23),CGSize(width:53,height:54),CGSize(width:117,height:120),CGSize(width:95,height:75)] {
    let side = min(size.width,size.height)
    let pad = max(2.6,side*0.10) + max(1.6,side*0.047)
    let inner = CGSize(width:size.width-2*pad,height:size.height-2*pad)
    for number in [1,2,3,5,20,500] {
        let plan = DotPlan(count:number,size:inner)
        let pt = plan.points.last ?? .zero
        let start = plan.originOffset(for:pt,size:inner)
        let length = hypot(start.width,start.height)
        expect(length >= 12 && length <= 36.01, "tile travel for \(number) in \(size) is 12–36 pt")
        expect(plan.points.allSatisfy { p in p.x >= plan.diameter/2 && p.x+plan.diameter/2 <= inner.width && p.y >= plan.diameter*0.40 && p.y+plan.diameter*0.40 <= inner.height }, "stones fit in \(size) for \(number)")
    }
}

// March 1 is the current day. Browse an older report that spans New Year.
var window = ReportWindow()
expect(window.end(today:mar) == mar && window.selected(today:mar) == mar,"start on today's report")
window.pick(instant,today:mar)
let oldReport = Report(sample,ending:window.end(today:mar))
expect(oldReport.range == "Dec 5, 2023 – Jan 1, 2024","picker opens 28 days ending on the older date")
let oldCopy = oldReport.text
for strip in oldReport.days {
    window.select(strip,today:mar)
    let browsing = Report(sample,ending:window.end(today:mar))
    expect(window.selected(today:mar) == strip,"each older strip can be selected")
    expect(browsing.days == oldReport.days && browsing.counts == [2,1,1] && browsing.text == oldCopy,"strip keeps dates, counts and copied report unchanged")
}
window.select(dec,today:mar)
window.pick(dec.addingTimeInterval(3600),today:mar)
expect(window.end(today:mar) == jan && window.selected(today:mar) == dec,"time-only adjustment keeps the historical window")
window.select(feb,today:mar)
expect(window.selected(today:mar) == dec && window.end(today:mar) == jan,"a strip outside the report is ignored")
window.showToday()
expect(window.selected(today:mar) == mar && window.end(today:mar) == mar,"Today resets both selection and report")
window.pick(Days.adding(-27,to:mar),today:mar)
expect(window.end(today:mar) == mar,"the earliest visible day stays in the current window")
window.pick(Days.adding(-28,to:mar),today:mar)
expect(window.end(today:mar) == Days.adding(-28,to:mar),"the day before the current window opens history")
window.pick(feb,today:mar)
expect(window.end(today:mar) == mar && window.selected(today:mar) == feb,"picker returns to current window for recent dates")
window.pick(jan,today:mar)
window.showToday()
let tomorrow = mar.addingTimeInterval(86400)
expect(window.selected(today:tomorrow) == tomorrow && window.end(today:tomorrow) == tomorrow,"day rollover releases the old selection and anchor")
for drop in StoneDrop.allCases {
    let touchdown: Double = drop == .tile ? 0.4 : 0.5
    expect(drop.pose(at:0).lift == 1 && drop.pose(at:touchdown/2).lift == 0.5,"full drop starts above the stationary contact point")
    expect(drop.pose(at:touchdown - 0.05).rock == 0,"rock waits for touchdown")
    for (index,degrees) in [0.0,12,-8,4,0].enumerated() {
        let time = touchdown + 0.1125 * Double(index)
        let pose = drop.pose(at:time)
        expect(pose.lift == 0 && abs(pose.rock - degrees) < 0.0001,"contact stays fixed at rock angle \(degrees)")
        expect(drop.isRecent(time),"a redraw cannot retire the stone during settling")
    }
    expect(abs(drop.total - touchdown - 0.45) < 0.0001,"rock lasts 0.45 seconds")
    expect(drop.pose(at:drop.total+1).rock == 0 && !drop.isRecent(drop.total+1),"stone stops and cannot replay on a later refresh")
}
