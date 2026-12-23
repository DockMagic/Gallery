import Foundation

func run() throws {
    guard let today = Rules.parse("2024-02-27") else { fatalError("Invalid fixture") }
    let us = Locale(identifier:"en_US")
    expect(Rules.parse("2023-02-29") == nil, "Rules.parse(\"2023-02-29\") == nil")
    expect(Rules.parse("2024-04-31") == nil, "Rules.parse(\"2024-04-31\") == nil")
    expect(Rules.parse("999999999999999999999-10-01") == nil, "Rules.parse(\"999999999999999999999-10-01\") == nil")
    expect(Rules.cents("1,500.01",locale:us) == 150001, "Rules.cents(\"1,500.01\",locale:us) == 150001")
    expect(Rules.cents("1.500,25",locale:Locale(identifier:"de_DE")) == 150025, "Rules.cents(\"1.500,25\",locale:Locale(identifier:\"de_DE\")) == 150025")
    expect(Rules.cents("-1",locale:us) == nil, "Rules.cents(\"-1\",locale:us) == nil")
    expect(Rules.cents("0.999",locale:us) == nil, "Rules.cents(\"0.999\",locale:us) == nil")
    expect(Rules.cents("",locale:us) == 0, "Rules.cents(\"\",locale:us) == 0")
    expect(Rules.cents(String(repeating:"9",count:300),locale:us) == nil, "Rules.cents(String(repeating:\"9\",count:300),locale:us) == nil")
    var draft = Draft(title:" Test ",borrower:"Reader",library:"Branch",due:"2024-02-29",length:"1",limit:"1")
    var book = try draft.loan()
    expect(book.title == "Test", "book.title == \"Test\"")
    expect(book.renewed()?.due == "2024-03-01", "book.renewed()?.due == \"2024-03-01\"")
    expect(book.renewed()?.used == 1, "book.renewed()?.used == 1")
    expect(book.renewed()?.renewed() == nil, "book.renewed()?.renewed() == nil")
    draft.length = "0"
    expect((try? draft.loan()) == nil, "(try? draft.loan()) == nil")
    draft.length = "36501"
    expect((try? draft.loan()) == nil, "(try? draft.loan()) == nil")
    draft.length = "21"
    draft.limit = "-1"
    expect((try? draft.loan()) == nil, "(try? draft.loan()) == nil")
    draft.limit = "1"
    draft.title = "   "
    expect((try? draft.loan()) == nil, "(try? draft.loan()) == nil")
    book.fine = 30
    expect(book.charge(today) == 0, "book.charge(today) == 0")
    expect(book.charge(Rules.add(4,to:today)) == 60, "book.charge(Rules.add(4,to:today)) == 60")
    expect(Rules.distance(today.addingTimeInterval(86399),Rules.add(1,to:today)) == 1, "Rules.distance(today.addingTimeInterval(86399),Rules.add(1,to:today)) == 1")
    var l = Ledger(books:[book],draft:draft)
    expect(l.soon(Rules.add(-1,to:today)) == 1, "l.soon(Rules.add(-1,to:today)) == 1")
    expect(l.soon(Rules.add(-2,to:today)) == 0, "l.soon(Rules.add(-2,to:today)) == 0")
    expect(Ledger().soon(today) == 0, "Ledger().soon(today) == 0")
    expect(Set(l.reminders(today).keys) == ["2024-02-27","2024-02-29"], "Set(l.reminders(today).keys) == [\"2024-02-27\",\"2024-02-29\"]")
    l.alerts = false
    expect(l.reminders(today).isEmpty, "l.reminders(today).isEmpty")
    let saved = try Ledger.read(l.encode())
    expect(saved.books.first?.id == book.id && saved.draft?.length == "21" && !saved.enabled, "saved.books.first?.id == book.id && saved.draft?.length == \"21\" && !saved.enabled")
    let old = try Ledger.read(String(decoding:JSONEncoder().encode([book]),as:UTF8.self))
    expect(old.books.count == 1 && old.enabled, "old.books.count == 1 && old.enabled")
    expect((try? Ledger.read("broken")) == nil, "(try? Ledger.read(\"broken\")) == nil")
    let picker = Draft.fresh(today)
    expect(picker.due == "2024-03-19","Picker defaults to a 21-day loan across leap day")
    var batch = Ledger.sample(today)
    let ids = batch.books.map(\.id)
    batch.books.reverse()
    expect(batch.earliest == Rules.add(-3,to:today),"Earliest date ignores entry order")
    batch.returnBooks(Set(ids.prefix(2)))
    expect(batch.books.map(\.id) == Array(ids.suffix(1)), "Return only ticked loans")
    expect(batch.soon(today) == 0 && batch.earliest == Rules.add(8,to:today), "Next date after returns")
    batch.returnBooks(Set(ids))
    expect(batch.earliest == nil && batch.reminders(today).isEmpty, "Last return clears dates and reminders")
    book.due = "9999-12-31"
    expect(book.renewed() == nil, "book.renewed() == nil")
    book.title = String(repeating:"x",count:500000)
    expect((try? Ledger(books:[book]).encode()) == nil, "(try? Ledger(books:[book]).encode()) == nil")
    print("All loan, reminder, input and storage checks passed")
}
try run()
