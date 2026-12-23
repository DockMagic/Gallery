import Foundation
expectEqual(station(" 9414290\n"),"9414290")
expect(station("941429")==nil,"short station")
expect(station("123456&")==nil,"query injection")
expect(station("１２３４５６７")==nil,"non-ASCII")
expect(station(String(repeating:"9",count:5000))==nil,"oversized input")
var b=Book()
expect(b.next(Date())==nil,"no station")
b.switchUnits()
expectEqual(b.limit,"0.30")
expectEqual(b.threshold,0.3048)
b.switchUnits()
expectEqual(b.limit,"1.00")
b.feet=false
b.limit="-0,25"
expectEqual(b.threshold,-0.25)
for input in ["", "NaN","Infinity","-51","1e500","4.5.6",String(repeating:"9",count:400)] {
    b.limit=input
    expect(b.threshold==nil,"invalid height")
}
b.limit="0.50"
let g=#"{"predictions":[{"t":"2028-03-01 01:00","type":"L","v":"-0.2"},{"t":"2028-03-01 07:30","type":"H","v":"1.5"}]}"#
let l=#"{"predictions":[{"t":"2028-02-29 20:00","type":"L","v":"-0.2"},{"t":"2028-03-01 02:30","type":"H","v":"1.5"}]}"#
expect((try? Feed.parse(#"{"predictions":[]}"#))==nil,"empty response")
expect((try? Feed.parse(#"{"error":{"message":"station"}}"#))==nil,"API error")
expect((try? Feed.parse(g.replacingOccurrences(of:"1.5",with:"nan")))==nil,"bad number")
expect((try? Feed.parse(l.replacingOccurrences(of:"2028",with:"2027")))==nil,"bad leap date")
do {
    b.turns=try Feed.pair(Feed.parse(g),Feed.parse(l))
    b.id="9414290";b.draft="9447130"
    expectEqual(b.turns.count,2)
    if var a=b.turns.first, let z=b.turns.last {
        expect(a.window(0),"20 inclusive")
        expect(!a.window(-0.2),"strict threshold")
        expect(!z.window(10),"night high")
        expectEqual(b.next(a.utc)?.trend,"Rising")
        expectEqual(b.level(a.utc),0)
        expect(abs(b.level(a.utc.addingTimeInterval(11700))-0.5)<0.00001,"half tide")
        expectEqual(queryDate.string(from:b.today(a.utc)),"20280229")
        expectEqual(queryDate.string(from:b.today(a.utc.addingTimeInterval(14400))),"20280301")
        expectEqual(b.nextChange(a.utc,tile:false),a.utc.addingTimeInterval(14400))
        expectEqual(b.nextChange(a.utc.addingTimeInterval(14400),tile:false),z.utc)
        expect(b.nextChange(z.utc,tile:true)==nil,"expired forecasts stay idle")
        expect(Book().nextChange(a.utc,tile:false)==nil,"empty popup stays idle")
        if let step=b.nextChange(a.utc,tile:true) {
            expect(step>a.utc && step<z.utc,"water moves between turns")
            expect(abs(b.level(step)-1.0/64)<0.000001,"visible step")
        } else {expect(false,"missing water step")}
        expectEqual(b.nextChange(z.utc.addingTimeInterval(-1),tile:true),z.utc)
        a.local=a.local.addingTimeInterval(60)
        expect(!a.window(0),"after 20")
        a.local=a.local.addingTimeInterval(-50460)
        expect(a.window(0),"06 inclusive")
        a.high=true
        expect(!a.window(0),"day high")
        a.high=false;a.local=a.local.addingTimeInterval(-60)
        expect(!a.window(0),"before 06")
    }
    let saved=Book.restore(b.encode() ?? "")
    expectEqual(saved.id,b.id)
    expectEqual(saved.draft,b.draft)
    expectEqual(saved.threshold,0.5)
    expectEqual(saved.turns.last?.time,"02:30")
} catch {expect(false,"parse valid predictions")}
expectEqual(Book.restore(#"{"station":"9414290"}"#).id,"9414290")
expectEqual(Book.restore("bad").id,"")
expectEqual(number(-0.001),"0.00")

let ripple=SeaLine.transition(from:0.1,to:0.9,elapsed:1.125)
expect(abs(ripple.level-0.9)<0.00001,"level settles before ripple")
expect(ripple.amplitude>0.99,"visible crest")
let later=SeaLine.transition(from:0.1,to:0.9,elapsed:1.5)
expect(later.phase>ripple.phase && later.amplitude<ripple.amplitude,"ripple travels and fades")
expectEqual(SeaLine.transition(from:0.9,to:0.1,elapsed:1.8).amplitude,0)
expect(SeaLine(level:1).surface(0.82,54)<SeaLine(level:0).surface(0.82,54)-30,"staff shows full range")
for unit in [true,false] {
    b.feet=unit
    b.limit="-9.75"
    let scale=ChartScale(b)
    expect(b.turns.allSatisfy{(-0.000001...1.000001).contains(scale.fraction($0.m))},"all turns in plot")
    expect(abs(scale.fraction(b.threshold ?? 0))<0.001,"threshold in plot")
}
if let a=b.turns.first {
    expectEqual(b.wallTime(a.utc),a.local)
    expectEqual(b.chartChange(a.utc),a.utc.addingTimeInterval(1200))
}
expect(Book().chartChange(Date())==nil,"no marker updates with empty forecast")
