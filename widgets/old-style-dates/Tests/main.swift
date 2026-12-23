import Foundation
func d(_ y:Int,_ m:Int,_ day:Int,_ j:Bool=true)->RecordDate {
    RecordDate(year:y,month:m,day:day,julian:j)
}
expect(d(2000,1,1,false).number == 2451545,"epoch")
expect(d(1582,10,4).other == d(1582,10,14,false),"October")
expect(d(1582,10,15,false).other == d(1582,10,5),"reverse")
expect(d(1752,9,2).other == d(1752,9,13,false),"Britain")
expect(d(1752,9,2).number%7 == 2,"Wednesday")
for (y,gap) in [(1600,10),(1700,11),(1800,12),(1900,13),(2000,13),(2100,14)] {
    expect(d(y,3,1).other == d(y,3,1+gap,false),"March gap in \(y)")
    expect(d(y,2,29).other.other == d(y,2,29),"Julian leap in \(y)")
}
expect(!d(1900,2,29,false).valid,"Gregorian century")
expect(d(2000,2,29,false).valid,"400")
expect(d(2024,12,25).other == d(2025,1,7,false),"rollover")
expect(d(1752,9,9).skipped && d(1752,9,9).civilDays == [1,2]+Array(14...30),"British gap")
var r=d(1582,10,10)
r.britain=false
expect(r.skipped && r.civilDays.count == 21,"October grid")
expect(RecordDate.read(r.encoded) == r,"save and restore")
for bad in ["","legacy","1,2,29,true,true","0,1,1,false,false","10000,1,1,true,false","1,13,1,true,true",String(repeating:"9",count:500)+",1,1,true,true"] {
    expect(RecordDate.read(bad)==nil,"bad input")
}
expect(!d(Int.max,Int.min,Int.max).valid,"limits")
expect(d(1,1,1).other.year == 0 && d(9999,12,31).other.year == 10000,"boundaries")
if let z=TimeZone(secondsFromGMT:0) {
    expect(RecordDate.today(Date(timeIntervalSince1970:-1),zone:z)==d(1969,12,31,false),"before midnight")
    expect(RecordDate.today(Date(timeIntervalSince1970:0),zone:z)==d(1970,1,1,false),"midnight")
}

expect(d(2024,1,31).other == d(2024,2,13,false),"January month end")
expect(d(2024,3,13,false).other == d(2024,2,29),"Leap day across month boundary")
expect(d(2023,3,13,false).other == d(2023,2,28),"Ordinary February end")
expect(!d(2024,4,31).valid,"April has only 30 days")
expect(RecordDate.read("2024,4,0,true,true") == nil,"No day zero")
expect(RecordDate.read("2024,4,1,maybe,false") == nil,"Invalid calendar flag")
expect(RecordDate.read("2024,4,1,true") == nil,"Truncated state")
let saved = d(2024,3,13,false).encoded
expect(RecordDate.read(saved)?.other == d(2024,2,29),"Restored Gregorian selection converts correctly")
expect(RecordDate.read(r.encoded)?.skipped == true,"Restored region retains October warning")
if let east = TimeZone(secondsFromGMT:25200) {
    let midnight = Date(timeIntervalSince1970:1709251200-25200)
    expect(RecordDate.today(midnight.addingTimeInterval(-1),zone:east) == d(2024,2,29,false),"Local leap day before midnight")
    expect(RecordDate.today(midnight,zone:east) == d(2024,3,1,false),"Local March midnight")
    expect(RecordDate.today(midnight,zone:east).other == d(2024,2,17),"Julian tile after midnight")
}

let modern = d(2026,9,23).localDate
expect(modern == d(2026,10,6,false),"Julian September selection moves to October")
expect(modern.cell(6) == modern,"Modern grid selects Gregorian")
let early = d(1700,1,5,false).localDate
expect(early == d(1699,12,26),"Gregorian selection crosses into previous Julian year")
expect(early.cell(30) == d(1699,12,30),"Early grid selects Julian")
let reform = d(1752,9,9)
expect(reform.localDate == d(1752,9,20,false),"Skipped label maps to real local day")
expect(reform.cell(2) == d(1752,9,2),"Last British Julian cell")
expect(reform.cell(14) == d(1752,9,14,false),"First British Gregorian cell")
expect(reform.cell(3) == nil,"Skipped cell cannot be picked")
expect(r.cell(4)?.julian == true && r.cell(15)?.julian == false,"October switches calendars")
for input in [modern,early,reform,r,d(1752,9,13,false),d(1752,9,3),d(9999,12,31)] {
    let local = input.localDate
    let index = local.civilDays.firstIndex(of:local.day) ?? -10
    expect((local.localMonth.number+index)%7 == input.number%7,"Grid weekday matches answer for \(input.label)")
}
for (y,n) in [(1582,10),(1700,11),(1800,12),(1900,13),(2000,13)] {
    expect(d(y,3,1).gap == n,"Displayed gap in \(y)")
}
expect(d(1700,2,29).gap == 10,"Before March change")
expect(d(1700,1,1).englishDual == "1 January 1699/1700","Dual year begins")
expect(d(1700,3,24).other.englishDual == "24 March 1699/1700","Use English date for dual year")
expect(d(1700,3,25).englishDual == nil && d(1752,1,1).englishDual == nil,"Dual year limits")
