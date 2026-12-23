import Foundation

var empty = Book()
empty.wear(UUID())
empty.reverse()
expect(empty.items.isEmpty && empty.undo == nil, "Unknown wear and undo leave an empty wardrobe alone")
expect(empty.ranked(true) == nil && empty.ranked(false) == nil, "No winners in an empty wardrobe")

var draft = Draft()
expect(draft.piece() == nil, "Blank draft cannot be saved")
draft.name = "  Jacket  "
expect(draft.piece() == nil, "Price is required")
draft.price = "12.50"
expect(draft.piece()?.net == 1250, "Blank repairs and resale default to zero")
draft.repair = "2.50"
draft.resale = "5"
let jacket = draft.piece() ?? Piece(name: "", kind: 0, bought: Day(), price: 0, repair: 0, resale: 0, goal: 1)
expect(jacket.name == "Jacket", "Trim surrounding whitespace")
expect(jacket.net == 1000, "Add repairs and subtract resale in cents")
expect(jacket.rate == nil && jacket.value == "Unworn", "Zero uses have no cost per use")
expect(jacket.remaining == 11, "Ten units require eleven wears to get below one")

var book = Book(items: [jacket])
for _ in 0..<10 { book.wear(jacket.id) }
expect(book.items.first?.value == "1", "Whole amounts omit decimals")
expect(book.items.first?.remaining == 1, "Matching the target exactly is insufficient")
book.wear(jacket.id)
expect(book.items.first?.remaining == 0, "Eleventh use meets the target")
expect(book.items.first?.value == "0.91", "Round the displayed cost to the nearest cent")
book.reverse()
expect(book.items.first?.uses == 10 && book.undo == nil, "Undo a single wear")
var capped = jacket
capped.uses = 1_000_000_000
var full = Book(items: [capped])
full.wear(capped.id)
expect(full.items.first?.uses == 1_000_000_000 && full.undo == nil, "Use cap prevents extra wears")

expect(cents("999999999999.99") == 99_999_999_999_999, "Maximum amount")
expect(cents("1000000000000") == nil, "Reject one cent over the maximum")
for bad in [" ", "1e9", "-1", "NaN", "0.001", "3..4", "1,23,456", String(repeating: "9", count: 999)] {
    expect(cents(bad, decimal: ".") == nil, "Reject malformed or oversized amount \(bad.prefix(12))")
}
expect(cents("1.500", decimal: ",") == 150000, "Period grouping")
expect(cents("1.234,50", decimal: ",") == 123450, "Comma decimal")
expect(money(-5) == "−0.05" && money(120) == "1.20", "Sign and cent padding")
draft.goal = "0"
expect(draft.piece() == nil, "Reject zero target")
draft.goal = "1"
draft.bought = Day(Date().addingTimeInterval(172800))
expect(draft.piece() == nil, "Reject future purchases")

func localDate(_ month: Int, _ day: Int) -> Date {
    calendar.date(from: DateComponents(year: 2024, month: month, day: day)) ?? .distantPast
}
let march = localDate(3, 1)
expect(Day(march.addingTimeInterval(-1)).d == 29, "Leap day lasts through the last second of February")
expect(Day(localDate(2, 29)).age(march) == 1, "Midnight advances the day across a month boundary")
let cutoff = localDate(4, 30)
var shoe = jacket
shoe.id = UUID()
shoe.name = "Shoes"
shoe.bought = Day(localDate(1, 31))
expect(!shoe.stale(cutoff.addingTimeInterval(-1)), "No flag at the end of day 89")
expect(shoe.stale(cutoff), "Flag unworn shoes at midnight on day 90")
book.items.append(shoe)
expect(book.ranked(false)?.id == jacket.id, "Exclude unworn items from rankings")
book.wear(shoe.id, now: cutoff)
expect(book.items.first?.id == shoe.id, "Last worn item moves to the tile")
expect(book.items.first?.stale(cutoff) == false, "A wear resets the inactivity clock")
expect(book.ranked(false)?.id == shoe.id && book.ranked(true)?.id == jacket.id, "Rank by cost per use")

book.draft = Draft(jacket)
book.draft?.repair = "3."
let saved = book.encoded()
expect(saved != nil, "Encode a populated wardrobe")
var restored = Book.read(saved ?? "") ?? Book()
expect(restored.items.map { $0.id } == [shoe.id, jacket.id], "Restore identity and order")
expect(restored.items.first?.last == Day(cutoff) && restored.items.first?.uses == 1, "Restore wear date and count")
expect(restored.items.last?.net == 1000 && restored.items.last?.remaining == 1, "Restore costs and target progress")
expect(restored.draft?.repair == "3." && restored.draft?.id == jacket.id, "Restore an unfinished edit")
restored.reverse()
expect(restored.items.last?.uses == 0 && restored.items.first?.id == jacket.id, "Restore undo and original order")
expect(restored.items.last?.last == nil, "Undo restores the unworn date")
let legacy = (try? JSONEncoder().encode([jacket])).map { String(decoding: $0, as: UTF8.self) }
expect(Book.read(legacy ?? "")?.items.first?.id == jacket.id, "Read a legacy item array")
expect(Book.read("broken") == nil, "Reject corrupt storage")
expect(Book.read(#"{"version":2,"items":[]}"#) == nil, "Protect unknown future versions")
expect(Book.read(Book(items: [jacket, jacket]).encoded() ?? "") == nil, "Reject duplicate item IDs")

expect(jacket.progress == 0, "Unworn items start with an empty bar")
var tracked = Book(items: [jacket])
for _ in 0..<10 { tracked.wear(jacket.id) }
expect(tracked.items.first?.progress == 10.0 / 11.0, "A strict target leaves a gap at equality")
tracked.wear(jacket.id)
expect(tracked.items.first?.progress == 1, "The bar fills on reaching the target")
tracked.wear(jacket.id)
expect(tracked.items.first?.progress == 1, "Extra wears never overfill the tag")
var form = Draft()
expect(form.inputError(nil) == nil, "New form has neutral guidance")
form.name = "Coat"
expect(form.inputError(nil) == nil, "An unfinished valid form stays neutral")
form.price = "-5"
expect(form.inputError(nil) != nil, "Negative price is flagged")
form.price = "50"
expect(form.inputError(nil) == nil, "Correcting the price clears the warning")
form.goal = "0"
expect(form.inputError(nil) != nil, "Zero target triggers a warning")
