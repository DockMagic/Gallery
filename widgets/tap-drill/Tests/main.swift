import Foundation

var checks = 0
func check(_ result: Bool, _ detail: String) {
    expect(result, detail)
    checks += 1
}
let expected = [
    "M3 0.5 2.5 3.2 3.4", "M4 0.7 3.3 4.3 4.5", "M5 0.8 4.2 5.3 5.5",
    "M6 1 5.0 6.4 6.6", "M8 1.25 6.8 8.4 9", "M10 1.5 8.5 10.5 11",
    "M12 1.75 10.2 13 13.5"
]
check(Screw.chart.count == expected.count,"seven sizes")
var saved = [String:String]()
for (row,line) in zip(Screw.chart,expected) {
    check([row.size,row.pitch,row.drill,row.close,row.medium].joined(separator:" ") == line,line)
    saved["choice"] = row.stored
    check(Face.restore(saved["choice"]) == .chosen(row),"round trip")
    check(Screw.read(String(row.size.dropFirst())) == row,"legacy diameter")
}
check(Screw.read(" m6\n")?.drill == "5.0","normalized size")
check(Screw.read("M3",from:[]) == nil,"empty chart")
check(Face.restore(nil) == .empty && Face.restore("") == .empty,"first run")
for bad in ["M7","M2","M13","-6","NaN","6.0","M8x1","v2/M5",String(repeating:"9",count:100000)] {
    check(Face.restore(bad) == .invalid,"invalid input")
}
check(Face.failed.locked && Face.loading.locked && !Face.invalid.locked,"prevent early overwrite")
check(Face.display(.empty,false,nil,"M8") == .empty,"no live preview")
let formatter = ISO8601DateFormatter()
for instant in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z","2027-01-01T00:00:00Z"] {
    // The saved format has no expiry. Simulate reopening the same record.
    if let date = formatter.date(from:instant) {
        check(Face.restore(saved["choice"]).screw?.size == "M12","retained at \(date)")
    } else { expect(false,"bad test date") }
}

check(DrillGeometry.phase(0) == 0,"starts at rest")
check(abs(DrillGeometry.phase(0.5) - .pi) < 0.00001,"half turn")
check(abs(DrillGeometry.phase(1) - 2 * .pi) < 0.00001,"one revolution")
check(DrillGeometry.duration(reduce:true) == 0,"instant reduced motion")
check(DrillGeometry.duration(reduce:false) > 0,"normal motion")
check(abs(DrillGeometry.pointHeight(10) - 3.0043) < 0.001,"118 degree included angle")
for (i,screw) in Screw.chart.enumerated() {
    let start = DrillGeometry.start(screw)
    let window = Screw.chart.dropFirst(start).prefix(3)
    check(window.count == 3 && window.contains(screw),"three bits including selection")
    check(i == 0 || i == Screw.chart.count-1 || i == start+1,"neighbors on both sides")
}
