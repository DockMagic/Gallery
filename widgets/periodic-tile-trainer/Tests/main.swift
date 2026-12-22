import Foundation

let elements = Element.all
expectEqual(elements.count,118)
expectEqual(Set(elements.map(\.name)).count,118)
expectEqual(Set(elements.map(\.symbol)).count,118)
expectEqual(Set(elements.map(\.fact)).count,118)
expectEqual(Set(elements.map { $0.row*20 + $0.column }).count,118)
expectEqual((1...7).map { p in elements.filter { $0.period == p }.count },[2,8,8,18,18,32,32])
expectEqual(elements.filter { $0.weight.hasPrefix("[") }.count,34)
expectEqual(elements.filter { $0.sample == .liquid }.map(\.symbol),["Br","Hg"])
expectEqual(elements.filter { $0.sample == .gas }.count,11)
let positions = [
    "H - - - - - - - - - - - - - - - - He",
    "Li Be - - - - - - - - - - B C N O F Ne",
    "Na Mg - - - - - - - - - - Al Si P S Cl Ar",
    "K Ca Sc Ti V Cr Mn Fe Co Ni Cu Zn Ga Ge As Se Br Kr",
    "Rb Sr Y Zr Nb Mo Tc Ru Rh Pd Ag Cd In Sn Sb Te I Xe",
    "Cs Ba - Hf Ta W Re Os Ir Pt Au Hg Tl Pb Bi Po At Rn",
    "Fr Ra - Rf Db Sg Bh Hs Mt Ds Rg Cn Nh Fl Mc Lv Ts Og",
    "- - - La Ce Pr Nd Pm Sm Eu Gd Tb Dy Ho Er Tm Yb Lu",
    "- - - Ac Th Pa U Np Pu Am Cm Bk Cf Es Fm Md No Lr"
]
for (i,e) in elements.enumerated() {
    expectEqual(e.id,i+1)
    expectEqual(String(positions[e.row-1].split(separator:" ")[e.column-1]),e.symbol)
    let mass = Double(e.weight.trimmingCharacters(in:CharacterSet(charactersIn:"[]"))) ?? 0
    expect(mass >= Double(e.id) && mass < 300, "mass for \(e.name)")
    expect(e.fact.count > 25 && !e.family.isEmpty,"card for \(e.name)")
}
for zone in ["America/New_York","Asia/Ho_Chi_Minh","Pacific/Auckland","UTC"] {
    var cal = Calendar(identifier:.gregorian)
    cal.timeZone = TimeZone(identifier:zone)!
    func pick(_ date:Date) -> Int { Element.daily(date,zone:cal.timeZone).id }
    let start = cal.date(from:DateComponents(year:2023,month:12,day:30))!
    let days = (0...366).map { cal.date(byAdding:.day,value:$0,to:start)! }
    expectEqual(Set(days.prefix(118).map(pick)).count,118)
    for i in 1..<days.count {
        expectEqual(pick(days[i].addingTimeInterval(-1)),pick(days[i-1]))
        expectEqual(pick(days[i]),(pick(days[i-1])-1+37)%118+1)
        if i >= 118 { expectEqual(pick(days[i-118]),pick(days[i])) }
    }
    expectEqual(pick(cal.date(from:DateComponents(year:2000,month:12,day:31))!),82)
}
for mode in [Quiz.Mode.symbol,.spot] {
    var round = Quiz(mode)
    expectEqual(Set(round.questions).count,10)
    for i in 0..<10 {
        expectEqual(round.index,i)
        expect(!round.finished,"active")
        expectEqual(Set(round.choices).count,4)
        let answer = round.target.id
        expect(round.choices.contains(answer),"answer present")
        round.choose(-1)
        round.next()
        expectEqual(round.index,i)
        expect(round.picked == nil,"ignore bad choice")
        expect(Quiz.restore(round.encoded) == round,"restore before answer")
        let wrong = round.choices.first { $0 != answer }!
        round.choose(i%2 == 0 ? answer : wrong)
        round.choose(answer)
        expectEqual(round.score,i/2+1)
        expect(Quiz.restore(round.encoded) == round,"restore after answer")
        round.next()
    }
    round.next()
    expect(round.finished && round.score == 5,"final score")
    expect(Quiz.restore(round.encoded) == round,"restore results")
    let saved = round.encoded!
    for bad in [nil, "", "{", "{}", saved.replacingOccurrences(of:"\"index\":9",with:"\"index\":400"),
                saved.replacingOccurrences(of:"\"choices\":[",with:"\"choices\":[0,")] {
        expect(Quiz.restore(bad) == nil,"reject corrupt data")
    }
}
print("Catalog, calendar, quiz and storage checks complete")

import AppKit

// Retain a 4-point inset on both sides of the 35-point glyph.
for e in elements {
    let digits = NSFont.systemFont(ofSize:10,weight:.medium,width:.compressed)
    let symbol = NSFont.systemFont(ofSize:e.id > 99 ? 11 : 12,weight:.bold,width:e.id > 99 ? .compressed : .condensed)
    let n = (String(e.id) as NSString).size(withAttributes:[.font:digits]).width.rounded(.up)
    let s = (e.symbol as NSString).size(withAttributes:[.font:symbol]).width.rounded(.up)
    expect(n+s+1 <= 27,"side glyph for " + e.symbol)
    let bounds = (e.fact as NSString).boundingRect(with:NSSize(width:500,height:500),
        options:[.usesLineFragmentOrigin,.usesFontLeading],attributes:[.font:NSFont.systemFont(ofSize:13)])
    expect(bounds.height <= 33, "quiz feedback for " + e.name)
}
