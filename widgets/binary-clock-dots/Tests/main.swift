import Foundation

func clock(_ seconds: Int, _ zone: TimeZone = .gmt) -> DotTime {
    DotTime(Date(timeIntervalSince1970: Double(seconds)), zone: zone)
}
expectEqual(clock(-1).label(seconds: true), "23:59:59")
expectEqual(clock(86400).label(seconds: true), "00:00:00")
expectEqual(clock(0).equation(0), "Empty = 0")
expectEqual(clock(9).equation(5), "8 + 1 = 9")
expectEqual(clock(1709164800, TimeZone(identifier: "Asia/Ho_Chi_Minh")!).label(seconds: false), "07:00")
let eastern = TimeZone(identifier: "America/New_York")!
expectEqual(clock(1710053999, eastern).label(seconds: true), "01:59:59")
expectEqual(clock(1710054000, eastern).label(seconds: true), "03:00:00")
var errors = 0
for second in 0..<86400 {
    let time = clock(second)
    var total = 0
    for pair in 0..<3 {
        var part = 0
        for column in [2*pair, 2*pair+1] {
            let digit = [1,2,4,8].filter { time.lit(column, $0) }.reduce(0,+)
            if digit > 9 { errors += 1 }
            part = part*10 + digit
        }
        total = total*60 + part
    }
    if total != second { errors += 1 }
}
expectEqual(errors, 0)

for column in 0..<6 {
    expectEqual(DotMotion.animates(column: column, interactive: false, reduced: false), column < 4)
    expect(DotMotion.animates(column: column, interactive: true, reduced: false), "Interactive board rolls")
    expect(!DotMotion.animates(column: column, interactive: true, reduced: true), "Reduce Motion stops rolling")
}
