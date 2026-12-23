import Foundation
var b = ProgressBook()
expectEqual(b.mastery,0)
expectEqual(Instrument.guitar.pitch(0),5)
expectEqual(Instrument.guitar.pitch(71),4)
expectEqual(Instrument.bass.pitch(11),7)
expectEqual(Instrument.uke.pitch(47),7)
expect(Instrument.bass.pitch(Int.max) == nil,"huge fret")
expect(Instrument.guitar.pitch(Int.min) == nil,"negative fret")
for item in Instrument.allCases {
    for s in item.tuning.indices {
        expectEqual(Set((0..<12).compactMap { item.pitch(12*s+$0) }).count,12)
    }
}
expectEqual(notes.indices.filter { Pattern.minor.includes($0,root:9) },[0,2,4,7,9])
expectEqual(notes.indices.filter { Pattern.major.includes($0,root:0) },[0,2,4,7,9])
expect(!Pattern.single.includes(1,root:Int.max),"invalid root")
b.answer(-1,hit:true,time:1)
expect(b.records.isEmpty,"invalid ignored")
for i in 0..<72 { for _ in 0..<3 { b.answer(i,hit:true,time:2) } }
expectEqual(b.mastery,100)
b.answer(1,hit:false,time:6)
expectEqual(b.record(1).accuracy,0.75)
expectEqual(b.record(1).mean,3)
expect(b.record(1).weight > b.record(0).weight,"weak more likely")
expect(b.draw(except:1) != 1,"no immediate repeat")
b.instrument = .bass
expectEqual(b.mastery,0)
b.answer(0,hit:true,time:.infinity)
expectEqual(b.record(0).mean,60)
var r = Record(attempts:100000000,hits:100000000,seconds:100000000)
r.add(false,time:.nan)
expectEqual(r.attempts,50000001)
let midnight = Date(timeIntervalSince1970:1709251200)
expectEqual(responseTime(midnight.addingTimeInterval(-1),midnight.addingTimeInterval(1)),2)
expectEqual(responseTime(midnight,midnight.addingTimeInterval(-1)),60)
expectEqual(responseTime(midnight,.distantFuture),60)
do {
    var copy = try ProgressBook.read(b.encoded())
    expectEqual(copy.instrument,.bass)
    copy.instrument = .guitar
    expectEqual(copy.record(1).hits,3)
    let old = try ProgressBook.read(#"{"instrument":"Bass","records":{}}"#)
    expectEqual(old.version,1)
    let fresh = try ProgressBook.read(nil)
    expect(fresh.records.isEmpty,"fresh")
} catch { expect(false,"roundtrip") }
for bad in ["bad",#"{"version":12,"instrument":"Bass","records":{}}"#,#"{"instrument":"Bass","records":{"Bass0":{"attempts":-2,"hits":1,"seconds":1}}}"#] {
    expect((try? ProgressBook.read(bad)) == nil,"reject invalid storage")
}
