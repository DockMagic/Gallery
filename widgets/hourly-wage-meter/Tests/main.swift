import Foundation
let utc = TimeZone(secondsFromGMT:0)!
var l = example
func at(_ s:String) -> Tally {
    l.tally(ISO8601DateFormatter().date(from:s+"Z")!,zone:utc)!
}
expectEqual(at("2024-02-05T08:59:59").today,0)
expect(at("2024-02-05T09:00:00").active,"start inclusive")
expect(!at("2024-02-05T17:00:00").active,"end exclusive")
expectEqual(at("2024-02-05T09:01:40").nuggets,1)
expectEqual(at("2024-02-05T09:01:39").nuggets,0)
expectEqual(at("2024-02-11T11:00:00").week,1440)
expectEqual(at("2024-02-12T11:00:00").week,72)
expectEqual(at("2024-02-29T20:00:00").month,6048)
expectEqual(l.duration(36),"3 hr 30 min of work")
l.price = "0.01"
expectEqual(l.duration(36),"1 min of work")
l.monthly = true
l.pay = "1680"
expectEqual(at("2024-02-29T17:00:00").month,1680)
expect(abs(at("2024-02-01T10:00:00").week - (1680*3.0/23+10)) < 0.001,"January to February")
l.monthly = false
l.start = 1320
l.end = 360
l.pay = "10"
expectEqual(at("2024-02-10T03:00:00").today,30)
expectEqual(at("2024-02-09T23:00:00").today,70)
expectEqual(l.tally(ISO8601DateFormatter().date(from:"2024-02-09T20:00:00Z")!,zone:TimeZone(secondsFromGMT:25200)!)!.today,30)
expectEqual(try! JSONDecoder().decode(Ledger.self,from:JSONEncoder().encode(l)),l)
l.start = l.end
expect(l.tally(.now) == nil,"empty shift")
l.start = 0
l.days = Array(repeating:false,count:7)
expect(l.tally(.now) == nil,"no work days")
for s in ["","-1","0","nan","1,23,4","9.2.2","23.","1e9","1000000000000"] { expect(Ledger.number(s)==nil,s) }
for s in ["1,500.25","1.500,25","1500,25"] {expectEqual(Ledger.number(s),1500.25)}
expectEqual(Ledger.number("1.500"),1500)
expectEqual(l.short(123456),"$123K")
expectEqual(l.short(999.99),"$1K")
