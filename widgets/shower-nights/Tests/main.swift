import Foundation

let nights = Peak.list(2026)
expect(nights.count == 9, "nine showers")
expect(nights.map(\.rate) == [80,18,50,25,100,20,15,150,10], "IMO 2026 table 5 ideal rates")
expect(nights.map(\.name) == ["Quadrantids","Lyrids","Eta Aquariids","S. Delta Aquariids","Perseids","Orionids","Leonids","Geminids","Ursids"], "calendar order")
let dates = [(1,3),(4,22),(5,6),(7,31),(8,13),(10,21),(11,17),(12,14),(12,22)]
for (p,d) in zip(nights,dates) {
    let maximum = cal.date(from:DateComponents(year:2026,month:d.0,day:d.1)) ?? .distantPast
    let offset = cal.dateComponents([.day],from:maximum,to:p.evening).day ?? 100
    expect((-2...1).contains(offset),"IMO maximum near local evening for "+p.name)
}
func illumination(_ iso:String)->Double {
    let t = ISO8601DateFormatter().date(from:iso) ?? .distantPast
    return (1-sine(phase(t)+90))/2
}
expect(illumination("2026-08-12T17:37:00Z")<0.005,"USNO August new moon")
expect(illumination("2026-08-28T04:18:00Z")>0.995,"USNO August full moon")
expect(abs(illumination("2026-08-20T02:46:00Z")-0.5)<0.012,"USNO first quarter")
expect(abs(illumination("2026-08-06T02:21:00Z")-0.5)<0.012,"USNO last quarter")
expect(grade(0.24999)=="Great","below quarter")
expect(grade(0.25)=="Fair","quarter boundary")
expect(grade(0.59999)=="Fair","below sixty")
expect(grade(0.6)=="Washed out","sixty boundary")
let dec = cal.date(from:DateComponents(year:2026,month:12,day:31,hour:23,minute:59)) ?? .distantPast
expect(Peak.next(dec)?.id == "2027-Quadrantids","year rollover")
let first = nights.first
let midnight = first?.evening ?? .distantPast
expect(first?.countdown(midnight)=="Tonight","midnight")
expect(first?.countdown(midnight.addingTimeInterval(-1))=="1 day","just before midnight")
expect(Peak.next(midnight.addingTimeInterval(3600))?.name=="Quadrantids","still tonight")
expect(cal.component(.hour,from:first?.time(12) ?? .distantPast)==20,"8 pm")
expect(cal.component(.minute,from:first?.time(27) ?? .distantPast)==45,"last quarter hour")
expect(countValue(" 000 ")==0,"observed none")
expect(countValue("-1")==nil,"negative")
expect(countValue("2.5")==nil,"fractional")
expect(countValue("")==nil,"blank")
expect(countValue("999999999")==999999999,"limit")
expect(countValue("1000000000")==nil,"over limit")
expect(countValue(String(repeating:"9",count:2000))==nil,"overflow")
let original = Book(notes:["2026-Lyrids":Note(count:12,alarm:dec,draft:"13")])
let saved = try? original.encoded()
let restored = try? Book.read(saved)
expect(restored == original,"save and reopen count, alert and draft")
expect((try? Book.read(nil)) == Book(),"new journal")
expect((try? Book.read("{")) == nil,"corrupt storage")
expect((try? Book.read("{\"2025-Lyrids\":7}"))?.notes["2025-Lyrids"]?.count==7,"legacy")
expect((try? Book.read("{\"version\":2,\"notes\":{}}"))==nil,"protect future format")
expect(nights.map(\.radiant) == ["Boötes","Lyra","Aquarius","Aquarius","Perseus","Orion","Leo","Gemini","Ursa Minor"],"radiant names")
expect(nights.sorted{$0.rate<$1.rate}.map(\.radius) == nights.map(\.radius).sorted(),"larger stars for higher rates")
expect(flight(0,0)==0 && flight(0.3,4)==0,"staggered start")
expect(abs(flight(0.3,0)-0.5)<0.001,"first meteor halfway")
expect((0..<5).allSatisfy{flight(1,$0)==1},"five meteors at rest after one second")
let july = cal.date(from:DateComponents(year:2024,month:7,day:2)) ?? .distantPast
expect(abs(yearAngle(july)-Double.pi)<0.00001,"leap year midpoint")
