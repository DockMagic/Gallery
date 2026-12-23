import Foundation

let numbers = try? Figures.parse("−3.2, +1\t 2e1;\n.25  \r\n4.")
expect(numbers == [-3.2, 1, 20, 0.25, 4], "mixed spreadsheet separators, scientific notation and Unicode minus")
expect((try? Figures.parse(", \t\n;")) == nil, "blank input")
for bad in ["1 bad 2", "NaN", "Inf", "0x1p4", "1e309", "1e-400", "3..5", "--1", "2e", "1e151", "1e-141"] {
    expect((try? Figures.parse(bad)) == nil, "reject whole entry with \(bad)")
}
expect(Stats([]) == nil, "no observations")
let one = Stats([7])
expect(one?.n == 1 && one?.mean == 7 && one?.median == 7, "one measurement")
expect(one?.sd == nil && one?.sem == nil && one?.ci == nil, "one replicate cannot estimate spread")
let five = Stats([5,4,1,3,2])
expect(five?.n == 5 && five?.mean == 3 && five?.median == 3, "unsorted odd sample")
expect(abs((five?.sd ?? 0) - sqrt(10.0/4)) < 1e-12, "sample SD uses four degrees of freedom")
expect(abs((five?.sem ?? 0) - sqrt(0.5)) < 1e-12, "standard error")
expect(abs((five?.ci ?? 0) - 1.96324316) < 1e-7, "95 percent t interval half width for 1 through 5")
expect(Stats([7,9,1,3])?.median == 5, "even median is average of middle pair")
let flat = Stats(Array(repeating: 0.1,count: 12))
expect(flat?.sd == 0 && flat?.ci == 0 && flat?.flags.isEmpty == true, "identical decimal replicates")
let boundary = Stats([-2,2,0,0,0,0,0,0,0])
expect(boundary?.sd == 1 && boundary?.flags.isEmpty == true, "exactly two SD is unflagged")
let tail = Stats([-10,0,0,0,0,0])
expect(tail?.flags == [0] && tail?.n == 6 && tail?.mean == -10.0/6, "negative outlier retained in statistics")
expect(Stats([1e150,1,-1e150])?.mean == 1.0/3, "cancellation across large magnitudes")
expect(Stats([1e150,-1e150])?.ci?.isFinite == true, "large spread and interval stay finite")
expect(Figures.number(1.50000) == "1.5" && Figures.number(-0.0) == "0", "human display precision")
expect(Figures.number(1e-10) == "1e-10" && Figures.number(1e150) == "1e150", "scientific extremes")
// NIST Engineering Statistics Handbook 1.3.6.7.2, 0.975 column.
let knownT: [(Int,Double)] = [(1,12.706),(2,4.303),(3,3.182),(4,2.776),(5,2.571),(10,2.228),(20,2.086),(30,2.042),(60,2.000),(100,1.984)]
for (df,t) in knownT { expect(abs(Figures.critical(df)-t) < 0.00051, "NIST t at df \(df)") }
// NIST 1.3.5.2 worked example for n = 195.
let margin = Figures.critical(194)*0.022789/sqrt(195.0)
expect(abs(9.261460-margin - 9.258242) < 0.000001, "NIST lower limit")
expect(abs(9.261460+margin - 9.264679) < 0.000001, "NIST upper limit")
expect(abs(Figures.critical(10000) - 1.96020124) < 1e-7, "large group t critical")
var book = Notebook()
book.draft = Draft(name: " ",raw: "2")
expect((try? book.submit()) == nil && book.groups.isEmpty, "reject unnamed groups")
for i in 1...6 {
    book.draft = Draft(name: "Set \(i)",raw: "1,2,3")
    try? book.submit()
}
expect(book.groups.count == 6 && book.groups.last?.name == "Set 6","six named groups in entry order")
book.draft = Draft(name: "Set 7",raw: "4")
expect((try? book.submit()) == nil && book.groups.count == 6, "seventh group rejected")
book.draft = Draft(name: " set 2 ",raw: "4")
do { try book.submit(); expect(false,"duplicate name") } catch { expect(error as? LabError == .duplicate,"duplicate name") }
book.draft = Draft()
if let first = book.groups.first {
    book.begin(first)
    book.draft.raw = "4 8"
    book.draft.name = "Edited"
    try? book.submit()
    expect(book.groups.first?.id == first.id && book.groups.first?.stats?.mean == 6, "edit preserves identity and recalculates")
}
if let last = book.groups.last {
    book.begin(last)
    book.deleteEdited()
    expect(book.groups.last?.name == "Set 5" && book.draft.blank,"deleting last immediately exposes previous group")
}
let export = Series.table([Group(name: "Simple",raw: "1 2 3"),Group(name: "=cmd", raw:"2")].compactMap(Series.init))
expect(export.contains("Simple\t3\t2\t2\t1\t0.57735027\t-0.48413771\t4.48413771"),"tab-separated summary and confidence bounds")
expect(export.contains("'=cmd\t1\t2\t2\t\t\t\t"),"protect spreadsheet name and omit undefined errors")
let legacy = try? Notebook.decode(#"[{"name":"First","values":[1,2,3]}]"#)
expect(legacy?.groups.first?.stats?.median == 2 && legacy?.bars == .sd,"read older array format")
expect((try? Notebook.decode("")) == nil && (try? Notebook.decode(nil))?.groups.isEmpty == true, "damaged data differs from first run")

final class TestStore {
    var text: String?
    var writes = 0
    var readFails = false
    var writeFails = false
    var storage: LabStorage {
        LabStorage(read: { if self.readFails { throw LabError.corrupt }; return self.text },
                   write: { bytes in
                       if self.writeFails { throw LabError.large }
                       self.writes += 1
                       self.text = bytes
                   })
    }
}
let disk = TestStore()
let model = Lab(storage: disk.storage)
model.change { $0.bars = .ci }
await model.flush()
expect(disk.writes == 0 && model.book.bars == .sd, "guard against writing before load")
disk.readFails = true
await model.load()
model.change { $0.bars = .sem }
await model.flush()
expect(model.state == .failed && disk.writes == 0, "no write after read failure")
disk.readFails = false
disk.text = "{broken"
await model.load()
model.change { $0.bars = .sem }
await model.flush()
expect(model.state == .failed && disk.text == "{broken" && disk.writes == 0,"no overwrite after decode failure")
disk.text = nil
await model.load()
expect(model.state == .ready && model.book.groups.isEmpty && disk.writes == 0, "fresh read is empty and performs no write")
let formatter = ISO8601DateFormatter()
let before = formatter.date(from:"2024-02-29T23:59:59Z") ?? Date.distantPast
let after = formatter.date(from:"2024-03-01T00:00:00Z") ?? Date.distantFuture
model.change(at: before) {
    $0.draft = Draft(name:"Original",raw:"1,2,3")
    try $0.submit()
    $0.bars = .ci
}
await model.flush()
let restored = Lab(storage: disk.storage)
await restored.load()
expect(restored.book == model.book && restored.series.first?.stats.mean == 2 && restored.book.savedAt == before, "save and read full group, bar mode and leap day timestamp")
restored.change(at: after) { $0.draft = Draft(name:"Next",raw:"-3\n4e") }
await restored.flush()
let again = Lab(storage: disk.storage)
await again.load()
expect(after.timeIntervalSince(before) == 1 && again.book.savedAt == after && again.book.groups == model.book.groups, "midnight at month end keeps all groups")
expect(again.book == restored.book && again.book.draft.raw == "-3\n4e","unfinished invalid draft round trip")
disk.writeFails = true
again.change { $0.bars = .sem }
await again.flush()
expect(again.unsaved && again.book.bars == .sem,"write failure keeps latest edit in memory")
disk.writeFails = false
await again.flush()
expect(!again.unsaved && (try? Notebook.decode(disk.text)) == again.book, "retry writes pending version")
let saved = again.book
again.change { $0.draft.raw = String(repeating:"7",count:300000) }
expect(again.book == saved && !again.warning.isEmpty, "storage limit protects previous draft")
let sets = [Group(name:"One",raw:"1 1 1 1 1 10"),Group(name:"Two",raw:"-1e150 1e150")].compactMap(Series.init)
let scale = PlotScale(sets,.ci)
expect(scale.span.isFinite && scale.span > 2e150,"plot domain covers large confidence bars")
if let series = sets.first {
    let col = PlotColumn(series:series,rect:CGRect(x:0,y:0,width:80,height:110),scale:PlotScale([series],.sd),mode:.sd,tiny:false)
    expect(col.dots.count == 6 && col.dots.filter(\.flagged).count == 1,"plot retains all replicates and flag")
    expect(Set(col.dots.map(\.x)).count >= 3,"equal measurements spread horizontally")
}

let falling = DotMark(x:20,y:120,flagged:false,index:4)
let firstFrame = PlotMotion(time:0)
let lastFrame = PlotMotion(time:0.66)
expect(firstFrame.position(falling,radius:4,height:220,tiny:false) == 40,"popup travels 80 points")
expect(firstFrame.position(falling,radius:3,height:90,tiny:true) == 96,"wide tile travels 24 points")
let smallDot = DotMark(x:7,y:14,flagged:false,index:0)
expect(firstFrame.position(smallDot,radius:1.2,height:18,tiny:true) == 4,"side glyph drops ten points")
expect(PlotMotion(time:0.2).position(smallDot,radius:1.2,height:18,tiny:true) == 9,"halfway through visible drop")
expect(lastFrame.position(falling,radius:4,height:220,tiny:false) == falling.y,"settles exactly at measurement")
expect(PlotMotion(time:0.36).stretch == 0 && abs(PlotMotion(time:0.51).stretch - 0.875) < 1e-9 && lastFrame.stretch == 1,"caps stretch from center to both ends over three tenths")
if let dense = Series(Group(name:"Dense",raw:String(repeating:"1 ", count:40))) {
    let col = PlotColumn(series:dense,rect:CGRect(x:0,y:0,width:90,height:160),scale:PlotScale([dense],.sd),mode:.sd,tiny:false)
    expect(col.dots.count == 40 && col.overlapping > 0,"dense overlaps are counted without dropping measurements")
}

if let tiny = Series(Group(name:"Side",raw:"10 11 12 13 14 15")) {
    let column = PlotColumn(series:tiny,rect:CGRect(x:0,y:3,width:10,height:12),scale:PlotScale([tiny],.sd),mode:.sd,tiny:true)
    expect(Set(column.dots.map(\.x)).count == 2,"side glyph staggers replicates in two tracks")
    expect(column.dots.allSatisfy { $0.x-column.radius >= 0 && $0.x+column.radius < column.center-column.width/2 },"micro plot keeps dots clear of edge and error bar")
}

let smallSideCases: [([Double], Bars, String, String)] = [
    ([10.5,12.1,13.7], .sd, "12.1", "±1.6"),
    ([5.6], .ci, "5.6", "n = 1"),
    ([7,7], .sem, "7", "±0"),
    ([1,2,3], .sem, "2", "±0.577"),
    ([0.041,0.045,0.051], .sd, "0.0457", "±0.0050"),
    ([1,2,3], .ci, "2", "±2.48"),
    ([-1e150,-5e149], .sd, "-7.5e149", "±3.54e149")
]
for (sample, mode, mean, detail) in smallSideCases {
    let display = Stats(sample).map { stats in
        let pair = Figures.readout(stats.mean, margin: stats.radius(mode))
        return SideReadout(mean: pair.mean, margin: pair.margin)
    }
    expect(display?.mean == mean && display?.detail == detail, "small side tile shows \(mean) above \(detail) for \(mode.rawValue)")
}

let roundingCases: [(Double,String)] = [
    (0.045666666667,"0.0457"), (0.005033222957,"0.00503"), (-0.005033222957,"-0.00503"),
    (0.12349,"0.123"), (0.010087,"0.0101"), (0.00012349,"0.000123"),
    (0.0001,"0.0001"), (-0.0001,"-0.0001"), (0.000012346,"1.23e-5"),
    (1.234,"1.23"), (12.138,"12.14"), (123.456,"123.46"),
    (99999.876,"99999.88"), (100000,"1e5"), (-123456,"-1.23e5")
]
for (input, wanted) in roundingCases {
    expect(Figures.number(input) == wanted, "display \(input) as \(wanted)")
}
// In thousandths the mean is 137/3, the sample variance is 76/3, and SEM is sqrt(76)/3.
let small = Series(Group(name:"Washout", raw:"0.041, 0.045, 0.051"))
expect(small != nil,"small decimals accepted")
if let series = small {
    let stats = series.stats
    expect(Figures.number(stats.mean) == "0.0457" && Figures.number(stats.median) == "0.045", "summary center")
    expect(stats.sd.map { Figures.number($0) } == "0.00503", "standalone SD retains three significant digits")
    expect(stats.sem.map { Figures.number($0) } == "0.00291", "standalone SEM retains three significant digits")
    expect(stats.ci.map { Figures.number(stats.mean-$0) } == "0.0332" &&
           stats.ci.map { Figures.number(stats.mean+$0) } == "0.0582", "small t interval endpoints")
    let axis = PlotScale([series],.sd)
    expect(axis.ticks.map { axis.label($0) } == ["0.04","0.0425","0.045","0.0475","0.05","0.0525"],"distinct fractional plot labels")
    expect(Series.table([series]).contains("Washout\t3\t0.04566667\t0.045\t0.00503322296\t0.00290593263"),"clipboard keeps extra precision in fixed notation")
}
expect(Figures.readout(0.041, margin: 0.000123).margin == "0.000123", "small margin never rounds away")
