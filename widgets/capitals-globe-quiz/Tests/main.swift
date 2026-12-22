let d = Date(timeIntervalSince1970:1709251200)
let utc = TimeZone(secondsFromGMT:0)!
expect(dayNumber(d,zone:utc) == dayNumber(d.addingTimeInterval(-1),zone:utc)+1,"leap midnight")
expect(dayNumber(d,zone:utc) == dayNumber(d,zone:TimeZone(secondsFromGMT:-3600)!)+1,"zone")
expect(normalized(" SAn JOSE ") == normalized("San José") && normalized("Nuku'alofa") == normalized("Nukuʻalofa") && normalized("Washington DC") == normalized("Washington, D.C."),"parsing")
var b = ProgressBook()
b.start(3)
print(atlas[b.current].name)
let missed = b.current
b.submit("  ")
expect(b.result == nil,"blank")
b.submit("wrong")
b.next()
for _ in 0..<2 { b.submit(atlas[b.current].city); b.next() }
expect(b.current == missed,"daily review")
for r in 1...6 {
 b.select(r)
 let id = b.current
 b.submit("wrong")
 b.submit(atlas[id].city)
 expect(b.result == false,"double")
 b.next()
 for i in 0..<pool(r).count {
 expect(Set(b.options).count == 4 && b.options.contains(b.current) && atlas[b.current].region == r,"choices")
 if i == 2 { expect(id == b.current,"review") }
 b.submit(atlas[b.current].city)
 b.next()
 }
}
b.typing = true
b.draft = "We"
b.page = 6
let data = try! JSONEncoder().encode(b)
let saved = try! JSONDecoder().decode(ProgressBook.self,from:data)
expect(saved.stamps.count == 68 && saved.page == 6 && saved.draft == "We" && saved.typing && saved.queues == b.queues && saved.options == b.options,"round trip")
print("Complete",saved.stamps.count)
expect(daily(-1) != daily(0), "epoch")
var dailyBook = ProgressBook()
dailyBook.start(3)
dailyBook.draft = "Ra"
dailyBook.start(3)
expect(dailyBook.draft == "Ra", "same day")
dailyBook.start(4)
expect(dailyBook.draft.isEmpty && dailyBook.current == daily(4),"new day")
