import Foundation

var checks = 0
func check(_ ok:Bool,_ label:String) {
    expect(ok,label)
    checks += 1
}
let en = Locale(identifier:"en_US")
let de = Locale(identifier:"de_DE")
check(Plan().centre == "145","default centre")
check(Plan().layout.marks.isEmpty,"blank launch")
check(measure("1.500",locale:de) == 1500,"grouping")
check(measure(" 42,75 ",locale:de) == 42.75,"decimal comma")
check(measure("1,240.25",locale:en) == 1240.25,"mixed separators")
check(measure("-5") == nil,"negative")
check(measure("1e44") == nil,"exponent")
check(measure("NaN") == nil,"not finite")
check(measure(String(repeating:"9",count:500)) == nil,"huge paste")
check(measure("1000000") == 1000000 && measure("1000001") == nil,"limit")
var p = Plan.example
let l = p.layout
check(l.span == 170,"gaps only between")
check(l.marks.map(\.x) == [56,120,184],"centred row")
check(l.marks.map(\.y) == [164,161,163],"individual drops")
p.wall = "170"
check(!p.layout.over,"exact fit")
p.wall = "140"
check(p.layout.over,"overflow")
p.frames.removeLast()
check(p.layout.marks.count == 2 && !p.layout.over,"delete")
p.frames[0].drop = "55"
check(!p.layout.issue.isEmpty,"drop beyond frame")
p.frames[0].drop = "0"
check(p.layout.marks.first?.y == 172,"top hook")
p.centre = "10"
check(p.layout.marks.isEmpty,"floor collision")
p.frames[0].width = ""
let stored = try p.saved()
let restored = try Plan.read(Data(stored.utf8))
check(restored.frames.first?.width == "" && restored.frames.count == 2 && restored.centre == p.centre && restored.wall == p.wall,"draft round trip")
let legacy = try Plan.read(Data(#"{"wall":"100","gap":"0","frames":[]}"#.utf8))
check(legacy.centre == "145","earlier plan")
check((try? Plan.read(Data("bad".utf8))) == nil,"corrupt data")
var calendar = Calendar(identifier:.gregorian)
calendar.timeZone = TimeZone(secondsFromGMT:0) ?? .current
if let midnight = calendar.date(from:DateComponents(year:2024,month:3,day:1)) {
    check(calendar.component(.day,from:midnight.addingTimeInterval(-1)) == 29 && Plan.example.layout.marks.map(\.x) == l.marks.map(\.x),"no date-dependent positions")
}
check(measure("1,234.5,6",locale:en) == nil,"invalid fractional grouping")
let map = Projection(l,145,CGSize(width:548,height:210))
check(abs(map.x(l.marks[0])-map.left-56*map.scale)<0.00001,"nail x scale")
check(abs(map.floor-map.y(l.marks[0])-164*map.scale)<0.00001,"nail height scale")
check(abs(map.floor-map.mid-145*map.scale)<0.00001,"centre line")
check(!map.crowded,"normal row labels")
let six = demo(nil,"Six frames").layout
var dense = demo(nil,"Six frames")
dense.frames += dense.frames
dense.wall = "800"
check(Projection(dense.layout,145,CGSize(width:548,height:210)).crowded,"dense row selection")
check(TileRow(six.marks,170,90).shown.count == 6,"six tile frames")
check(TileRow(Array(l.marks.prefix(1)),70,38).shown.count == 1,"one tile frame")
check(TileRow([],70,38).shown.isEmpty,"no invented tile frames")
