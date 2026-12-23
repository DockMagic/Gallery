import Foundation
var checks = 0
func check(_ value:Bool,_ name:String) {
    expect(value,name)
    checks += 1
}
var j = Journal()
check(j.today(1) == nil,"no selection")
j.language = "Spanish"
check(j.today(1,deck:[]) == nil,"empty")
check(Set(Word.deck.map(\.term)).count == Word.deck.count,"unique keys")
for w in Word.deck {
    check(Set(w.choices).count == 3 && w.choices.contains(w.truth),"three answers")
}
j.prepare(1)
if let w = j.today(1) {
    check(w.truth == "success","first")
    j.guess(w,"x",1)
    check(j.records?[w.term]?.answer == nil,"invalid")
    j.guess(w,w.trap,1)
    j.guess(w,w.truth,1)
    check(j.records?[w.term]?.answer == w.trap,"locked")
    j.notes?[w.term] = "¡Éxito!"
    let loaded = try Journal.decode(j.encode())
    check(loaded.notes?[w.term] == "¡Éxito!" && loaded.records?[w.term]?.answer == w.trap,"round trip")
    check(loaded.today(2)?.truth == "pregnant","next")
    check(loaded.today(3)?.term == w.term,"review")
    j.language = "German"
    check(j.today(1)?.truth == "poison","separate")
    j.language = "Spanish"
    j.prepare(3)
    j.guess(w,w.truth,3)
    check(j.today(5)?.term != w.term,"correct waits")
    j.records?[w.term] = Entry(day:Int.min,answer:w.trap)
    check(j.today(Int.max)?.term == w.term,"extreme dates")
}
check(Journal.limit(String(repeating:"á",count:5000)).count == 240,"limit")
check(Journal.limit(String(repeating:"👩‍🚀",count:500)).utf8.count <= 960,"bytes")
check((try? Journal.decode("bad")) == nil,"bad data")
check((try? Journal.decode(#"{"version":99}"#)) == nil,"future")
let old = try Journal.decode(#"{"language":"French"}"#)
check(old.today(3)?.truth == "bookshop","legacy")
var cal = Calendar(identifier:.gregorian)
if let zone = TimeZone(identifier:"America/New_York"){cal.timeZone = zone}
for month in [2,3,12] {
    if let end = cal.date(from:DateComponents(year:2024,month:month,day:month == 2 ? 29 : month == 3 ? 10 : 31,hour:23,minute:59)),
       let start = cal.date(byAdding:.minute,value:1,to:end) {
        check(Journal.day(start,calendar:cal) == Journal.day(end,calendar:cal)+1,"midnight")
    }
}
print(checks,"checks run")
