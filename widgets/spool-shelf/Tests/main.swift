import Foundation

func exerciseShelf() throws {
    expect(amount(" 0,25 ") == 25, "Comma decimal and whitespace")
    expect(amount("12.34") == 1234, "Hundredths of a gram")
    expect(amount("0") == 0, "Zero is valid for an empty spool weight")
    expect(amount("1000000") == 100000000, "Inclusive upper limit")
    for s in ["", "   ", "NaN", "-2", "1.2.3", "2e7", "1000000.01", "0.005", String(repeating: "9", count: 1000)] {
        expect(amount(s) == nil, "Reject invalid amount '\(s.prefix(20))'")
    }
    expect(num(64200) == "642" && num(1234) == "12.34", "Trim only insignificant zeroes")

    var shelf = Shelf()
    let empty = try Shelf.read(shelf.encode())
    expect(empty.current == nil && empty.reels.isEmpty, "Empty shelf survives restart")
    var d = Draft()
    expect(d.result == nil, "Incomplete draft cannot be saved")
    d.empty = "200"
    d.gross = "155"
    d.weight = "1000"
    d.price = "24.99"
    d.reel.name = "Mint"
    expect(d.result == nil, "Reject negative net weight")
    d.gross = "1201"
    expect(d.result == nil, "Reject more filament than original capacity")
    d.gross = "842"
    guard var r = d.result else {
        expect(false, "Valid draft must create a spool")
        return
    }
    expect(r.left == 64200, "Subtract tare from scale reading")
    expect(r.fits(63200), "Exactly 10 g spare qualifies")
    expect(!r.fits(63201), "9.99 g spare is insufficient")
    expect(!r.fits(0), "Reject zero print size")
    expect(r.cost(12000) == "$3.00", "120 g of a $24.99 kilogram rounds to $3.00")
    for (resin, metres) in [(Resin.PLA, 215), (Resin.PETG, 210), (Resin.ABS, 257)] {
        r.material = resin
        expect(Int(r.metres.rounded()) == metres, "1.75 mm length for \(resin)")
    }

    // UTC instants on either side of the leap-day and year-end boundaries.
    for midnight in [Date(timeIntervalSince1970: 1709251200), Date(timeIntervalSince1970: 1735689600)] {
        var spool = r
        let before = midnight.addingTimeInterval(-1)
        expect(spool.change(100, now: before), "Log one second before month end")
        expect(spool.change(200, now: midnight), "Log at midnight on the first")
        var history = Shelf()
        history.put(spool)
        let restored = try Shelf.read(history.encode())
        expect(restored.current?.jobs?.map(\.date) == [midnight, before], "Keep both timestamps in newest-first order")
        expect(restored.current?.left == 63900, "No weight reset at midnight")
    }

    expect(r.change(300), "Log a 3 g print")
    expect(r.rotation == 1, "First print advances the spin counter")
    expect(!r.change(Int.max), "Reject extreme print weight")
    expect(!r.change(-1), "Reject negative print weight")
    expect(!r.change(63901) && r.left == 63900, "Overdraw leaves stock unchanged")
    expect(r.rotation == 1, "Rejected prints leave the rim in place")
    shelf.put(r)
    shelf.need = "120"
    shelf.draft = Draft(r)
    shelf.draft?.gross = "123."
    let copy = try Shelf.read(shelf.encode())
    expect(copy.current?.rotation == 1, "Restore flange position")
    expect(copy.current?.id == r.id, "Restore loaded spool")
    expect(copy.current?.price == 2499 && copy.current?.material == .ABS, "Restore price and material")
    expect(copy.need == "120" && copy.draft?.gross == "123.", "Restore slicer weight and unfinished draft")
    guard let id = copy.current?.jobs?.first?.id else {
        expect(false, "Saved print must exist")
        return
    }
    expect(r.change(350, id: id) && r.left == 63850, "Correction charges only the difference")
    expect(r.change(0, id: id) && r.left == 64200, "Deleting a print restores its weight")
    expect(r.rotation == 1, "Corrections and deletions do not replay the print spin")
    expect(!r.change(0, id: id), "Cannot restore the same print twice")

    var revised = Draft(r)
    revised.gross = "790"
    guard let next = revised.result else {
        expect(false, "Reweighing should produce a valid spool")
        return
    }
    // The saved shelf still has the original print.
    shelf.put(next)
    guard var measured = shelf.current, let log = measured.jobs?.first else {
        expect(false, "Reweighing must keep print history")
        return
    }
    expect(log.archived == true, "New scale reading archives earlier deductions")
    expect(measured.change(0, id: log.id) && measured.left == 59000, "Deleting history preserves scale reading")

    let old = try Shelf.read(String(decoding: JSONEncoder().encode([r]), as: UTF8.self))
    expect(old.current?.id == r.id, "Read legacy spool array")
    expect((try? Shelf.read(#"{"version":2,"reels":[]}"#)) == nil, "Reject unknown schema")
    expect((try? Shelf.read("bad")) == nil, "Reject corrupt data")
    expect(r.change(r.left), "Allow an actual print to consume the reserve")
    shelf.put(r)
    expect(shelf.current == nil, "Finished spool leaves the tile")
}

do {
    try exerciseShelf()
} catch {
    expect(false, "Unexpected persistence error \(error)")
}
