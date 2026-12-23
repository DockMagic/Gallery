import Foundation
func date(_ y:Int,_ m:Int,_ d:Int)->Date {
    cal.date(from:DateComponents(year:y,month:m,day:d)) ?? .distantPast
}
let jan = date(2024,1,31)
expect(shift(jan,1,.month) == date(2024,2,29),"leap February")
expect(shift(date(2023,1,31),1,.month) == date(2023,2,28),"short February")
expect(shift(jan,2,.month) == date(2024,3,31),"no accumulated drift")
expect(shift(date(2024,12,31),1) == date(2025,1,1),"new year")
let us = Locale(identifier:"en_US")
expect(priceCents("1,002.50",locale:us) == 100250,"grouped price")
expect(priceCents("1.500,20",locale:Locale(identifier:"de_DE")) == 150020,"comma decimal")
expect(priceCents("2.999",locale:us) == nil,"reject excess precision")
expect(priceCents("-1") == nil,"negative")
expect(priceCents(String(repeating:"9",count:200)) == nil,"huge input")
expect(priceCents("NaN") == nil,"invalid price")
expect(Slip().issue != nil,"missing fields")
var s = Slip(item:"Pot",shop:"Kitchen",price:"25",days:"10",months:"1",location:"Drawer")
s.date = jan
expect(s.issue == nil,"valid")
expect(s.next(jan)?.left(jan) == "10 days","day count")
expect(s.next(shift(jan,10))?.left(shift(jan,10)) == "Today","inclusive")
expect(s.next(shift(jan,11))?.kind == "Warranty","roll to warranty")
expect(s.next(date(2024,3,1)) == nil,"expired")
expect(s.deadlines.first.map{day($0.reminder)} == shift(jan,7),"three days warning")
expect(day(Due(date:date(2024,3,31),kind:"Warranty").reminder) == date(2024,2,29),"month warning")
var b = Book(slips:[s])
expect(b.notices(jan).count == 1,"only future reminders")
s.returned = true
b.slips = [s]
expect(b.notices(jan).isEmpty,"no returned reminders")
expect(s.next(jan) == nil,"remove from tile")
expect(b.recovered == 2500,"recovered cents")
expect(b.sorted(jan,"drawer").count == 1,"search archived")
expect(Book().sorted(jan).isEmpty,"empty")
s.months = "1201"
expect(s.issue != nil,"month limit")
s.months = "0"
s.days = "-8"
expect(s.issue != nil,"negative days")
s.days = "0"
expect(s.deadlines.isEmpty,"no coverage")
b.draft = s
let saved = try? b.encoded()
let back = saved.flatMap{try? Book.read($0)}
expect(back?.draft?.id == s.id && back?.slips.first?.location == "Drawer","round trip")
expect(back?.recovered == 2500,"return saved")
expect((try? Book.read("[]"))?.slips.isEmpty == true,"legacy array")
expect((try? Book.read("{")) == nil,"corrupt data")
let soon = Due(date:shift(jan,3),kind:"Warranty")
expect(soon.urgent(jan),"three days includes warranty")
expect(!soon.urgent(shift(jan,-1)),"four days stays green")
expect(!soon.urgent(shift(jan,4)),"expired is not urgent")
var firstSlip = Slip(item:"Tea",days:"6")
firstSlip.date = jan
var secondSlip = Slip(item:"Cup",days:"8")
secondSlip.date = jan
var stack = Book(slips:[secondSlip,firstSlip])
expect(stack.sorted(jan).first?.id == firstSlip.id,"nearest first")
stack.slips[0].days = "2"
expect(stack.sorted(jan).first?.id == secondSlip.id,"edit changes order with stable identity")
stack.slips[0].returned = true
expect(stack.sorted(jan).last?.id == secondSlip.id,"returned slip moves to archive")
