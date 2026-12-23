import Foundation

let today = "2026-01-01"
var book = Book()
expect(book.add(today: today) != nil, "Reject an empty entry")
expect(book.children.isEmpty, "An invalid entry creates no child")
expect(Book.decode(book.encode() ?? "") == book, "Round-trip an empty book")

// Use a fixed UTC midnight so these checks work in every local time zone.
if let midnight = Day.parse(today) {
    let before = Day.format(midnight.addingTimeInterval(-1))
    let after = Day.format(midnight.addingTimeInterval(1))
    expect(before == "2025-12-31", "One second before New Year")
    expect(after == today, "One second after New Year")
    expect(Day.days(before, after) == 1, "Crossing midnight counts one calendar day")
    var pending = Book(draft: Draft(name: "Jo", date: after, value: "120"))
    expect(pending.add(today: before) != nil, "Tomorrow's mark is still in the future")
    expect(pending.add(today: after) == nil, "The same draft becomes valid after midnight")
} else {
    expect(false, "Parse the fixed midnight")
}
expect(Day.parse("2025-02-29") == nil, "Reject a non-leap February 29")
expect(Day.parse("2024-02-29") != nil, "Accept leap day")
expect(Day.parse("9999999999") == nil, "Reject malformed date")
expect(Day.days("2024-03-09", "2024-03-11") == 2, "Count calendar days across a clock change")
expect(!Day.late("2023-08-31", "2024-02-29"), "Six months ends on leap day")
expect(Day.late("2023-08-31", "2024-03-01"), "Flag the day after six months")
expect(!Day.late("2024-08-31", "2025-02-28"), "Clamp to February 28 in a common year")
expect(Day.late("2024-08-31", "2025-03-01"), "Flag March 1 in a common year")

for limit in ["0.1", "300"] {
    var edge = Book(draft: Draft(name: "Sam", date: today, value: limit))
    expect(edge.add(today: today) == nil, "Accept inclusive limit \(limit) cm")
}
for value in ["", "NaN", "inf", "-1", "0", "0.09", "300.1", "1.2.3", String(repeating: "9", count: 500)] {
    var invalid = Book(draft: Draft(name: "Sam", date: today, value: value))
    let original = invalid
    expect(invalid.add(today: today) != nil && invalid == original,
           "Reject invalid height and preserve draft [\(value.prefix(12))]")
}
expect(Draft(value: "4.5", feet: true).height == nil, "Require whole feet")
expect(Draft(value: "4", inches: "12", feet: true).height == nil, "Inches must be under twelve")
book.draft = Draft(name: "  Jo ", birth: "2020-01-01", date: today, value: "4", inches: "2", feet: true)
expect(book.draft.height == 127, "Four feet two inches is 127 cm")
expect(book.add(today: today) == nil, "Record today's mark")
expect(book.children.first?.name == "Jo" && book.draft == Draft(), "Trim the name and clear a saved draft")
book.draft = Draft(name: "jo", date: today, value: "120,5")
expect(book.add(today: today) != nil, "Reject duplicate day regardless of name case")
book.draft.date = "2019-01-01"
expect(book.add(today: today) != nil, "Reject a mark before birth")
book.draft.date = "2025-01-01"
expect(book.add(today: today) == nil && book.children.count == 1, "Backfill the same child")
let first = Mark(date: "2025-01-01", cm: 120.5)
let last = Mark(date: today, cm: 127)
expect(book.children.first?.marks == [first, last], "Sort marks and accept a decimal comma")
expect(last.annual(first) == 6.5, "Annual change for 365 days")
expect(Mark(date: "2025-04-11", cm: 122.5).annual(first) == 7.3, "Annualize 2 cm in 100 days")
expect(last.annual(last) == nil, "Avoid division by zero")
expect(first.annual(last) == nil, "Reject reversed intervals")
expect(book.children.first?.height(at: 0) == nil, "No extrapolation before the first mark")
expect(book.children.first?.height(at: 1827) == 120.5, "Exact age includes two leap days")
expect(number(book.children.first?.height(at: 2009) ?? 0) == "123.7", "Interpolate between marks")
expect(number(-0.01, sign: true) == "0", "Avoid negative zero")
expect(number(122.55) == "122.6", "Round to one decimal")

book.draft = Draft(name: "Sam", date: today, value: "4", inches: "3.5", feet: true)
let saved = book.encode()
expect(saved != nil, "Encode history and pending imperial entry")
var restored = Book.decode(saved ?? "")
expect(restored == book, "Read back name, birth date, measurements and draft")
expect(restored?.add(today: today) == nil && restored?.children.count == 2, "Resume the restored draft")
expect(restored?.children.last?.marks == [first, last], "Preserve existing history after resuming")
expect(Book.decode("bad") == nil, "Reject damaged storage")
expect(Book.decode(#"[{"name":"Jo","marks":[]}]"#) == nil, "Reject a stored child with no marks")
let legacy = #"[{"name":"Jo","marks":[{"date":"2024-01-01","cm":110}]}]"#
expect(Book.decode(legacy)?.children.first?.marks == [Mark(date: "2024-01-01", cm: 110)], "Read legacy marks")

let jamb = FrameScale([126, 122.5])
expect(jamb.position(126) < jamb.position(122.5), "Taller child sits higher on the jamb")
expect(jamb.position(124.25) == 0.5, "Midpoint is proportional")
expect(jamb.position(126) == FrameScale([122.5, 126]).position(126), "Entry order cannot change height")
expect(FrameScale([120, 120]).position(120).isFinite, "Equal heights share a mark")
expect(FrameScale([]).position(100).isFinite, "Empty frame has a safe scale")
expect(FrameScale([300]).position(300) > 0, "Keep the tallest stroke on the frame")
expect(FrameScale([0.1]).position(0.1) < 1, "Keep the shortest stroke on the frame")
for day in ["2024-02-29", "2025-12-31", "2026-01-01"] {
    expect(Day.parse(day).map { Day.format($0) } == day, "Preserve picker day in UTC")
}
