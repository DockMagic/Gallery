let pair = Plans(main:.high,other:.zero)
expect(Plans.decode(pair.encoded) == pair,"both plans survive storage")
expect(Plans.decode("invalid") == nil,"broken JSON")
expect(Plans.decode(Plans(main:Plan(years:51)).encoded) == nil,"range")
expect(Plans.decode(Plans(main:Plan(years:1.5)).encoded) == nil,"whole years")
expectEqual(Plan.zero.end,0,"empty")
expectEqual(Plan(years:0).end,5000,"today")
expectEqual(Plan(rate:0).end,80000,"no interest")
expect(abs(Plan(monthly:0,rate:10,years:2).end-6050)<0.0001,"interest on interest")
for p in [Plan(),Plan.high,Plan.zero,Plan(start:0,rate:0.25,years:1)] {
    var amount = p.start
    for _ in 0..<Int(p.years*12) {
        amount *= pow(1+p.rate/100,1.0/12)
        amount += p.monthly
    }
    expect(abs(amount-p.end)<0.001,"month-end deposits")
    expect(p.end >= p.paid(p.years),"earnings nonnegative")
}
expectEqual(cash(Plan().end),"$222,898","US dollars")
expectEqual(shortCash(Plan.high.end,tiny:true),"$570M","compact")
expectEqual(shortCash(999999,tiny:true),"$1M","rounding")
expect(Plan(years:35).growth > Plan().growth,"growth")
