import Foundation
let initial = Mode()
expectEqual(Mode.restore(nil)?.number,"644")
expectEqual(initial.symbols,"rw-r--r--")
expectEqual(Mode("754")?.symbols,"rwxr-xr--")
expectEqual(Mode("rwxr-xr--")?.command,"chmod 754")
expectEqual(Mode("600")?.symbols,"rw-------")
expectEqual(Mode("700")?.symbols,"rwx------")
expectEqual(Mode("755")?.symbols,"rwxr-xr-x")
expectEqual(Mode(" 000\n")?.symbols,"---------")
expectEqual(Mode("rwxrwxrwx")?.number,"777")
expectEqual(Mode.restore("0644"),initial)
expectEqual(Mode.restore("rw-r--r--"),initial)
expect(Mode.restore("broken") == nil,"preserve unreadable record")
expectEqual(initial.flipped(7).number,"646")
expect(initial.flipped(7).warning,"others write")
expect(!initial.flipped(4).warning,"group write is separate")
expectEqual(initial.flipped(-1),initial)
expectEqual(initial.flipped(Int.max),initial)
expect(Mode("600")?.sentence.contains("others have no access") == true,"no access")
for bad in ["","64","888","7777","-42","٦٤٤","rwx-w-rw","wrxrwxrwx","rwxrwxrws",String(repeating:"7",count:100000)] {
    expect(Mode(bad) == nil,"reject malformed input")
}
var correct = true
for bits in 0...511 {
    let octal = String(format:"%03o",bits)
    guard let m = Mode(octal) else { correct = false; continue }
    if m.bits != bits || Mode(m.symbols) != m || m.warning != (bits & 2 != 0) { correct = false }
    for i in 0..<9 where m.flipped(i).bits != (bits ^ (1 << (8-i))) { correct = false }
}
expect(correct,"all 512 modes and 4608 switch transitions")
// The stored payload is deliberately independent of the date.
var calendar = Calendar(identifier:.gregorian)
if let utc = TimeZone(secondsFromGMT:0) { calendar.timeZone = utc }
for day in ["2024-02-29T23:59:59Z","2025-12-31T23:59:59Z"] {
    if let date = ISO8601DateFormatter().date(from:day) {
        var storage = [String:String]()
        storage[PanelStore.key] = Mode("007")?.number
        let next = date.addingTimeInterval(1)
        expectEqual(calendar.component(.day,from:next),1)
        expectEqual(Mode.restore(storage[PanelStore.key])?.number,"007")
    } else { expect(false,"invalid fixture") }
}
