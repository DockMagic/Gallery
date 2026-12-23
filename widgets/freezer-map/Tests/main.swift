import Foundation

let newYear = Day(2025,1,1)
let eve = Day(2024,12,31)
expect(newYear.relative(newYear) == "Today","Today is not one day old")
expect(eve.relative(newYear) == "1 day ago","Yesterday across New Year")
expect(newYear.relative(eve) == "Tomorrow","Tomorrow stays in the next year")
expect(Day(2024,12,30).relative(newYear) == "2 days ago","Two days ago uses plural")
expect(Day(2024,2,28).age(Day(2024,3,1)) == 2,"Leap year includes February 29")
expect(Day(2025,2,28).age(Day(2025,3,1)) == 1,"Non-leap February ends at 28")
expect(!Day(2025,2,29).valid && !Day(2025,4,31).valid,"Impossible dates rejected")
expect(Day(2024,1,31).adding(1,.month) == Day(2024,2,29),"Month-end clamps on leap year")
expect(Day(2025,3,9).age(Day(2025,3,10)) == 1,"Spring clock change still counts one day")
expect(Day(2026,9,28).age(Day(2026,12,24)) == 87,"Two days in September plus 31 plus 30 plus 24")
expect(units(0,"item") == "0 items" && units(1,"item") == "1 item" && units(2,"item") == "2 items","Counts use natural units")
expect(units(0,"portion") == "0 portions" && units(1,"portion") == "1 portion" && units(2,"portion") == "2 portions","Portion labels")
expect(Inventory.number("  002 \n",max:99999) == 2,"Pasted portions")
for bad in ["","  ","0","-1","2.5","2.","1 2","100000",String(repeating:"9",count:512)] {
    expect(Inventory.number(bad,max:99999) == nil,"Reject unfinished, negative, or excessive quantities")
}
var stock = Inventory()
expect(stock.oldest == nil && stock.shopping.isEmpty && stock.items.isEmpty,"No invented entries")
var bin = EntryForm(.drawer)
bin.basket = true
bin.name = "   "
expect(stock.save(bin,today:newYear) != nil,"Empty drawer name rejected")
bin.name = " Top "
expect(stock.save(bin,today:newYear) == nil && stock.bin == "Basket","Basket layout saved")
bin.name = "top"
expect(stock.save(bin,today:newYear) != nil,"Avoid confusing duplicate names")
bin.name = "Below"
expect(stock.save(bin,today:newYear) == nil,"Second basket")
var group = EntryForm(.category)
group.name = "Soup"
group.limit = "-1"
expect(stock.save(group,today:newYear) != nil,"Negative quality limit")
group.limit = "0"
expect(stock.save(group,today:newYear) != nil,"Zero is not a limit")
group.limit = " 1 "
expect(stock.save(group,today:newYear) == nil,"Optional quality limit")
var form = EntryForm(.item)
form.name = "  Pea   soup "
form.quantity = "2"
form.category = stock.categories.last?.id
form.frozen = eve
expect(stock.save(form,today:newYear) != nil,"No drawer selected")
form.drawer = stock.drawers.first?.id
form.frozen = Day(2025,1,2)
expect(stock.save(form,today:newYear) != nil,"Future date rejected")
form.frozen = eve
expect(stock.save(form,today:newYear) == nil,"New item")
let first = stock.items[0]
expect(first.name == "Pea soup" && !stock.flagged(first,today:newYear),"Age equal to the limit stays unflagged")
expect(stock.flagged(first,today:Day(2025,1,2)),"Strictly older than one day is flagged")
expect(stock.shopping.isEmpty,"Two portions are enough")
form.name = "Peas"
form.quantity = "1"
form.frozen = Day(2024,11,30)
form.drawer = stock.drawers.last?.id
expect(stock.save(form,today:newYear) == nil,"Add an older item later")
expect(stock.oldest?.name == "Peas" && stock.matching().first?.name == "Peas","Oldest first")
expect(stock.matching("  bELOW ").count == 1 && stock.matching("soup").count == 2,"Find by basket or category")
expect(stock.copyText == "Peas — 1 portion left","Shopping text for single portion")
let moment = ContinuousClock.now
var trial = stock
let soupTake = trial.take(first.id,now:moment)
expect(soupTake?.message == "Took one Pea soup","Take confirmation names the food")
let peasID = stock.items[1].id
let peasTake = trial.take(peasID,now:moment)
expect(trial.copyText.contains("Peas — Out of stock"),"Taking the last portion updates shopping")
if let soupTake, let peasTake {
    var expired = trial
    expect(!expired.undo(soupTake,now:moment.advanced(by:.seconds(10))),"Undo expires at ten seconds")
    expect(!expired.undo(peasTake,now:moment.advanced(by:.seconds(86400))) && expired == trial,"A stale action cannot bring back finished food")
    expect(trial.undo(soupTake,now:moment.advanced(by:.milliseconds(9999))),"Undo is available just before the deadline")
    expect(trial.items == [first] && trial.copyText == "Peas — Out of stock","Only the specified portion is restored")
    expect(!trial.undo(soupTake,now:moment),"The same portion cannot be restored twice")
    expect(trial.undo(peasTake,now:moment.advanced(by:.seconds(2))) && trial == stock,"Last portion returns to its position and clears its shopping entry")
    var rapidTakes = stock
    _ = rapidTakes.take(first.id,now:moment)
    if let newest = rapidTakes.take(first.id,now:moment.advanced(by:.seconds(8))) {
        expect(newest.id != soupTake.id && rapidTakes.undo(newest,now:moment.advanced(by:.seconds(12))),"Each new take gets a fresh ten seconds")
        expect(rapidTakes.items.first?.portions == 1 && rapidTakes.items.last?.id == peasID,"Undo of two quick takes restores only the last portion in order")
    } else { expect(false,"Second take creates its own undo") }
} else { expect(false,"Taking a portion creates a temporary undo") }
expect(units(8,"item") == "8 items","Eight items retain the full count on a six-packet bin")
stock.take(first.id)
expect(stock.shopping.count == 2 && stock.items[0].portions == 1,"Take one")
var edit = EntryForm(stock.items[1])
edit.name = "PEA SOUP"
expect(stock.save(edit,today:newYear) == nil && stock.shopping.isEmpty,"Combine same food in different baskets")
edit.drawer = first.drawer
expect(stock.save(edit,today:newYear) == nil && stock.matching(drawer:first.drawer).count == 2,"Move between baskets")
expect(stock.delete(EntryForm(stock.drawers[0])) != nil,"Protect occupied basket")
expect(stock.delete(EntryForm(stock.categories[stock.categories.count-1])) != nil,"Protect used category")
stock.take(first.id)
expect(stock.shopping.count == 1 && stock.items.count == 1,"One remaining entry")
let last = stock.items[0]
stock.take(last.id)
stock.take(last.id)
expect(stock.oldest == nil && stock.copyText == "PEA SOUP — Out of stock","Last portion leaves tile and joins list once")
expect(stock.save(form,today:newYear) == nil,"Can add again")
expect(stock.delete(EntryForm(stock.items[0])) == nil && stock.items.isEmpty,"Delete item")
expect(stock.delete(EntryForm(stock.drawers[0])) == nil,"Delete empty basket")
expect(stock.delete(EntryForm(stock.categories[stock.categories.count-1])) == nil,"Delete unused category")
var keep = stock
form.category = stock.categories.first?.id
expect(keep.save(form,today:newYear) == nil,"Add record for persistence")
var move = EntryForm(.drawer)
move.position = 0
move.name = "Left basket"
expect(keep.save(move,today:newYear) == nil && keep.drawers.first?.name == "Left basket","Place a basket first on the map")
expect(keep.drawerName(keep.items[0].drawer) == "Below","Reordering keeps the item's basket")
var rename = EntryForm(keep.drawers[0])
rename.name = "Back"
rename.position = 1
expect(keep.save(rename,today:newYear) == nil && keep.drawers.last?.name == "Back","Move and rename an existing basket")
keep.draft = form
keep.draft?.quantity = ""
let legacy = """
{"version":1,"items":[],"drawers":[],"categories":[{"name":"General","id":"10000000-0000-0000-0000-000000000001"}]}
"""
let migrated = try? Inventory.read(legacy)
expect(migrated?.version == 2 && migrated?.categories.first?.name == "General","Read older data without optional fields")
expect((try? Inventory.read(legacy.replacingOccurrences(of:"\"version\":1",with:"\"version\":3"))) == nil,"Never downgrade an unknown format")
var disk: String?
var writes = 0
let writer = ColdStore(get:{disk},put:{disk = $0; writes += 1})
expect(!writer.commit(keep) && writes == 0,"No writes before initial read")
await writer.load()
expect(writer.commit(keep),"Save current data")
while writer.busy { await Task.yield() }
expect(writes == 1 && disk != nil,"Storage received a snapshot")
let reader = ColdStore(get:{disk},put:{_ in writes += 1})
await reader.load()
expect(reader.phase == .ready && reader.state == keep,"Read back basket, food, history, category and unfinished draft")
let broken = ColdStore(get:{"{broken"},put:{_ in writes += 1})
await broken.load()
expect(broken.phase == .failed && !broken.commit(keep) && writes == 1,"Read failure locks writes")
let flaky = ColdStore(get:{disk},put:{_ in throw Inventory.Problem.full})
await flaky.load()
expect(flaky.commit(keep),"Attempt a write after a good read")
while flaky.busy { await Task.yield() }
expect(flaky.warning != nil && flaky.canRetry && flaky.state == keep,"Save failure keeps pending changes")
var lastWrite: String?
let rapid = ColdStore(get:{nil},put:{ value in await Task.yield(); lastWrite = value })
await rapid.load()
var revised = keep
revised.draft?.quantity = "12"
expect(rapid.commit(keep) && rapid.commit(revised),"Accept rapid changes")
while rapid.busy { await Task.yield() }
let result = try? Inventory.read(lastWrite)
expect(result == revised,"Latest draft wins even when an earlier write was delayed")

