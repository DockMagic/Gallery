import Foundation
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"Asia/Ho_Chi_Minh")!
func ride(_ day:Int,_ h:Int,_ m:Int = 0,_ hours:Hours = Hours()) -> Trip {
    Trip(cal.date(from:DateComponents(year:2026,month:12,day:day,hour:h,minute:m))!,hours,calendar:cal)
}
expectEqual(ride(21,0).remaining,6780)
expectEqual(ride(21,8).percent,0)
expectEqual(ride(21,13).percent,10)
expectEqual(ride(21,23).percent,20)
expectEqual(ride(22,0).stop,1)
expectEqual(ride(22,8).percent,20)
expectEqual(ride(23,13).countdown,"2d 4h 0m")
expectEqual(ride(23,13).percent,50)
expectEqual(ride(25,16,59).percent,99)
expectEqual(ride(25,16,59).remaining,1)
expectEqual(ride(25,17).stop,5)
expectEqual(ride(26,1).percent,100)
expectEqual(ride(27,23,59).remaining,0)
expectEqual(ride(28,0).stop,0)
let custom = Hours(start:480,end:915)
expect(Hours.parse(custom.encoded) == custom,"schedule round trip")
expectEqual(ride(25,15,15,custom).percent,100)
expectEqual(ride(25,15,14,custom).stop,4)
expectEqual(ride(21,8,1,Hours(start:480,end:481)).percent,20)
for bad in ["","1,1","12,2","0,1440","-1,35","7,,8","a,32","5,6,7"] {
    expect(Hours.parse(bad) == Hours(),"invalid "+bad)
}
cal.timeZone = TimeZone(identifier:"America/New_York")!
let first = cal.date(from:DateComponents(year:2027,month:1,day:1,hour:16,minute:30))!
expectEqual(Trip(first,Hours(),calendar:cal).remaining,30)
expectEqual(Trip(first,Hours(),calendar:cal).day,"Friday")
