import Foundation

let today = 20240228
var shelf = Shelf()
expect(shelf.dishes.isEmpty && shelf.totals(today) == (0, 0), "First run starts empty")
expect(!shelf.add(today), "Missing draft")
shelf.draft = "   \t"
expect(!shelf.add(today), "Whitespace alone is invalid")
shelf.draft = "  Soup 🍲  "
shelf.keeps = Int.max
expect(!shelf.add(today), "Reject huge durations before date arithmetic")
shelf.keeps = 0
expect(!shelf.add(today), "Reject zero days")
shelf.keeps = nil
shelf.cooked = 20240229
expect(!shelf.add(today), "Cannot cook in the future")
shelf.cooked = 20240230
expect(!shelf.add(20240301), "Reject impossible calendar dates")
expect(shelf.dishes.isEmpty && shelf.draft == "  Soup 🍲  ", "Invalid input preserves the draft")
shelf.cooked = nil
expect(shelf.add(today), "Add a dish with defaults")
expect(shelf.draft == nil, "Successful add clears draft")

if let soup = shelf.dishes.first, let midnight = dateOf(20240301) {
    expect(soup.name == "Soup 🍲", "Trim edges and preserve Unicode")
    expect(soup.days == 3 && soup.due == 20240302, "Three days across leap day")
    let before = midnight.addingTimeInterval(-1)
    expect(soup.label(day(before)) == "2 days", "One second before March")
    expect(soup.label(day(midnight)) == "1 day", "Countdown changes at local midnight")
    expect(soup.label(20240302) == "Today", "Last day")
    expect(soup.label(20240303) == "Past due", "Expired")
    let alarm = soup.alarm(midnight)
    expect(alarm.map { day($0) } == soup.due, "Reminder falls on last day")
    expect(alarm.map { cal.component(.hour, from: $0) } == 9, "Morning reminder")
    if let expired = dateOf(20240303) {
        expect(soup.alarm(expired) == nil, "No reminder after expiry")
        expect(soup.alarm(expired.addingTimeInterval(-30)) == nil, "Late request cannot spill into tomorrow")
    } else { expect(false, "Construct expiry date") }

    shelf.draft = "Rice"
    shelf.keeps = 1
    expect(shelf.add(today), "Minimum duration")
    expect(shelf.dishes.first?.name == "Rice", "Earlier deadline goes first")
    shelf.finish(soup.id, waste: false, today: today)
    shelf.finish(soup.id, waste: true, today: today)
    expect(shelf.totals(today) == (1, 0), "Finishing twice counts once")
} else { expect(false, "Expected soup and local midnight") }

if let rice = shelf.dishes.first {
    shelf.finish(rice.id, waste: true, today: 20240229)
}
expect(shelf.dishes.isEmpty && shelf.totals(20240229) == (1, 1), "Last dish counted as waste")
expect(shelf.totals(20240301) == (0, 0), "New month starts at zero")
expect(shifted(20241231, 1) == 20250101, "Year rollover")

shelf.draft = String(repeating: "x", count: 1025)
expect(!shelf.add(today), "Reject oversized name")
shelf.draft = String(repeating: "🍲", count: 256)
shelf.keeps = 30
expect(shelf.add(today), "Accept exactly 1024 UTF-8 bytes and 30 days")
shelf.draft = "Draft"
shelf.cooked = 20240227
shelf.keeps = 4
let restored = try Shelf.read(shelf.encode())
expect(restored.draft == "Draft" && restored.cooked == 20240227 && restored.keeps == 4, "Restore all draft fields")
expect(restored.dishes.first?.id == shelf.dishes.first?.id && restored.dishes.first?.due == 20240329, "Restore identity and deadline")
expect(restored.totals(today) == (1, 1), "Restore monthly counts")
var nextMonth = restored
if let dish = restored.dishes.first {
    nextMonth.finish(dish.id, waste: false, today: 20240301)
}
expect(nextMonth.totals(20240301) == (1, 0), "First March action resets both February counters")

let legacy = try Shelf.read(#"[{"id":"00000000-0000-0000-0000-000000000001","name":"Beans","cooked":20240430,"days":2}]"#)
expect(legacy.dishes.first?.due == 20240502, "Read an earlier array without reminder fields")
expect((try? Shelf.read("{")) == nil, "Reject truncated storage")
expect((try? Shelf.read(#"{"dishes":[],"version":99}"#)) == nil, "Reject unsupported versions")
expect((try? Shelf.read(#"{"dishes":[],"saved":-1}"#)) == nil, "Reject negative saved counts")

var full = Shelf(dishes: (1...199).map { Dish(name: "Dish \($0)", cooked: today, days: 3) })
full.draft = "Last space"
expect(full.add(today), "Accept dish 200")
full.draft = "Extra"
expect(!full.add(today) && full.dishes.count == 200 && full.draft == "Extra", "Full shelf preserves entries and draft")
