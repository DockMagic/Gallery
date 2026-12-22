import Foundation

let dollar = UnitOfMoney.USD
for (s,n) in [("1,000",100000),(" 1.500 ",150000),("100.5",10050),("1,203.45",120345),("1.203,45",120345),(".05",5),("0,1",10),("1.234.567",123456700),("9,999,999,999.99",999999999999)] {
    expectEqual(dollar.parse(s),n)
}
for s in ["","0","+4","-2","0.000","0.123","1234.567","12345,4,50","1..2","1.2.3","1,23,456","NaN","1e2","1 2","2.","1.2345","999999999999999999999999999999999","$50","10,000,000,000"] {
    expect(dollar.parse(s) == nil,"Reject "+s)
}
expectEqual(UnitOfMoney.VND.parse("1.500.000"),1500000)
expect(UnitOfMoney.JPY.parse("2.50") == nil,"Whole currency")
for u in UnitOfMoney.allCases {
    for amount in [1,20,103,4567,UnitOfMoney.limit] {
        expectEqual(u.parse(u.digits(amount)),amount)
    }
}
var cal = Calendar(identifier:.gregorian)
cal.timeZone = TimeZone(identifier:"America/New_York")!
func local(_ y:Int,_ m:Int,_ d:Int,_ hour:Int = 23) -> Date {
    cal.date(from:DateComponents(year:y,month:m,day:d,hour:hour))!
}
for (start,end,days) in [(local(2024,2,28),local(2024,3,1),2),(local(2025,3,8),local(2025,3,15),7),(local(2025,11,1),local(2025,11,8),7),(local(2026,12,31),local(2027,1,1),1),(local(2026,1,1),local(2026,1,1,0),0)] {
    let day = Day(end,cal)
    expectEqual(day.distance(from:start,cal),days)
    expectEqual(Day(start,cal).distance(from:end,cal),-days)
    var other = cal
    other.timeZone = TimeZone(identifier:"Asia/Tokyo")!
    expectEqual(Day(day.date(other),other),day)
}
var item = Jar(label:"Test",target:10001)
expectEqual(item.percent,"0%")
expectEqual(item.weekly(days:14),5001)
expectEqual(item.weekly(days:0),10001)
expectEqual(item.weekly(days:-1),10001)
expectEqual(item.weekly(days:6),10001)
expectEqual(item.weekly(days:10),7001)
expect(item.record(1),"Small deposit")
expectEqual(item.percent,"<1%")
expect(item.record(9999),"Almost there")
expectEqual(item.percent,"99%")
expectEqual(item.weekly(days:300),1)
expect(item.record(10),"Over target")
expectEqual(item.percent,"100%")
expectEqual(item.fill,1.0)
expectEqual(item.left,0)
expect(!item.record(-10011),"No overdraft")
expect(!item.record(Int.max),"No overflow")
expect(!item.record(Int.min),"No negative overflow")
expect(!item.record(0),"No zero entries")
expect(item.record(-10010),"Empty again")
expectEqual(item.saved,0)
expectEqual(item.entries.count,4)
let now = Date()
item.due = Day(now)
expectEqual(item.pace(at:now),"$100.01 today")
expectEqual(item.pace(at:Day.calendar.date(byAdding:.day,value:1,to:now)!),"$100.01 overdue")
var book = Ledger()
expect(!book.apply(),"Empty form")
book.draft.label = "  Train  "
book.draft.number = "40.10"
book.draft.dated = true
expect(book.apply(),"First jar")
expectEqual(book.focus?.label,"Train")
let firstID = book.selected
book.open(.deposit)
book.draft.number = "20"
expect(book.apply(),"Deposit")
book.open(.withdraw)
book.draft.number = "21"
expect(!book.apply(),"Insufficient funds")
book.draft.number = "5.05"
expect(book.apply(),"Withdrawal")
expectEqual(book.focus?.saved,1495)
book.open(.edit)
book.draft.number = "10"
expect(book.apply(),"Edit")
expectEqual(book.focus?.percent,"100%")
book.open(.new)
book.draft.label = "train"
book.draft.number = "12"
expect(!book.apply(),"Duplicate")
book.draft.label = "Boat"
book.draft.unit = .JPY
expect(book.apply(),"Second")
expectEqual(book.focus?.saved,0)
book.open(.deposit)
book.draft.number = "1,000"
let data = try book.encoded()
var copy = try Ledger.read(data)
expectEqual(copy.draft.page,.deposit)
expectEqual(copy.draft.number,"1,000")
expectEqual(copy.focus?.unit,.JPY)
expectEqual(copy.selected,book.selected)
expect(copy.apply(),"Resume draft")
expectEqual(copy.focus?.saved,1000)
expectEqual(copy.history.count,3)
expectEqual(copy.history.first?.1.amount,1000)
copy.open(.remove)
copy.remove()
expectEqual(copy.selected,firstID)
expectEqual(copy.focus?.saved,1495)
expect(copy.focus?.due != nil,"Saved date")
copy.jars[0].target = 0
let broken = try copy.encoded()
expect((try? Ledger.read(broken)) == nil,"Invalid target")
expect((try? Ledger.read(Data())) == nil,"Unreadable data")

// The same model drives tile and popup, including the transition into a full jar.
let model = JarStore(state:.empty, example:nil)
model.book.draft.label = "Trip"
model.book.draft.number = "100"
model.submit()
expect(model.drop == nil,"No drop until a deposit")
model.book.open(.deposit)
model.book.draft.number = "30"
model.submit()
expect(model.drop?.deposit == true && model.drop?.finish == false,"Deposit animates without confetti")
model.book.open(.deposit)
model.book.draft.number = "70"
model.submit()
expectEqual(model.drop?.start,0.3)
expect(model.drop?.finish == true,"Celebrate crossing target")
expectEqual(model.drop?.jar,model.book.selected)
model.book.open(.deposit)
model.book.draft.number = "1"
model.submit()
expect(model.drop?.finish == false,"No repeated confetti when above target")
model.book.open(.withdraw)
model.book.draft.number = "2"
model.submit()
expect(model.drop?.deposit == false && model.drop?.finish == false,"Withdrawal lowers pile")
expectEqual(model.book.focus?.percent,"99%")
model.book.open(.edit)
model.book.draft.number = "99"
model.submit()
expect(model.drop?.finish == true && model.drop?.deposit == false,"Celebrate a reached edited target")
