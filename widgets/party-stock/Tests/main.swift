import Foundation

var p = Party(day:PartyDay(year:2028,month:2,day:29))
expect(p.rows.isEmpty && p.issue != nil,"No guests produce no list")
expect(PartyBook().active == nil,"New book starts empty")
p[.adults] = "10"
p[.children] = "3"
p[.hours] = "3"
// 2 + 1 + 1 drinks each. Adults have 16 soft, 12 wine, 12 beer.
// Children add 12 soft. 28/6 bottles, 12/5 wine, 6.5/2 ice, 13*3*5 bites.
expect(p.rows.map(\.count) == [5,3,12,4,195],"Mixed party, normal day, round up each package")
expect(p.rows.first?.detail == "28 servings · 6 per bottle","Children get soft drinks only")
expect(p.rows.first(where:{$0.item == .ice})?.detail == "6.5 kg · 2 kg per bag","Half a kilo each")
expect(p.left == 5,"Count shopping rows, not individual pieces")
p.hot = true
p.meal = true
expect(p.rows.map(\.count) == [5,3,12,7,65],"Hot day 13 kg and only one hour of bites")
p[.mealHours] = "2"
p[.bites] = "6"
expect(p.rows.last?.count == 156,"Two hours at six pieces per guest")
p[.hours] = "1"
expect(p.rows.map(\.count) == [3,2,6,7,78],"First hour only, cap snack hours at actual length")
p[.adults] = "0"
expect(p.rows.map(\.item) == [.soft,.ice,.food],"Children never add alcohol")
expect(p.rows.map(\.count) == [1,2,18],"Six soft drinks fit a single bottle")
p[.adults] = "5"
p[.children] = "0"
p[.wine] = "100"
expect(p.rows.isEmpty && p.issue != nil,"Reject invalid adult percentages")
p[.soft] = "0"
p[.beer] = "0"
expect(p.rows.first?.quantity == "2 bottles","Ten glasses make two bottles of wine")
p[.glasses] = "4"
p[.hotIce] = "1,5"
p[.bag] = "2.5"
expect(p.rows.map(\.count) == [3,3,30],"Custom bottle yield, 7.5 kg in 2.5 kg bags")
p[.hours] = "2"
p[.first] = "1"
p[.next] = "2"
expect(p.rows.first?.count == 4,"Five adults times three drinks at four glasses per bottle")
p[.bag] = "0"
expect(p.rows.isEmpty && p.invalid == .bag,"No division by zero")
p[.bag] = "2"
expect(Field.soft.parse("-1") == nil && Field.wine.parse("101") == nil,"Share limits")
expect(Field.adults.parse("99999") == 99999 && Field.adults.parse("100000") == nil,"Guest range")
expect(Field.children.parse(String(repeating:"9",count:5000)) == nil,"Oversized guest value")
expect(Field.hours.parse("0") == nil && Field.hours.parse("169") == nil,"Duration outside range")
expect(Field.hours.parse("1.5") == nil && Field.hours.parse("") == nil,"Whole hours only")
expect(Field.coolIce.parse("0.01") == nil && Field.hotIce.parse("NaN") == nil,"Invalid weights")
expect(Field.bag.parse(" 0.5 ") == 5 && Field.bag.parse(".") == nil,"Tenths and unfilled decimal")
expect(Field.softBottle.parse("1e9") == nil,"Reject exponents")
expect(roundUp(Int.max,2) == Int.max/2+1,"Ceiling arithmetic avoids overflow")
var big = Party()
big[.adults] = "99999"
big[.children] = "99999"
big[.first] = "99"
big[.next] = "99"
big[.hours] = "168"
big[.bites] = "99"
big[.bag] = "0.1"
big[.coolIce] = "99.9"
expect(big.rows.last?.count == 3326366736,"Maximum guest hours at 99 pieces each")
expect(big.rows.first(where:{$0.item == .ice})?.count == 199798002,"Maximum bag count")
// 388,076,120 soft bottles + 99,791,003 wine + 498,955,011 beer.
let art = StockArt(big)
expect(art.total == 986822134 && art.bottles(7).count == 7 && Set(art.bottles(7)).count == 3,"Bound drawing work, retain total and all varieties")
if let wine = p.rows.first { p.tick(wine) }
expect(p.left == 2 && StockArt(p).total == 0,"Tick removes outstanding wine from count and tub")
p[.adults] = "6"
expect(p.left == 3,"Outgrowing a purchase reopens the row")
expect(p.rows.first?.quantity == "1 more bottle" && StockArt(p).total == 1,"Subtract four purchased bottles from five now needed")
expect(p.rows.first?.breakdown == "4 bought · 5 needed in total","Show the prior purchase when more is needed")
p[.adults] = "5"
for row in p.rows where !row.done { p.tick(row) }
expect(p.left == 0 && StockArt(p).ice == 0,"All bought, tub emptied")
if let row = p.rows.last { p.tick(row) }
expect(p.left == 1,"Uncheck a purchase")
let jan = PartyDay(year:2028,month:1,day:31)
expect(jan.shifted(1) == p.day,"Leap February clamps month end")
expect(p.day.shifted(12).day == 28,"Leap day next year")
expect(jan.shifted(-1) == PartyDay(year:2027,month:12,day:31),"Cross January boundary")
expect(!PartyDay(year:2027,month:2,day:29).valid,"Reject nonexistent February date")
expect(PartyDay(year:2027,month:6,day:19).offset == 1,"June 2027 opens on Tuesday")
var utc = Calendar(identifier:.gregorian)
if let zone = TimeZone(secondsFromGMT:0) { utc.timeZone = zone }
let midnight = Date(timeIntervalSince1970:1704067200)
expect(PartyDay.local(midnight,in:utc) == PartyDay(year:2024,month:1,day:1),"Midnight starts January")
expect(PartyDay.local(midnight.addingTimeInterval(-1),in:utc) < PartyDay.local(midnight,in:utc),"Prior day is overdue at midnight")

