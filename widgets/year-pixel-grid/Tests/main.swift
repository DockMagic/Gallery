import Foundation

let utc = TimeZone.gmt
func checkYear(_ year: Int, _ count: Int, _ zone: TimeZone) {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    let jan = calendar.date(from: DateComponents(year:year,month:1,day:1))!
    var valid = true
    for i in 0..<count {
        let date = calendar.date(byAdding:.day,value:i,to:jan)!
        let y = PixelYear(date,zone:zone)
        let m = calendar.component(.month,from:date)-1
        let d = calendar.component(.day,from:date)
        valid = valid && y.year == year && y.total == count && y.done == i
            && y.label(i) == "\(months[m]) \(d), \(year)" && y.month(i) == m && y.hit(y.center(i)) == i
            && y.hit(CGPoint(x:(d-1)*17,y:m*21)) == i
            && y.percent == Int(floor(Double(i)/Double(count)*100))
    }
    expect(valid,"all dates and squares in \(year)")
    let y = PixelYear(jan,zone:zone)
    expect(y.hit(CGPoint(x:28*17,y:21)) == (count == 366 ? 59 : nil),"Feb 29")
    expect(y.hit(CGPoint(x:510,y:63)) == nil,"April 31")
    expect(y.hit(CGPoint(x:-1,y:0)) == nil && y.hit(CGPoint(x:527,y:0)) == nil && y.hit(CGPoint(x:0,y:252)) == nil,"outside")
    expectEqual(PixelYear(jan.addingTimeInterval(-1),zone:zone).percent,99,"last second")
}
checkYear(2026,365,TimeZone(identifier:"Asia/Ho_Chi_Minh")!)
checkYear(2024,366,TimeZone(identifier:"America/New_York")!)
checkYear(2100,365,utc)
checkYear(2000,366,utc)
let west = PixelYear(Date(timeIntervalSince1970:0),zone:TimeZone(secondsFromGMT:-3600)!)
expectEqual(west.done,364,"local day index")
expectEqual(west.label(west.done),"December 31, 1969","zone boundary")
do {
    var notes = [365:Mark(sign:"♥",note:"A \"quote\" and 🌼"),0:Mark()]
    let saved = try Mark.encode(notes)
    expect(Mark.read(saved) == notes,"saved marks round trip")
    notes[0] = nil
    notes[365]?.sign = "◆"
    let edited = try Mark.encode(notes)
    expect(Mark.read(edited) == notes,"edit and clear")
    let cleared = try Mark.encode([:])
    expectEqual(cleared, "{}", "clearing the final mark saves an empty object")
    let invalid = try Mark.encode([-1:Mark(),366:Mark(),1:Mark(sign:"?")])
    expect(Mark.read(invalid).isEmpty,"invalid fields")
} catch {
    expect(false, "Mark encoding failed: \(error)")
}
expect(Mark.read(nil).isEmpty && Mark.read("broken").isEmpty,"missing and malformed")
