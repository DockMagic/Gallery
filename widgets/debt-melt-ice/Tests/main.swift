import Foundation
let us = Locale(identifier:"en_US")
let vn = Locale(identifier:"vi_VN")
expectEqual(cents("1.500,75",locale:vn),150075)
expectEqual(cents(" 1,500.75 ",locale:us),150075)
expectEqual(cents(".01",locale:us),1)
for bad in ["", " ", "0.001","1,23","-3","1e3","NaN","1.2.3","9999999999","1,000.2,3"] {
    expect(cents(bad,locale:us) == nil,bad)
}
var b = Ledger()
expectEqual(b.melted,0)
expect(!b.add(),"empty")
b.name = "Loan"; b.balance = "100"; b.minimum = "51"; b.rate = "101"
expect(!b.add(),"rate limit")
b.rate = "12"
expect(b.add(),"valid")
expectEqual(b.estimate(high:true),Plan(months:2,cost:150))
let zone = TimeZone(identifier:"Asia/Ho_Chi_Minh")!
let start = ISO8601DateFormatter().date(from:"2027-12-31T17:15:00Z")!
expectEqual(Plan(months:1).date(start,zone:zone),"Feb 2028")
expectEqual(Plan(months:1).date(start,zone:TimeZone(secondsFromGMT:0)!),"Jan 2028")
let id = b.debts[0].id
b.selected = id; b.amount = "101"
expect(!b.pay(),"overpayment")
b.amount = "51"; b.interest = "51"
expect(!b.pay(),"no principal")
b.interest = "1"
let draft = try Ledger.decode(b.encoded())
expectEqual(draft.selected,id)
expectEqual(draft.interest,"1")
expect(b.pay(),"principal")
expectEqual(b.melted,50)
var restored = try Ledger.decode(b.encoded())
expectEqual(restored.total,5000)
restored.undo(id); restored.undo(id)
expectEqual(restored.total,10000)
b.selected = id; b.amount = "50"
expect(b.pay(),"final payment")
expectEqual(b.melted,100)
expectEqual(b.estimate(high:false),Plan())
b = Ledger.sample
expectEqual(b.total,842000)
expectEqual(b.budget,50500)
expectEqual(b.estimate(high:true),Plan(months:18,cost:57486))
expectEqual(b.estimate(high:false),Plan(months:18,cost:58943))
b.extra = "-1"
expect(b.estimate(high:true) == nil,"invalid budget")
restored.debts[0].minimum = 100
expect(restored.estimate(high:true) == nil,"interest only")
restored.debts[0].rate = 0
expectEqual(restored.estimate(high:true),Plan(months:100,cost:0))
expectEqual(shortMoney(99999),"$1K")
expectEqual(dollars(101),"$1.01")
expect((try? Ledger.decode("broken")) == nil,"bad storage")
var pair = Ledger(debts:[
    Debt(name:"One",original:500,left:500,rate:0,minimum:2000),
    Debt(name:"Two",original:5400,left:5400,rate:0,minimum:1000)])
expectEqual(pair.estimate(high:false),Plan(months:2,cost:0))
expectEqual(pair.estimate(high:true),pair.estimate(high:false))
pair.debts[0].left = 0
expectEqual(pair.budget,3000)
expectEqual(pair.estimate(high:true),Plan(months:2,cost:0))
pair.extra = "24"
expectEqual(pair.estimate(high:true),Plan(months:1,cost:0))
pair.selected = pair.debts[1].id
pair.amount = "-2"
expect(!pair.pay(),"negative payment")
expectEqual(pair.total,5400)
expectEqual(shortMoney(1),"<$1")
expectEqual(shortMoney(99950000),"$1M")
expectEqual(shortMoney(842000),"$8.4K")

for width in 95...97 {
    let size = CGSize(width:width,height:76)
    expect(!usesHorizontalIce(size:size,side:true),"Side balance keeps full width at \(width) pt")
}
expect(usesHorizontalIce(size:CGSize(width:101,height:54),side:false),"Wide bottom tile")

let sample = Ledger.sample
let event = Melt(id:sample.debts[0].id,rowStart:sample.debts[0].fraction,tileStart:sample.fraction)
expectEqual(event.progress(at:event.start),0)
expect(abs(event.progress(at:event.start.addingTimeInterval(0.55))-0.5)<0.001,"halfway through payment")
expectEqual(event.progress(at:event.start.addingTimeInterval(1.2)),1)
expectEqual(event.tileStart,842000.0/1490000)
expectEqual(Ledger().fraction,1)
let first = MeltFrame(from:0.67,to:0.55,progress:0)
let mid = MeltFrame(from:0.67,to:0.55,progress:0.5)
let last = MeltFrame(from:0.67,to:0.55,progress:1)
expect(first.scale > mid.scale && mid.scale > last.scale,"row shrinks")
expect(first.tileScale > mid.tileScale && mid.tileScale > last.tileScale,"tile shrinks")
expect(first.pool < mid.pool && first.pool < last.pool,"pool grows")
expect(first.scale > 1.2*last.scale,"distinct balance sizes")
let done = MeltFrame(from:0.4,to:0,progress:1)
expectEqual(done.scale,0)
expectEqual(done.tileScale,0)
expectEqual(done.pool,94)
