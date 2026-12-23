import Foundation

let empty = try Trip.read(nil)
expect(!empty.ready && empty.owned.isEmpty && !empty.fits,"First run")
expect(Country.all.count == 42 && Set(Country.all.map(\.id)).count == 42,"Unique countries")
expect(Country.all.allSatisfy { !$0.types.isEmpty && (100...240).contains($0.volts) },"Valid supplies")
expect(Trip.accepts("A","B") && !Trip.accepts("B","A"),"Ground pin")
expect(Trip.accepts("C","J") && Trip.accepts("C","F") && Trip.accepts("C","E"),"Europlug")
expect(!Trip.accepts("F","J") && !Trip.accepts("G","I"),"Different pin layouts")
expect(!Trip.accepts("","") && !Trip.accepts("X","X"),"Unknown type")
var t = try Trip.read(#"{"home":"United States","destination":"Japan"}"#)
expect(t.fits && t.socket == "B" && t.plug == "A","Older record defaults")
expect(t.warning?.contains("100 V · 50/60 Hz") == true,"Regional frequency")
t.destination = "United Kingdom"
t.normalize()
expect(!t.fits && t.socket == "G","New destination")
t.toggle("G")
t.toggle("G")
expect(t.owned.isEmpty,"Remove last")
for l in Country.letters { t.toggle(l) }
t.toggle("123")
expect(t.owned == Country.letters,"Bounded inventory")
let saved = try t.encoded()
let restored = try Trip.read(saved)
expect(restored == t,"Round trip")
let bad = try Trip.read(#"{"home":"?","plug":"123","adapters":["G","G","ZZ"]}"#)
expect(bad.home == nil && bad.plug == nil && bad.owned == ["G"],"Invalid saved choices")
expect((try? Trip.read("{")) == nil,"Truncated JSON")
expect((try? Trip.read("{\"home\":" + String(repeating:"9",count:2000) + "}")) == nil,"Oversize numeric input")
var same = Trip(home:"Germany",destination:"South Korea")
same.normalize()
expect(same.fits && same.warning?.hasPrefix("Frequency differs") == true,"Frequency only")
same.destination = "France"
same.normalize()
expect(same.warning?.hasPrefix("Supply matches") == true,"Matching supply")
var voltage = Trip(home:"Canada",destination:"Mexico")
voltage.normalize()
expect(voltage.fits && voltage.warning?.hasPrefix("Voltage differs") == true,"Voltage only despite physical fit")
expect(restored.warning?.hasPrefix("Voltage and frequency differ") == true,"Both supply ratings differ")
var partial = Trip(home:"Australia")
partial.normalize()
expect(partial.plug == "I" && !partial.ready && partial.warning == nil,"No verdict before destination")
let manual = try Trip.read(#"{"home":"Canada","destination":"Japan","plug":"B","socket":"A","adapters":[]}"#)
expect(!manual.fits && manual.socket == "A","Keep an explicitly chosen incompatible outlet")
let manualSaved = try manual.encoded()
let manualAgain = try Trip.read(manualSaved)
expect(manualAgain == manual,"Manual overrides survive reopening")
expect(Country.letters.count == 11,"Inventory capacity")
for letter in Country.letters {
    expect(Trip.accepts(letter,letter),"Matching type \(letter)")
}

// Trips have no expiry. Older records with date metadata should retain
// the same choices on either side of midnight, including month boundaries.
var calendar = Calendar(identifier:.gregorian)
calendar.timeZone = TimeZone(secondsFromGMT:0) ?? calendar.timeZone
for (y,m,d,ny,nm,nd) in [(2025,1,15,2025,1,16),(2024,2,29,2024,3,1),
                          (2025,4,30,2025,5,1),(2025,12,31,2026,1,1)] {
    guard let end = calendar.date(from:DateComponents(year:y,month:m,day:d,hour:23,minute:59)),
          let next = calendar.date(byAdding:.minute,value:1,to:end),
          var record = try JSONSerialization.jsonObject(with:Data(saved.utf8)) as? [String:Any] else {
        expect(false,"Build date fixture")
        continue
    }
    let parts = calendar.dateComponents([.year,.month,.day,.hour,.minute],from:next)
    expect(parts.year == ny && parts.month == nm && parts.day == nd && parts.hour == 0 && parts.minute == 0,"Midnight after \(y)-\(m)-\(d)")
    for instant in [end,next] {
        record["savedAt"] = instant.timeIntervalSince1970
        let data = try JSONSerialization.data(withJSONObject:record)
        let after = try Trip.read(String(decoding:data,as:UTF8.self))
        expect(after == restored && after.warning == restored.warning,"Dated record retains inventory and verdict at \(instant)")
    }
}
for h in Country.all {
    for d in Country.all {
        var pair = Trip(home:h.id,destination:d.id)
        pair.normalize()
        expect(pair.ready && pair.plug == h.types.first && d.types.contains(pair.socket ?? "") &&
               pair.fits == d.types.contains(where: { Trip.accepts(h.types.first ?? "",$0) }) &&
               pair.warning?.contains(d.supply) == true,"Default outlet and supply for \(h.id) to \(d.id)")
    }
}

expect(Trip.accepts("C","L") && !Trip.accepts("L","C"),"Europlug fits Italian 10 A outlet in one direction")
let italy = try Trip.read(#"{"home":"France","destination":"Italy","plug":"C","socket":"L"}"#)
expect(italy.socket == "L" && italy.fits,"Explicit Italian Type L selection")
expect(Country.all.allSatisfy { $0.shortName.count == 2 },"Compact destination labels")
expect(Contact.layout("G").count == 3 && Contact.layout("G").allSatisfy { !$0.round },"British rectangular prongs")
expect(Contact.layout("B").filter { $0.round }.count == 1,"American earth pin")
expect(Contact.layout("I").map(\.angle) == [30,-30,0],"Australian blade angles")
for letter in ["C","E","F"] {
    let pins = Contact.layout(letter)
    expect(pins.count == 2 && pins.allSatisfy { $0.round },"Round pins for "+letter)
}
for plug in Country.letters {
    for socket in Country.letters where Trip.accepts(plug,socket) {
        let pins = Contact.layout(plug)
        let slots = Contact.layout(socket)
        let shift = (slots.first?.y ?? 0) - (pins.first?.y ?? 0)
        expect(!pins.isEmpty && pins.allSatisfy { p in slots.contains { $0.x == p.x && $0.y == p.y+shift && $0.angle == p.angle && $0.round == p.round } },"Pin alignment "+plug+" into "+socket)
    }
}
