import Foundation

var panel = Panel()
expect(panel.entries.isEmpty && panel.selection == nil, "New map has no labels or selection")
expectEqual(panel[0].status, "Unlabelled")
expect(!Circuit(rating: " ", feeds: "\n\t").filled, "Whitespace alone is not a label")
expect(panel.matches("light").isEmpty, "Empty map has no results")
expectEqual(panel.key(8), "2-1")

panel.resize(Int.max, 1)
expect(panel.rows == 2 && panel.columns == 8, "Overflow-sized row count leaves both dimensions unchanged")
panel.resize(1, Int.min)
expect(panel.rows == 2 && panel.columns == 8, "Negative switch count is rejected")
panel.resize(12, 24)
expectEqual(panel.indices.count, 288)
expectEqual(panel.key(287), "12-24")

panel[287] = Circuit(rating: "B6", feeds: "Café / Kitchen light")
panel[0] = Circuit(rating: "B16", feeds: "Kitchen sockets")
panel.last = panel.key(287)
expectEqual(panel[0].status, "Guess")
expectEqual(panel.matches("KITCHEN"), [0, 287])
expectEqual(panel.matches("light   café"), [287])
expectEqual(panel.matches("B16"), [0])
expectEqual(panel.matches("B6 kitchen"), [287])
expect(panel.matches("bedroom").isEmpty, "Unmatched room returns no switches")
expect(panel.matches(" \n\t").isEmpty, "Blank search does not match populated switches")
expect(panel.list.contains(Panel.warning), "Door list includes the safety reminder")
expect(panel.list.contains("Row 12, switch 24  •  #288  B6  Café / Kitchen light  —  Guess"), "Door list includes position, label and confidence")

// Construct local dates because the status label uses the Mac's time zone.
let calendar = Calendar(identifier: .gregorian)
for (month, day, before, after) in [(3, 1, "Feb 29, 2024", "Mar 1, 2024"),
                                    (5, 1, "Apr 30, 2024", "May 1, 2024"),
                                    (5, 2, "May 1, 2024", "May 2, 2024")] {
    guard let midnight = calendar.date(from: DateComponents(year: 2024, month: month, day: day)) else {
        expect(false, "Could not construct local midnight")
        continue
    }
    panel[0].tested = midnight.addingTimeInterval(-1)
    panel[287].tested = midnight
    let restored = try Panel.read(panel.encoded())
    expectEqual(restored[0].status, "Verified " + before)
    expectEqual(restored[287].status, "Verified " + after)
    expectEqual(restored.entries, panel.entries)
    expectEqual(restored.selection, 287)
    expect(restored.list.contains("Verified " + before), "Door list retains the earlier verification date")
}

panel.resize(1, 1)
expectEqual(panel.indices.count, 1)
expect(panel.last == nil && panel.hidden == 1, "Shrinking clears hidden selection and preserves entry")
expect(panel.matches("light").isEmpty && !panel.list.contains("light"), "Hidden switches stay out of search and copy")
var expanded = try Panel.read(panel.encoded())
expanded.resize(12, 24)
expectEqual(expanded[287], panel.entries["12-24"])
expectEqual(expanded.hidden, 0)
expanded[0] = Circuit()
expectEqual(expanded.entries.count, 1)
expect(expanded.matches("sockets").isEmpty, "Erasing a label removes it from search")

let old = try Panel.read(#"{"rows":1,"columns":2,"last":"2-1","entries":{"1-1":{"rating":"16A","feeds":"Office"}}}"#)
expectEqual(old.version, 1)
expectEqual(old[0].feeds, "Office")
expectEqual(old[0].status, "Guess")
expect(old.last == nil, "Stale selection is cleared on load")
expect((try? Panel.read("broken")) == nil, "Malformed JSON fails safely")
expect((try? Panel.read(#"{"rows":0,"columns":1,"entries":{}}"#)) == nil, "Zero rows rejected on load")
expect((try? Panel.read(#"{"rows":1,"columns":25,"entries":{}}"#)) == nil, "Too many columns rejected on load")
expect((try? Panel.read(#"{"version":2,"rows":1,"columns":1,"entries":{}}"#)) == nil, "Unknown future format is protected")
panel[0].rating = String(repeating: "9", count: 500000)
expect((try? panel.encoded()) == nil, "Oversized map fails before storage write")

var sheet = Panel()
expectEqual(sheet.list.components(separatedBy:"\n").last, "Unlabelled: #1–16")
sheet[1] = Circuit(feeds:"Laundry")
sheet[4] = Circuit(rating:"C20")
expectEqual(sheet.list.components(separatedBy:"\n").last, "Unlabelled: #1, #3–4, #6–16")
sheet.resize(1,2)
sheet[0] = Circuit(feeds:"Office")
expect(!sheet.list.contains("Unlabelled"), "Full sheet has no blank line")
for (r,c) in [(1,1),(2,8),(3,9),(12,24)] {
    sheet.resize(r,c)
    var seen = [Int]()
    for n in 0..<sheet.pages {
        let window = sheet.window(n)
        for row in window.rows {
            for col in window.columns {
                let i = row*c+col
                seen.append(i)
                expectEqual(sheet.page(for:i),n)
            }
        }
    }
    expectEqual(seen.sorted(), Array(sheet.indices))
}