p.notes = "Two bottles spare\nLess ice next time."
p.finished = true
let next = p.repeatPlan(today:jan)
expect(next.inputs == p.inputs && next.day == jan && next.notes.isEmpty && next.bought.isEmpty && next.id != p.id,"Copy settings without old purchases or notes")
let original = PartyBook(parties:[next,p])
var disk: String?
let writer = PartyStore(read:{disk},write:{ disk = $0 })
writer.change { $0 = original }
expect(writer.book.parties.isEmpty && disk == nil,"No change before the first read")
await writer.load()
writer.change { $0 = original }
await writer.flush()
expect(disk != nil,"Save to injected local storage")
let reader = PartyStore(read:{disk},write:{disk = $0})
await reader.load()
expect(reader.phase == .ready && reader.book == original,"Reopen saved data including checks, rules, history and notes")
reader.change { $0.parties.removeAll(where:{!$0.archived}) }
await reader.flush()
expect(reader.book.active == nil && reader.book.parties == [p],"Deleted and finished parties leave tile")
let legacy = #"[{"id":"1302D711-C3F4-492F-9688-D4FF13141AB3","day":{"year":2025,"month":12,"day":31},"inputs":{"adults":"4"},"hot":false,"meal":false,"bought":{},"notes":"old"}]"#
let prior = try? PartyBook.read(legacy)
expect(prior?.active?.guests == 4 && prior?.active?[.glasses] == "5","Migrate a list missing finish flag and new rule keys")
expect((try? PartyBook.read(#"{"version":9,"parties":[]}"#)) == nil,"Future schema stays untouched")
var writes = 0
let broken = PartyStore(read:{"bad data"},write:{_ in writes += 1})
await broken.load()
broken.change { $0 = original }
await broken.flush()
expect(broken.phase == .failed && writes == 0,"Read failure blocks writes")
var unavailable = true
let flaky = PartyStore(read:{nil},write:{ value in
    if unavailable { throw StorageProblem.full }
    disk = value
})
await flaky.load()
flaky.change { $0 = original }
await flaky.flush()
expect(flaky.errorText != nil && flaky.book == original,"Failed write keeps unsaved changes")
unavailable = false
await flaky.flush()
let recovered = try? PartyBook.read(disk)
expect(recovered == original && flaky.errorText == nil,"Retry saves pending data")


let start = Settle(t:0)
let impact = Settle(t:0.55)
let settled = Settle(t:1)
expect(start.travel == -39 && impact.travel == 0 && start.rock == 12,"Bottle bases drop 39 design points and rotate 12 degrees")
expect(Settle(t:0.68).travel > 6 && Settle(t:0.68).rock < -7,"Impact passes rest height and rocks the other way")
expect(abs(settled.travel) < 0.001 && abs(settled.rock) < 0.001 && settled.scale == 1,"Bottle travel, rotation and scale settle")
expect(start.fill(from:0,to:8) == 0 && settled.fill(from:8,to:0) == 0,"Ice enters and leaves the tub")
let finalLevel = settled.fill(from:0,to:8)
expect(finalLevel > 23 && Settle(t:0.67).fill(from:0,to:8) > finalLevel+2,"Ice rises, overshoots, and settles")
expect(Settle(t:0.86).fill(from:0,to:8) == finalLevel,"Ice stops after six tenths of a second")

// 12 adults at 4 drinks each, plus 4 children. 36 soft servings
// make 6 bottles. With the wine bought, 15 beers bring the total to 21.
var partyList = Party()
partyList[.adults] = "12"
partyList[.children] = "4"
for row in partyList.rows where row.item == .wine || row.item == .food { partyList.tick(row) }
let tub = StockArt(partyList)
expect(tub.bottleLabel(compact:false) == "21 bottles", "Tub names the full remaining bottle count")
expect(tub.bottleLabel(compact:true) == "21", "Small tubs retain the same total")
expect([3,5,7].allSatisfy { tub.bottles($0).count == $0 && tub.total == 21 }, "Drawing capacity does not change the total")
partyList.bought[Supply.beer.rawValue] = 15
partyList.bought[Supply.soft.rawValue] = 5
expect(StockArt(partyList).bottleLabel(compact:false) == "1 bottle","Singular label includes the bottle drawn")
partyList.bought[Supply.soft.rawValue] = 6
expect(StockArt(partyList).bottleLabel(compact:false) == "0 bottles","No bottles outstanding when only ice remains")
expect(StockArt().bottleLabel(compact:true) == nil && StockArt(Party()).bottleLabel(compact:false) == nil,"No count before a list exists")

var recent = Party()
recent.finished = true
recent.notes = "Three bags left."
let fresh = Party()
var history = PartyBook(parties:[fresh,recent,p])
expect(history.lastNote(for:fresh) == "Three bags left.","A fresh plan shows the latest finished party's note")
expect(PartyBook().lastNote(for:fresh) == nil,"No example note on first run")
expect(history.lastNote(for:p) == nil,"Past parties do not show a different party's note")
history.parties[0] = next
expect(history.lastNote(for:next) == p.notes && next.notes.isEmpty,"Reusing an older party shows its note separately")
let historyRoundTrip = try? PartyBook.read(history.saved())
expect(historyRoundTrip?.lastNote(for:next) == p.notes,"Remember the chosen party after a restart")
history.parties[2].notes = "Less wine."
expect(history.lastNote(for:next) == "Less wine.","Edits to a previous note carry through")
history.parties[2].notes = "  \n "
expect(history.lastNote(for:next) == nil,"No empty note panel")
history.parties.removeLast()
expect(history.lastNote(for:next) == nil,"Deleting the reused record removes its note")
