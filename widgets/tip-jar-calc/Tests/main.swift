for (s,n) in [("1.500",150000),("1,500.25",150025),("1.500,25",150025),(".5",50),(" 0 ",0),("12.",1200),("99999999.99",9999999999)] { expect(Check.parse(s)==n, "case at line \(#line)") }
for s in ["",".","12.3.4","-1","1 2","100000000","1,23,456","abc"] { expect(Check.parse(s)==nil, "case at line \(#line)") }
let x = Check(bill:"86.50",people:3)
expect(x.amounts!.tip==1557 && x.amounts!.total==10207 && x.amounts!.each==3402, "case at line \(#line)")
let y = Check(bill:"86.50",people:3,roundUp:true)
expect(y.amounts!.tip==1850 && y.amounts!.total==10500 && y.amounts!.each==3500, "case at line \(#line)")
expect(Check(bill:"0.05",rate:10).amounts!.tip==1, "case at line \(#line)")
expect(Check(bill:"0",people:99,roundUp:true).amounts!.each==0, "case at line \(#line)")
expect(Check(bill:"30",rate:0,people:3,roundUp:true).amounts!.total==3000, "case at line \(#line)")
expect(Check.restore(y.encoded)==y && Check.restore("bad")==nil && Check.restore(Check(people:0).encoded)==nil, "case at line \(#line)")
var t = Turn()
expect(t.next(3.1,18)==18 && t.next(-3.0,18)==19 && t.next(3.1,19)==18, "case at line \(#line)")
expect(t.next(2,1)==0 && t.next(3,49)==50, "case at line \(#line)")
print("Parsing, shares, rounding, persistence and dial passed")
for count in 1...99 {
    let a = Check(bill:"99999999.99",rate:50,people:count,roundUp:true).amounts!
    expect(a.total == a.each*count && a.each%100 == 0 && a.total >= 14999999999 && a.total < 14999999999+count*100,"Round up for \(count)")
}
