import Foundation
expectEqual(Reading(" MDCCLXXXIX ")?.year,1789)
expectEqual(Reading("1789")?.parts,["M","DCC","LXXX","IX"])
expectEqual(Reading("1")?.inscription,"I")
expectEqual(Reading("3999")?.inscription,"MMMCMXCIX")
expectEqual(Reading("mcmxciv")?.year,1994)
expectEqual(Reading("IIII")?.standard,"IV")
expectEqual(Reading("VIIII")?.year,9)
expectEqual(Reading("MDCCCC")?.year,1900)
for bad in ["","0","4000","-5","1.2","MMMM","IIV","VX","IC","XLX","VIV","IIIII","M2","😶",String(repeating:"9",count:100000)] {
    expect(Reading(bad) == nil,"Invalid input")
}
expect((1...3999).allSatisfy { n in
    Reading(Reading(String(n))?.inscription ?? "")?.year == n
},"All years round trip")
var j = Journal()
expect(j.finds.isEmpty,"No samples")
j.enter("IIII")
expect(!j.save(),"Requires a place")
j.place = "Tower"
let end = Date(timeIntervalSince1970:1709251199)
expect(j.save(at:end),"Leap day")
j.enter("IC")
expectEqual(j.last,"IIII")
j.place = "Bridge"
expect(!j.save(),"Reject invalid find")
j.enter("1789")
expect(j.save(at:end.addingTimeInterval(1)),"Midnight")
let copy = Journal.read(j.encoded())
expectEqual(copy?.finds.first?.place,"Bridge")
expectEqual(copy?.finds.first?.date,end.addingTimeInterval(1))
expectEqual(copy?.finds.last?.date,end)
expectEqual(copy?.finds.last?.inscription,"IIII")
expectEqual(Journal.read(#"[{"place":"Gate","inscription":"X"}]"#)?.last,"X")
expect(Journal.read("bad data") == nil,"Protect damaged data")
