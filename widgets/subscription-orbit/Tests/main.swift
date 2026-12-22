import Foundation

func day(_ year:Int, _ month:Int, _ day:Int) -> Day {
    Day(Day.cal.date(from:DateComponents(year:year,month:month,day:day,hour:12))!)
}
let jan = day(2024,1,31)
var plan = Plan(name:"Test",price:1234,cycle:.monthly,start:jan,group:.tools)
expectEqual(plan.next(jan),jan)
expectEqual(plan.next(jan.plus(-40)),jan)
expectEqual(plan.next(jan.plus(1)),day(2024,2,29))
expectEqual(plan.next(day(2024,3,1)),day(2024,3,31))
expectEqual(plan.next(day(2025,2,28)),day(2025,2,28))
let draft = Draft(editing:plan.id,name:" Updated ",price:"1",start:day(2025,2,28))
expectEqual(draft.plan(today:day(2025,2,2),original:plan)?.start,jan)
expectEqual(draft.plan(today:day(2025,2,2),original:plan)?.name,"Updated")
expect(draft.plan(today:day(2026,1,1),original:plan) == nil,"Reject past renewal")
expect(Draft(name:" ",price:"1",start:jan).plan(today:jan,original:nil) == nil,"Empty name")
plan.cycle = .quarterly
expectEqual(plan.next(jan.plus(1)),day(2024,4,30))
expectEqual(plan.next(day(2025,5,1)),day(2025,7,31))
plan.cycle = .yearly
plan.start = day(2024,2,29)
expectEqual(plan.next(day(2026,2,15)),day(2026,2,28))
expectEqual(plan.next(day(2027,3,1)),day(2028,2,29))
plan.cycle = .weekly
expectEqual(plan.next(plan.start.plus(721)),plan.start.plus(721))
expectEqual(plan.next(plan.start.plus(722)),plan.start.plus(728))
let en = Locale(identifier:"en_US")
let vi = Locale(identifier:"vi_VN")
let de = Locale(identifier:"de_DE")
expectEqual(Currency.USD.parse(" $1,234.56 ",locale:en),123456)
expectEqual(Currency.USD.parse("1.500",locale:vi),150000)
expectEqual(Currency.VND.parse("1.500 ₫",locale:vi),1500)
expectEqual(Currency.EUR.parse("1.500,50",locale:de),150050)
expectEqual(Currency.EUR.parse("12.34",locale:de),1234)
expectEqual(Currency.USD.parse(".5",locale:en),50)
for raw in ["-1","1e4","NaN","0","1.234","2.50.00","1,1,100","", "999999999999999999999999"] {
    expect(Currency.USD.parse(raw,locale:en) == nil,"Invalid \(raw)")
}
expect(Currency.JPY.parse("12.05",locale:en) == nil,"No fractional yen")
for currency in Currency.allCases {
    for value in [1,101,1500,599999] {
        expectEqual(currency.parse(currency.input(value)),value)
    }
}
var book = Ledger.example(jan)
expectEqual(book.annual,106764)
expectEqual(book.monthly,8897)
expectEqual(book.categories.reduce(0) { $0+$1.1 },book.annual)
expectEqual(book.categories.first(where:{$0.0 == .media})?.1,28776)
expectEqual(book.savings(Set(book.plans.prefix(2).map(\.id))),21576)
expectEqual(book.savings(Set(book.plans.map(\.id))),book.annual)
expectEqual(book.savings([]),0)
expectEqual(book.sorted(jan,by:.date).first?.name,"Cinema")
expectEqual(book.sorted(jan,by:.price,descending:true).first?.name,"Language lessons")
expectEqual(book.sorted(jan,by:.monthly,descending:true).first?.name,"Studio")
expectEqual(book.sorted(jan,by:.name).first?.name,"Cinema")
expectEqual(book.sorted(jan,by:.category).last?.group,Group.tools)
expectEqual(Ledger().monthly,0)
expectEqual(Ledger(plans:[plan]).annual,1234*52)
book.draft = draft
book.order = .monthly
book.reverse = true
book.scheduled = book.alerts(now:jan.date)
let encoded = try! JSONEncoder().encode(book)
expectEqual(try! JSONDecoder().decode(Ledger.self,from:encoded),book)
expect((try? JSONDecoder().decode(Ledger.self,from:Data("broken".utf8))) == nil,"corrupt data")
let now = day(2025,12,30)
plan.start = now.plus(2)
var other = plan
other.id = UUID()
other.name = "Companion"
var reminders = Ledger(plans:[plan,other])
let alerts = reminders.alerts(now:now.date)
expectEqual(alerts.count,5)
let first = alerts.values.min { $0.at < $1.at }!
expectEqual(Day(first.at),now)
expect(first.body.contains("Companion") && first.body.contains("Jan 1"),"Batch across year")
expect(alerts.values.allSatisfy { $0.at > now.date && $0.at.timeIntervalSince(now.date) < 30*86400 },"Schedule limit")
reminders.scheduled = alerts
expectEqual(reminders.alerts(now:now.date.addingTimeInterval(120)),alerts)
let morning = alerts.values.sorted(by:{ $0.at < $1.at })[1].at
expectEqual(Day.cal.component(.hour,from:morning),9)
expectEqual(Day(morning),now.plus(7))
reminders.reminders = false
expect(reminders.alerts(now:now.date).isEmpty,"Switch cancels")
expect(Ledger().alerts(now:now.date).isEmpty,"Empty list")
plan.start = now.plus(32)
expect(Ledger(plans:[plan]).alerts(now:now.date).isEmpty,"Remote date")
expectEqual(Ledger(plans:[plan]).alerts(now:now.plus(1).date).count,1)
let packed = (0..<8).map { i in Plan(name:"Plan \(i)",price:1000,cycle:.monthly,start:now,group:.media) }
for height in [185.0,210,248,260] {
    let size = CGSize(width:508,height:height)
    let spots = Spot.layout(packed,peak:12000,today:now,size:size)
    var gap = 100.0
    var center = 100.0
    for time in 0..<16 {
        for (i,spot) in spots.enumerated() {
            let p = spot.center(size,Double(time))
            center = min(center,hypot(p.x-size.width/2,p.y-size.height/2))
            for other in spots.prefix(i) {
                let q = other.center(size,Double(time))
                gap = min(gap,hypot(p.x-q.x,p.y-q.y))
            }
        }
    }
    print("Eight same-day plans at height \(height), closest centers \(gap), closest wallet \(center)")
    expect(gap > 50 && center > 47,"No overlapping planets")
}
